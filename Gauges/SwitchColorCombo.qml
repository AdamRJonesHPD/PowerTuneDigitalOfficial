import QtQuick 2.8
import QtQuick.Controls 2.3

// Colour picker for the CAN switch panel setup, using the same named colours
// (Gauges/ColorList.qml) as the dashboard editors. Kept as its own file
// rather than an inline component, which would need Qt 5.15+.
ComboBox {
    id: cc
    property string colorName
    signal picked(string name)

    model: ColorList {}
    textRole: "itemColor"

    function sync() {
        for (var i = 0; i < model.count; ++i) {
            if (model.get(i).itemColor === colorName) {
                currentIndex = i
                return
            }
        }
        currentIndex = -1
    }
    onColorNameChanged: sync()
    Component.onCompleted: sync()
    onActivated: picked(model.get(index).itemColor)

    delegate: ItemDelegate {
        width: cc.width
        height: cc.height
        Rectangle {
            anchors.fill: parent
            color: itemColor
            Text {
                anchors.centerIn: parent
                text: itemColor
                font.pixelSize: cc.font.pixelSize
            }
        }
    }
    background: Rectangle {
        color: cc.colorName
        border.color: "gray"
    }
}
