import QtQuick 2.8
import QtQuick.Controls 2.3
import "qrc:/Gauges"
import "qrc:/Translator.js" as Translator

// Settings tab for the CAN switch panel (Gauges/SwitchPanel.qml):
// CAN status, CAN ID / interval / transmit enable, and per-button setup.
// Backend: CanSwitchPanel (context property "CanSwitches").
Rectangle {
    id: canswitchsettings
    anchors.fill: parent
    color: "grey"

    property int sel: 0
    property var selCfg: CanSwitches.buttons[sel]
    readonly property real rowH: height * 0.085
    readonly property real fs: width / 55
    readonly property real labelW: width * 0.15
    readonly property real fieldW: width * 0.28

    function tr(text) { return Translator.translate(text, Dashboard.language) }

    // Done in QML (not CanSwitches.canIdHex()) so bindings track canId changes.
    function hexId() {
        var s = CanSwitches.canId.toString(16).toUpperCase()
        var w = CanSwitches.extendedId ? 8 : 3
        while (s.length < w)
            s = "0" + s
        return "0x" + s
    }

    Column {
        anchors.fill: parent
        anchors.margins: canswitchsettings.width * 0.015
        spacing: canswitchsettings.rowH * 0.22

        // -- Status --
        Row {
            spacing: canswitchsettings.width * 0.012
            height: canswitchsettings.rowH * 0.8

            Rectangle {
                width: parent.height * 0.5
                height: width
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                border.color: "black"
                color: !CanSwitches.txEnabled ? "darkgray"
                     : !CanSwitches.busReady ? "red"
                     : CanSwitches.lastSendOk ? "lime" : "orange"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: "white"
                font.pixelSize: canswitchsettings.fs
                font.bold: true
                text: (!CanSwitches.txEnabled ? canswitchsettings.tr("CAN TX off")
                     : !CanSwitches.busReady ? canswitchsettings.tr("CAN bus not connected")
                     : CanSwitches.lastSendOk ? canswitchsettings.tr("Sending") : canswitchsettings.tr("Send error"))
                      + "   ID " + canswitchsettings.hexId()
                      + "   " + CanSwitches.txIntervalMs + " ms"
                      + "   0x" + ("0" + CanSwitches.switchStates.toString(16).toUpperCase()).slice(-2)
            }
        }

        // -- CAN settings --
        Row {
            spacing: canswitchsettings.width * 0.02
            height: canswitchsettings.rowH

            Text { text: canswitchsettings.tr("Transmit"); color: "white"; font.pixelSize: canswitchsettings.fs; anchors.verticalCenter: parent.verticalCenter }
            Switch {
                anchors.verticalCenter: parent.verticalCenter
                checked: CanSwitches.txEnabled
                onToggled: CanSwitches.txEnabled = checked
            }
            Text { text: "CAN ID"; color: "white"; font.pixelSize: canswitchsettings.fs; anchors.verticalCenter: parent.verticalCenter }
            TextField {
                id: canIdField
                width: canswitchsettings.width * 0.14
                height: canswitchsettings.rowH
                font.pixelSize: canswitchsettings.fs
                text: canswitchsettings.hexId()
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                // Accepts hex (0x7D0) or decimal (2000); invalid input
                // snaps back to the current ID.
                onEditingFinished: {
                    CanSwitches.setCanIdFromString(text)
                    text = canswitchsettings.hexId()
                }
                Connections {
                    target: CanSwitches
                    onCanIdChanged: canIdField.text = canswitchsettings.hexId()
                    onExtendedIdChanged: canIdField.text = canswitchsettings.hexId()
                }
            }
            CheckBox {
                id: extIdBox
                anchors.verticalCenter: parent.verticalCenter
                text: canswitchsettings.tr("29-bit ID")
                font.pixelSize: canswitchsettings.fs
                checked: CanSwitches.extendedId
                onToggled: CanSwitches.extendedId = checked
                contentItem: Text {
                    text: extIdBox.text
                    color: "white"
                    font: extIdBox.font
                    leftPadding: extIdBox.indicator.width + extIdBox.spacing
                    verticalAlignment: Text.AlignVCenter
                }
            }
            Text { text: canswitchsettings.tr("Interval (ms)"); color: "white"; font.pixelSize: canswitchsettings.fs; anchors.verticalCenter: parent.verticalCenter }
            SpinBox {
                height: canswitchsettings.rowH
                font.pixelSize: canswitchsettings.fs
                from: 20; to: 1000; stepSize: 10
                editable: true
                value: CanSwitches.txIntervalMs
                onValueModified: CanSwitches.txIntervalMs = value
            }
        }

        // -- Button picker --
        Row {
            spacing: canswitchsettings.width * 0.008
            Repeater {
                model: CanSwitches.buttonCount
                Button {
                    width: canswitchsettings.width * 0.115
                    height: canswitchsettings.rowH
                    font.pixelSize: canswitchsettings.fs * 0.85
                    text: CanSwitches.buttons[index].label
                    highlighted: canswitchsettings.sel === index
                    onClicked: canswitchsettings.sel = index
                }
            }
        }

        // -- Selected button --
        Grid {
            columns: 4
            columnSpacing: canswitchsettings.width * 0.02
            rowSpacing: canswitchsettings.rowH * 0.2
            verticalItemAlignment: Grid.AlignVCenter

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("Label") + " (B" + (canswitchsettings.sel + 1) + ")"; color: "white"; font.pixelSize: canswitchsettings.fs }
            TextField {
                id: labelField
                width: canswitchsettings.fieldW
                height: canswitchsettings.rowH
                font.pixelSize: canswitchsettings.fs
                text: canswitchsettings.selCfg.label
                maximumLength: 24
                // Applied per keystroke so the edit can't land on another
                // button if the selection changes before focus is lost.
                onTextEdited: CanSwitches.setButtonProperty(canswitchsettings.sel, "label", text)
            }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("Type"); color: "white"; font.pixelSize: canswitchsettings.fs }
            ComboBox {
                width: canswitchsettings.fieldW
                height: canswitchsettings.rowH
                font.pixelSize: canswitchsettings.fs
                model: [canswitchsettings.tr("Latching (toggle)"), canswitchsettings.tr("Momentary (hold)")]
                currentIndex: canswitchsettings.selCfg.momentary ? 1 : 0
                onActivated: CanSwitches.setButtonProperty(canswitchsettings.sel, "momentary", index === 1)
            }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("At startup"); color: "white"; font.pixelSize: canswitchsettings.fs }
            ComboBox {
                width: canswitchsettings.fieldW
                height: canswitchsettings.rowH
                font.pixelSize: canswitchsettings.fs
                enabled: !canswitchsettings.selCfg.momentary
                model: [canswitchsettings.tr("Off"), canswitchsettings.tr("On"), canswitchsettings.tr("Last state")]
                currentIndex: canswitchsettings.selCfg.startupState
                onActivated: CanSwitches.setButtonProperty(canswitchsettings.sel, "startupState", index)
            }

            Item { width: canswitchsettings.labelW; height: 1 }
            Item { width: canswitchsettings.fieldW; height: 1 }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("On color"); color: "white"; font.pixelSize: canswitchsettings.fs }
            SwitchColorCombo {
                width: canswitchsettings.fieldW; height: canswitchsettings.rowH; font.pixelSize: canswitchsettings.fs
                colorName: canswitchsettings.selCfg.onColor
                onPicked: CanSwitches.setButtonProperty(canswitchsettings.sel, "onColor", name)
            }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("Off color"); color: "white"; font.pixelSize: canswitchsettings.fs }
            SwitchColorCombo {
                width: canswitchsettings.fieldW; height: canswitchsettings.rowH; font.pixelSize: canswitchsettings.fs
                colorName: canswitchsettings.selCfg.offColor
                onPicked: CanSwitches.setButtonProperty(canswitchsettings.sel, "offColor", name)
            }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("On text color"); color: "white"; font.pixelSize: canswitchsettings.fs }
            SwitchColorCombo {
                width: canswitchsettings.fieldW; height: canswitchsettings.rowH; font.pixelSize: canswitchsettings.fs
                colorName: canswitchsettings.selCfg.onTextColor
                onPicked: CanSwitches.setButtonProperty(canswitchsettings.sel, "onTextColor", name)
            }

            Text { width: canswitchsettings.labelW; text: canswitchsettings.tr("Off text color"); color: "white"; font.pixelSize: canswitchsettings.fs }
            SwitchColorCombo {
                width: canswitchsettings.fieldW; height: canswitchsettings.rowH; font.pixelSize: canswitchsettings.fs
                colorName: canswitchsettings.selCfg.offTextColor
                onPicked: CanSwitches.setButtonProperty(canswitchsettings.sel, "offTextColor", name)
            }
        }

        Button {
            height: canswitchsettings.rowH
            font.pixelSize: canswitchsettings.fs
            text: canswitchsettings.tr("Reset button")
            onClicked: CanSwitches.resetButton(canswitchsettings.sel)
        }
    }
}
