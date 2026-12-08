import io.calamares.ui 1.0
import io.calamares.core 1.0
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: navigation

    width: parent ? parent.width : 1120
    height: 74
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: "#17253a"
        opacity: 0.94
    }

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: "#2b405d"
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        spacing: 10

        Rectangle {
            id: backButton
            Layout.preferredWidth: 108
            Layout.preferredHeight: 40
            radius: 20
            visible: ViewManager.backAndNextVisible
            enabled: ViewManager.backEnabled
            color: backMouse.containsMouse && enabled
                ? "#243a58" : "#1a2b43"
            border.width: 1
            border.color: enabled ? "#35506f" : "#22344d"
            opacity: enabled ? 1.0 : 0.45

            Text {
                anchors.centerIn: parent
                text: qsTr("Back")
                color: "#8b96ab"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (ViewManager.backEnabled) ViewManager.back()
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            visible: ViewManager.backAndNextVisible
            text: qsTr("Step %1 of %2")
                .arg(ViewManager.currentStepIndex + 1)
                .arg(ViewManager.rowCount())
            color: "#5f6a80"
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 9
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            id: cancelButton
            Layout.preferredWidth: 96
            Layout.preferredHeight: 40
            radius: 20
            visible: ViewManager.quitVisible
                && (ViewManager.currentStepIndex < ViewManager.rowCount() - 1)
            enabled: ViewManager.quitEnabled
            color: cancelMouse.containsMouse && enabled
                ? "#1a1418" : "transparent"
            opacity: enabled ? 0.9 : 0.35

            Text {
                anchors.centerIn: parent
                text: qsTr("Cancel")
                color: "#8b96ab"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
            }

            MouseArea {
                id: cancelMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (ViewManager.quitEnabled) ViewManager.quit()
            }
        }

        Rectangle {
            id: nextButton
            Layout.preferredWidth: 156
            Layout.preferredHeight: 40
            radius: 20
            visible: ViewManager.backAndNextVisible
            enabled: ViewManager.nextEnabled
            color: !enabled ? "#16202c"
                : (nextMouse.containsMouse ? "#9bd7fb" : "#7cc7f5")
            opacity: enabled ? 1.0 : 0.45
            scale: nextMouse.containsMouse && enabled ? 1.02 : 1.0

            Behavior on scale {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }

            readonly property bool lastStep:
                ViewManager.currentStepIndex >= ViewManager.rowCount() - 1
            readonly property bool installStep:
                ViewManager.currentStepIndex === ViewManager.rowCount() - 3

            Text {
                anchors.centerIn: parent
                text: nextButton.installStep
                    ? qsTr("Install")
                    : (nextButton.lastStep ? qsTr("Finish") : qsTr("Next"))
                color: "#071018"
                font.family: "JetBrainsMono Nerd Font Mono"
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            MouseArea {
                id: nextMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (ViewManager.nextEnabled) ViewManager.next()
            }
        }
    }
}
