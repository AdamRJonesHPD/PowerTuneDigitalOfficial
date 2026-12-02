/*
  \file canswitchpanel.cpp
  \brief Virtual 8-button switch panel that transmits its states on CAN.
 */

#include "canswitchpanel.h"
#include "Extender.h"
#include <QSettings>
#include <QByteArray>

namespace {
const char *kGroup = "CanSwitchPanel";
const int kDefaultCanId = 0x7D0;   // 2000
const int kDefaultIntervalMs = 100; // 10 Hz
const int kMinIntervalMs = 20;
const int kMaxIntervalMs = 1000;
const int kMaxStdId = 0x7FF;
const int kMaxExtId = 0x1FFFFFFF;
const int kPayloadLength = 8;      // byte 0 = switch bits, bytes 1-7 = 0

QString buttonGroup(int index)
{
    return QStringLiteral("Button%1").arg(index + 1);
}
}

CanSwitchPanel::CanSwitchPanel(Extender *extender, QObject *parent)
    : QObject(parent)
    , m_extender(extender)
    , m_canId(kDefaultCanId)
    , m_extendedId(false)
    , m_txIntervalMs(kDefaultIntervalMs)
    , m_txEnabled(false)
    , m_states(0)
    , m_busReady(false)
    , m_lastSendOk(false)
{
    loadSettings();
    connect(&m_timer, &QTimer::timeout, this, &CanSwitchPanel::transmit);
    m_timer.start(m_txIntervalMs);
}

QVariantMap CanSwitchPanel::defaultButton(int index) const
{
    QVariantMap b;
    b.insert(QStringLiteral("label"), QStringLiteral("Switch %1").arg(index + 1));
    b.insert(QStringLiteral("momentary"), false);
    b.insert(QStringLiteral("startupState"), int(StartOff));
    // Named colours so they line up with the entries in Gauges/ColorList.qml.
    b.insert(QStringLiteral("onColor"), QStringLiteral("forestgreen"));
    b.insert(QStringLiteral("offColor"), QStringLiteral("dimgray"));
    b.insert(QStringLiteral("onTextColor"), QStringLiteral("white"));
    b.insert(QStringLiteral("offTextColor"), QStringLiteral("silver"));
    return b;
}

void CanSwitchPanel::loadSettings()
{
    QSettings s;
    s.beginGroup(kGroup);
    m_extendedId = s.value(QStringLiteral("extendedId"), false).toBool();
    const int maxId = m_extendedId ? kMaxExtId : kMaxStdId;
    const int id = s.value(QStringLiteral("canId"), kDefaultCanId).toInt();
    m_canId = (id >= 0 && id <= maxId) ? id : kDefaultCanId;
    const int ms = s.value(QStringLiteral("txIntervalMs"), kDefaultIntervalMs).toInt();
    m_txIntervalMs = (ms >= kMinIntervalMs && ms <= kMaxIntervalMs) ? ms : kDefaultIntervalMs;
    m_txEnabled = s.value(QStringLiteral("txEnabled"), false).toBool();

    m_buttons.clear();
    m_states = 0;
    for (int i = 0; i < kButtonCount; ++i) {
        QVariantMap b = defaultButton(i);
        s.beginGroup(buttonGroup(i));
        for (auto it = b.begin(); it != b.end(); ++it)
            it.value() = s.value(it.key(), it.value());
        // QSettings hands bools/ints back as strings from INI files.
        b[QStringLiteral("momentary")] = b.value(QStringLiteral("momentary")).toBool();
        b[QStringLiteral("startupState")] = b.value(QStringLiteral("startupState")).toInt();

        bool on = false;
        if (!b.value(QStringLiteral("momentary")).toBool()) {
            switch (b.value(QStringLiteral("startupState")).toInt()) {
            case StartOn:   on = true; break;
            case StartLast: on = s.value(QStringLiteral("lastState"), false).toBool(); break;
            default:        on = false; break;
            }
        }
        if (on)
            m_states |= quint8(1u << i);
        s.endGroup();
        m_buttons.append(b);
    }
    s.endGroup();
}

void CanSwitchPanel::saveButton(int index)
{
    QSettings s;
    s.beginGroup(kGroup);
    s.beginGroup(buttonGroup(index));
    const QVariantMap b = m_buttons.at(index).toMap();
    for (auto it = b.constBegin(); it != b.constEnd(); ++it)
        s.setValue(it.key(), it.value());
}

void CanSwitchPanel::saveLastState(int index)
{
    const QVariantMap b = m_buttons.at(index).toMap();
    if (b.value(QStringLiteral("momentary")).toBool()
            || b.value(QStringLiteral("startupState")).toInt() != StartLast)
        return;
    QSettings s;
    s.beginGroup(kGroup);
    s.beginGroup(buttonGroup(index));
    s.setValue(QStringLiteral("lastState"), isOn(index));
}

bool CanSwitchPanel::isMomentary(int index) const
{
    return validIndex(index) && m_buttons.at(index).toMap().value(QStringLiteral("momentary")).toBool();
}

void CanSwitchPanel::setCanId(int id)
{
    const int maxId = m_extendedId ? kMaxExtId : kMaxStdId;
    if (id < 0 || id > maxId || id == m_canId)
        return;
    m_canId = id;
    QSettings().setValue(QStringLiteral("%1/canId").arg(kGroup), m_canId);
    emit canIdChanged();
}

void CanSwitchPanel::setExtendedId(bool extended)
{
    if (extended == m_extendedId)
        return;
    m_extendedId = extended;
    QSettings().setValue(QStringLiteral("%1/extendedId").arg(kGroup), m_extendedId);
    emit extendedIdChanged();
    // An ID above 0x7FF isn't valid as standard; fall back to the default.
    if (!m_extendedId && m_canId > kMaxStdId)
        setCanId(kDefaultCanId);
}

void CanSwitchPanel::setTxIntervalMs(int ms)
{
    if (ms < kMinIntervalMs)
        ms = kMinIntervalMs;
    if (ms > kMaxIntervalMs)
        ms = kMaxIntervalMs;
    if (ms == m_txIntervalMs)
        return;
    m_txIntervalMs = ms;
    QSettings().setValue(QStringLiteral("%1/txIntervalMs").arg(kGroup), m_txIntervalMs);
    m_timer.start(m_txIntervalMs);
    emit txIntervalMsChanged();
}

void CanSwitchPanel::setTxEnabled(bool enabled)
{
    if (enabled == m_txEnabled)
        return;
    m_txEnabled = enabled;
    QSettings().setValue(QStringLiteral("%1/txEnabled").arg(kGroup), m_txEnabled);
    emit txEnabledChanged();
    if (m_txEnabled)
        restartTimer();
}

QString CanSwitchPanel::canIdHex() const
{
    return QStringLiteral("0x")
            + QString::number(m_canId, 16).toUpper().rightJustified(m_extendedId ? 8 : 3, QLatin1Char('0'));
}

bool CanSwitchPanel::setCanIdFromString(const QString &text)
{
    QString t = text.trimmed();
    bool ok = false;
    int id;
    if (t.startsWith(QStringLiteral("0x"), Qt::CaseInsensitive))
        id = t.mid(2).toInt(&ok, 16);
    else
        id = t.toInt(&ok, 10);
    const int maxId = m_extendedId ? kMaxExtId : kMaxStdId;
    if (!ok || id < 0 || id > maxId)
        return false;
    setCanId(id);
    return true;
}

bool CanSwitchPanel::isOn(int index) const
{
    return validIndex(index) && (m_states & (1u << index));
}

void CanSwitchPanel::setSwitch(int index, bool on)
{
    if (!validIndex(index) || isOn(index) == on)
        return;
    if (on)
        m_states |= quint8(1u << index);
    else
        m_states &= quint8(~(1u << index));
    emit switchStatesChanged();
    saveLastState(index);
    restartTimer();
}

void CanSwitchPanel::toggle(int index)
{
    setSwitch(index, !isOn(index));
}

void CanSwitchPanel::press(int index)
{
    if (isMomentary(index))
        setSwitch(index, true);
}

void CanSwitchPanel::release(int index)
{
    if (isMomentary(index))
        setSwitch(index, false);
    else
        toggle(index);
}

void CanSwitchPanel::cancel(int index)
{
    // Touch was taken over (e.g. by a SwipeView swipe): momentary goes off,
    // latching stays as it was.
    if (isMomentary(index))
        setSwitch(index, false);
}

void CanSwitchPanel::setButtonProperty(int index, const QString &key, const QVariant &value)
{
    if (!validIndex(index))
        return;
    QVariantMap b = m_buttons.at(index).toMap();
    if (!b.contains(key) || b.value(key) == value)
        return;
    b.insert(key, value);
    m_buttons[index] = b;
    saveButton(index);
    emit buttonsChanged();

    // Switching a held/latched button to momentary would leave it stuck on.
    if (key == QLatin1String("momentary") && value.toBool())
        setSwitch(index, false);
    saveLastState(index);
}

void CanSwitchPanel::resetButton(int index)
{
    if (!validIndex(index))
        return;
    m_buttons[index] = defaultButton(index);
    QSettings s;
    s.beginGroup(kGroup);
    s.remove(buttonGroup(index));
    s.endGroup();
    emit buttonsChanged();
    setSwitch(index, false);
}

void CanSwitchPanel::setBusReady(bool ready)
{
    if (ready == m_busReady)
        return;
    m_busReady = ready;
    emit busReadyChanged();
}

void CanSwitchPanel::restartTimer()
{
    // Send now and keep the periodic frames evenly spaced from here.
    transmit();
    m_timer.start(m_txIntervalMs);
}

void CanSwitchPanel::transmit()
{
    setBusReady(m_extender && m_extender->isCanConnected());
    if (!m_txEnabled || !m_busReady)
        return;

    QByteArray payload(kPayloadLength, '\0');
    payload[0] = char(m_states);
    const bool ok = m_extender->sendFrame(quint32(m_canId), payload, m_extendedId);
    if (ok != m_lastSendOk) {
        m_lastSendOk = ok;
        emit lastSendOkChanged();
    }
}
