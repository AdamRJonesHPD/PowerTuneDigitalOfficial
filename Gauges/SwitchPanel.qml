import QtQuick 2.8
import QtQuick.Controls 2.3

// Virtual CAN switch panel: 8 buttons whose states are sent as bits of
// byte 0 in a CAN frame (bit 0 = switch 1). Backend: CanSwitchPanel
// (context property "CanSwitches"). Setup and CAN status live in the
// "CAN Switches" settings tab (Settings/canswitches.qml).
Item {
    id: switchpanel
    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    Grid {
        id: buttonGrid
        anchors.fill: parent
        anchors.margins: Math.min(switchpanel.width, switchpanel.height) * 0.03
        columns: 4
        rows: 2
        spacing: Math.min(switchpanel.width, switchpanel.height) * 0.03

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
}
