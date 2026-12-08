import QtQuick

Item {
    id: root

    property string text: ""
    property bool primary: false
    property bool danger: false
    property bool enabled: true

    signal clicked()

    implicitWidth: label.implicitWidth + 36
    implicitHeight: 42

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: !root.enabled
            ? "#22344d"
            : (root.primary
                ? (hover.containsMouse ? Qt.lighter("#7cc7f5", 1.08) : "#7cc7f5")
                : (root.danger
                    ? (hover.containsMouse ? "#5a2830" : "#3a1d24")
                    : (hover.containsMouse ? "#2b4160" : "#20344f")))
        border.width: root.primary ? 0 : 1
        border.color: root.danger ? "#7a3340" : "#35506f"
        opacity: root.enabled ? 1.0 : 0.45
        scale: root.enabled && hover.containsMouse ? 1.02 : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: 120
                easing.type: Easing.OutCubic
            }
        }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.primary ? "#071018" : Theme.text
        font.family: Theme.mono
        font.pixelSize: 10
        font.weight: root.primary ? Font.DemiBold : Font.Normal
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.enabled) root.clicked()
    }
}
