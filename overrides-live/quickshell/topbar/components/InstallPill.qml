import QtQuick
import Quickshell

// Live-ISO only. Opens the glass installer launcher.
Item {
    id: root

    readonly property int pillHeight: 28
    implicitWidth: pill.width + 14
    implicitHeight: pillHeight

    Rectangle {
        id: pill

        anchors.centerIn: parent
        width: row.implicitWidth + 26
        height: root.pillHeight
        radius: height / 2
        color: hover.containsMouse
            ? Qt.lighter(Theme.accent, 1.06) : Theme.accent
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.35)
        scale: hover.containsMouse ? 1.03 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: 130
                easing.type: Easing.OutCubic
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: "󰇚"
                font.family: Theme.font
                font.pixelSize: 13
                color: Theme.accentInk
            }

            Text {
                text: "Install Cyan1de"
                font.family: Theme.mono
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Theme.accentInk
            }
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(
                ["qs", "-n", "-c", "installer-launcher"])
        }
    }
}
