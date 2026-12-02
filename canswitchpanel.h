/*
  \file canswitchpanel.h
  \brief Virtual 8-button switch panel that transmits its states on CAN.

  The 8 switch states are packed into byte 0 of a CAN frame (bit 0 = button 1,
  bit 7 = button 8) and sent on can0 through Extender's socketcan device:
  immediately whenever a switch changes, and repeated every txIntervalMs so the
  receiving ECU (e.g. a Link G4X CAN receive stream with a timeout) always
  holds a fresh value.

  Everything (CAN ID, interval, per-button label/colours/behaviour) is stored
  with QSettings under the "CanSwitchPanel" group.
 */

#ifndef CANSWITCHPANEL_H
#define CANSWITCHPANEL_H

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class Extender;

class CanSwitchPanel : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int buttonCount READ buttonCount CONSTANT)
    Q_PROPERTY(int canId READ canId WRITE setCanId NOTIFY canIdChanged)
    Q_PROPERTY(bool extendedId READ extendedId WRITE setExtendedId NOTIFY extendedIdChanged)
    Q_PROPERTY(int txIntervalMs READ txIntervalMs WRITE setTxIntervalMs NOTIFY txIntervalMsChanged)
    Q_PROPERTY(bool txEnabled READ txEnabled WRITE setTxEnabled NOTIFY txEnabledChanged)
    Q_PROPERTY(int switchStates READ switchStates NOTIFY switchStatesChanged)
    Q_PROPERTY(QVariantList buttons READ buttons NOTIFY buttonsChanged)
    Q_PROPERTY(bool busReady READ busReady NOTIFY busReadyChanged)
    Q_PROPERTY(bool lastSendOk READ lastSendOk NOTIFY lastSendOkChanged)

public:
    enum StartupState { StartOff = 0, StartOn = 1, StartLast = 2 };
    Q_ENUM(StartupState)

    static const int kButtonCount = 8;

    explicit CanSwitchPanel(Extender *extender, QObject *parent = nullptr);

    int buttonCount() const { return kButtonCount; }
    int canId() const { return m_canId; }
    bool extendedId() const { return m_extendedId; }
    int txIntervalMs() const { return m_txIntervalMs; }
    bool txEnabled() const { return m_txEnabled; }
    int switchStates() const { return m_states; }
    QVariantList buttons() const { return m_buttons; }
    bool busReady() const { return m_busReady; }
    bool lastSendOk() const { return m_lastSendOk; }

    void setCanId(int id);
    void setExtendedId(bool extended);
    void setTxIntervalMs(int ms);
    void setTxEnabled(bool enabled);

    Q_INVOKABLE bool isOn(int index) const;
    Q_INVOKABLE void setSwitch(int index, bool on);
    Q_INVOKABLE void toggle(int index);

    // Touch handling: latching buttons toggle on release (so a swipe that
    // starts on a button doesn't flip it), momentary buttons are on while held.
    Q_INVOKABLE void press(int index);
    Q_INVOKABLE void release(int index);
    Q_INVOKABLE void cancel(int index);

    // Keys: label, momentary (bool), startupState (0 off, 1 on, 2 last),
    // onColor, offColor, onTextColor, offTextColor.
    Q_INVOKABLE void setButtonProperty(int index, const QString &key, const QVariant &value);
    Q_INVOKABLE void resetButton(int index);
    Q_INVOKABLE QString canIdHex() const;
    Q_INVOKABLE bool setCanIdFromString(const QString &text);

signals:
    void canIdChanged();
    void extendedIdChanged();
    void txIntervalMsChanged();
    void txEnabledChanged();
    void switchStatesChanged();
    void buttonsChanged();
    void busReadyChanged();
    void lastSendOkChanged();

private slots:
    void transmit();

private:
    QVariantMap defaultButton(int index) const;
    void loadSettings();
    void saveButton(int index);
    void saveLastState(int index);
    bool validIndex(int index) const { return index >= 0 && index < kButtonCount; }
    bool isMomentary(int index) const;
    void setBusReady(bool ready);
    void restartTimer();

    Extender *m_extender;
    QTimer m_timer;
    int m_canId;
    bool m_extendedId;
    int m_txIntervalMs;
    bool m_txEnabled;
    quint8 m_states;
    QVariantList m_buttons;
    bool m_busReady;
    bool m_lastSendOk;
};

#endif // CANSWITCHPANEL_H
