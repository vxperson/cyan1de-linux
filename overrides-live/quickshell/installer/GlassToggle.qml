import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string label: ""
    property string hint: ""
    property bool checked: false

    signal toggled(bool value)

    implicitHeight: 46

    RowLayout {
        anchors.fill: parent
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: root.label
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 11
            }

            Text {
                Layout.fillWidth: true
                text: root.hint
                color: Theme.dim
                font.family: Theme.mono
                font.pixelSize: 9
                elide: Text.ElideRight
            }
        }

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 22
            radius: 11
            color: root.checked ? "#7cc7f5" : "#2a3f5a"
            border.width: 1
            border.color: root.checked ? "#7cc7f5" : "#35506f"

            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
                width: 16
                height: 16
                radius: 8
                y: 2
                x: root.checked ? parent.width - width - 2 : 2
                color: root.checked ? "#071018" : Theme.subtext

                Behavior on x {
                    NumberAnimation {
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
