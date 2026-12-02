import QtQuick 2.8
import QtQuick.Controls 2.3
import "qrc:/Translator.js" as Translator

// Virtual CAN switch panel: 8 buttons whose states are sent as bits of
// byte 0 in a CAN frame (bit 0 = switch 1). Backend: CanSwitchPanel
// (context property "CanSwitches").
Item {
    id: switchpanel
    anchors.fill: parent

    // Set by main.qml (bindEditLock) from the drawer's "Lock Dash Edit"
    // toggle - while true the settings button is hidden.
    property bool editLocked: false

    readonly property real fontBase: Math.min(width, height)

    function tr(text) { return Translator.translate(text, Dashboard.language) }

    // Done in QML (not CanSwitches.canIdHex()) so bindings track canId changes.
    function hexId() {
        var s = CanSwitches.canId.toString(16).toUpperCase()
        var w = CanSwitches.extendedId ? 8 : 3
        while (s.length < w)
            s = "0" + s
        return "0x" + s
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    // ---- Status line -------------------------------------------------
    Row {
        id: statusRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: switchpanel.fontBase * 0.02
        spacing: switchpanel.fontBase * 0.015
        height: switchpanel.height * 0.07

        Rectangle {
            width: statusRow.height * 0.45
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: !CanSwitches.txEnabled ? "gray"
                 : !CanSwitches.busReady ? "red"
                 : CanSwitches.lastSendOk ? "lime" : "orange"
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: "white"
            font.pixelSize: statusRow.height * 0.4
            text: (!CanSwitches.txEnabled ? switchpanel.tr("CAN TX off")
                 : !CanSwitches.busReady ? switchpanel.tr("CAN bus not connected")
                 : CanSwitches.lastSendOk ? switchpanel.tr("Sending") : switchpanel.tr("Send error"))
                  + "   ID " + switchpanel.hexId()
                  + "   " + CanSwitches.txIntervalMs + " ms"
                  + "   0x" + ("0" + CanSwitches.switchStates.toString(16).toUpperCase()).slice(-2)
        }
    }

    Button {
        id: settingsButton
        visible: !switchpanel.editLocked
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: switchpanel.fontBase * 0.02
        height: statusRow.height
        width: height * 2.6
        font.pixelSize: height * 0.4
        text: switchpanel.tr("Setup")
        onClicked: settingsPopup.open()
    }

    // ---- Buttons -----------------------------------------------------
    Grid {
        id: buttonGrid
        anchors.top: statusRow.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: switchpanel.fontBase * 0.03
        columns: 4
        rows: 2
        spacing: switchpanel.fontBase * 0.03

        Repeater {
            model: CanSwitches.buttonCount

            Rectangle {
                id: switchButton
                property var cfg: CanSwitches.buttons[index]
                property bool isOn: (CanSwitches.switchStates >> index) & 1

                width: (buttonGrid.width - buttonGrid.spacing * (buttonGrid.columns - 1)) / buttonGrid.columns
                height: (buttonGrid.height - buttonGrid.spacing * (buttonGrid.rows - 1)) / buttonGrid.rows
                radius: height * 0.08
                color: isOn ? cfg.onColor : cfg.offColor
                border.width: touch.pressed ? height * 0.04 : height * 0.015
                border.color: touch.pressed ? "white" : Qt.darker(color, 1.6)

                Text {
                    anchors.fill: parent
                    anchors.margins: parent.height * 0.08
                    text: switchButton.cfg.label
                    color: switchButton.isOn ? switchButton.cfg.onTextColor : switchButton.cfg.offTextColor
                    font.pixelSize: parent.height * 0.17
                    font.bold: true
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 8
                }

                Text {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: parent.height * 0.05
                    text: (switchButton.cfg.momentary ? "MOM  " : "") + "B" + (index + 1)
                    color: switchButton.isOn ? switchButton.cfg.onTextColor : switchButton.cfg.offTextColor
                    opacity: 0.6
                    font.pixelSize: parent.height * 0.08
                }

                MouseArea {
                    id: touch
                    anchors.fill: parent
                    onPressed: CanSwitches.press(index)
                    // Releasing outside the button (finger slid off) doesn't
                    // count as a tap for latching buttons.
                    onReleased: containsMouse ? CanSwitches.release(index) : CanSwitches.cancel(index)
                    onCanceled: CanSwitches.cancel(index)
                }
            }
        }
    }

    // ---- Settings popup ----------------------------------------------
    Popup {
        id: settingsPopup
        modal: true
        focus: true
        x: switchpanel.width * 0.03
        y: switchpanel.height * 0.03
        width: switchpanel.width * 0.94
        height: switchpanel.height * 0.94
        closePolicy: Popup.CloseOnEscape

        property int sel: 0
        property var selCfg: CanSwitches.buttons[sel]
        readonly property real rowH: height * 0.075
        readonly property real fs: rowH * 0.42
        readonly property real labelW: width * 0.15
        readonly property real fieldW: width * 0.28

        background: Rectangle { color: "#202020"; border.color: "gray"; radius: 6 }

        Column {
            anchors.fill: parent
            spacing: settingsPopup.rowH * 0.25

            // -- CAN settings --
            Text {
                text: switchpanel.tr("CAN settings")
                color: "white"; font.bold: true; font.pixelSize: settingsPopup.fs * 1.1
            }
            Row {
                spacing: settingsPopup.width * 0.02
                height: settingsPopup.rowH

                Text { text: switchpanel.tr("Transmit"); color: "white"; font.pixelSize: settingsPopup.fs; anchors.verticalCenter: parent.verticalCenter }
                Switch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: CanSwitches.txEnabled
                    onToggled: CanSwitches.txEnabled = checked
                }
                Text { text: "CAN ID"; color: "white"; font.pixelSize: settingsPopup.fs; anchors.verticalCenter: parent.verticalCenter }
                TextField {
                    id: canIdField
                    width: settingsPopup.width * 0.16
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    text: switchpanel.hexId()
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                    // Accepts hex (0x7D0) or decimal (2000); invalid input
                    // snaps back to the current ID.
                    onEditingFinished: {
                        CanSwitches.setCanIdFromString(text)
                        text = switchpanel.hexId()
                    }
                    Connections {
                        target: CanSwitches
                        onCanIdChanged: canIdField.text = switchpanel.hexId()
                        onExtendedIdChanged: canIdField.text = switchpanel.hexId()
                    }
                }
                CheckBox {
                    id: extIdBox
                    anchors.verticalCenter: parent.verticalCenter
                    text: switchpanel.tr("29-bit ID")
                    font.pixelSize: settingsPopup.fs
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
                Text { text: switchpanel.tr("Interval (ms)"); color: "white"; font.pixelSize: settingsPopup.fs; anchors.verticalCenter: parent.verticalCenter }
                SpinBox {
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    from: 20; to: 1000; stepSize: 10
                    editable: true
                    value: CanSwitches.txIntervalMs
                    onValueModified: CanSwitches.txIntervalMs = value
                }
            }

            // -- Button picker --
            Text {
                text: switchpanel.tr("Buttons")
                color: "white"; font.bold: true; font.pixelSize: settingsPopup.fs * 1.1
            }
            Row {
                spacing: settingsPopup.width * 0.01
                Repeater {
                    model: CanSwitches.buttonCount
                    Button {
                        width: settingsPopup.width * 0.11
                        height: settingsPopup.rowH
                        font.pixelSize: settingsPopup.fs * 0.85
                        text: CanSwitches.buttons[index].label
                        highlighted: settingsPopup.sel === index
                        onClicked: settingsPopup.sel = index
                    }
                }
            }

            // -- Selected button --
            Grid {
                columns: 4
                columnSpacing: settingsPopup.width * 0.02
                rowSpacing: settingsPopup.rowH * 0.2
                verticalItemAlignment: Grid.AlignVCenter

                Text { width: settingsPopup.labelW; text: switchpanel.tr("Label") + " (B" + (settingsPopup.sel + 1) + ")"; color: "white"; font.pixelSize: settingsPopup.fs }
                TextField {
                    id: labelField
                    width: settingsPopup.fieldW
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    text: settingsPopup.selCfg.label
                    maximumLength: 24
                    // Applied per keystroke so the edit can't land on another
                    // button if the selection changes before focus is lost.
                    onTextEdited: CanSwitches.setButtonProperty(settingsPopup.sel, "label", text)
                }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("Type"); color: "white"; font.pixelSize: settingsPopup.fs }
                ComboBox {
                    width: settingsPopup.fieldW
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    model: [switchpanel.tr("Latching (toggle)"), switchpanel.tr("Momentary (hold)")]
                    currentIndex: settingsPopup.selCfg.momentary ? 1 : 0
                    onActivated: CanSwitches.setButtonProperty(settingsPopup.sel, "momentary", index === 1)
                }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("At startup"); color: "white"; font.pixelSize: settingsPopup.fs }
                ComboBox {
                    width: settingsPopup.fieldW
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    enabled: !settingsPopup.selCfg.momentary
                    model: [switchpanel.tr("Off"), switchpanel.tr("On"), switchpanel.tr("Last state")]
                    currentIndex: settingsPopup.selCfg.startupState
                    onActivated: CanSwitches.setButtonProperty(settingsPopup.sel, "startupState", index)
                }

                Item { width: settingsPopup.labelW; height: 1 }
                Item { width: settingsPopup.fieldW; height: 1 }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("On color"); color: "white"; font.pixelSize: settingsPopup.fs }
                SwitchColorCombo {
                    width: settingsPopup.fieldW; height: settingsPopup.rowH; font.pixelSize: settingsPopup.fs
                    colorName: settingsPopup.selCfg.onColor
                    onPicked: CanSwitches.setButtonProperty(settingsPopup.sel, "onColor", name)
                }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("Off color"); color: "white"; font.pixelSize: settingsPopup.fs }
                SwitchColorCombo {
                    width: settingsPopup.fieldW; height: settingsPopup.rowH; font.pixelSize: settingsPopup.fs
                    colorName: settingsPopup.selCfg.offColor
                    onPicked: CanSwitches.setButtonProperty(settingsPopup.sel, "offColor", name)
                }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("On text color"); color: "white"; font.pixelSize: settingsPopup.fs }
                SwitchColorCombo {
                    width: settingsPopup.fieldW; height: settingsPopup.rowH; font.pixelSize: settingsPopup.fs
                    colorName: settingsPopup.selCfg.onTextColor
                    onPicked: CanSwitches.setButtonProperty(settingsPopup.sel, "onTextColor", name)
                }

                Text { width: settingsPopup.labelW; text: switchpanel.tr("Off text color"); color: "white"; font.pixelSize: settingsPopup.fs }
                SwitchColorCombo {
                    width: settingsPopup.fieldW; height: settingsPopup.rowH; font.pixelSize: settingsPopup.fs
                    colorName: settingsPopup.selCfg.offTextColor
                    onPicked: CanSwitches.setButtonProperty(settingsPopup.sel, "offTextColor", name)
                }
            }

            Row {
                spacing: settingsPopup.width * 0.02
                Button {
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    text: switchpanel.tr("Reset button")
                    onClicked: CanSwitches.resetButton(settingsPopup.sel)
                }
                Button {
                    height: settingsPopup.rowH
                    font.pixelSize: settingsPopup.fs
                    text: switchpanel.tr("Close")
                    onClicked: {
                        labelField.focus = false
                        canIdField.focus = false
                        settingsPopup.close()
                    }
                }
            }
        }
    }
}
