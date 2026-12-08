import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: root

    implicitHeight: 44
    leftPadding: 14
    rightPadding: 14
    font.family: Theme.mono
    font.pixelSize: 12
    color: Theme.text
    placeholderTextColor: Theme.dim
    selectionColor: "#7cc7f5"
    selectedTextColor: "#071018"
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: 10
        color: "#22ffffff"
        border.width: 1
        border.color: root.activeFocus ? "#7cc7f5" : "#35ffffff"
    }
}
