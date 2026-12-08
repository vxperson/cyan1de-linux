import io.calamares.ui 1.0
import io.calamares.core 1.0
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: sidebar

    width: parent ? parent.width : 252
    height: parent ? parent.height : 720

    gradient: Gradient {
        GradientStop { position: 0.0; color: "#22354f" }
        GradientStop { position: 0.55; color: "#1b2b43" }
        GradientStop { position: 1.0; color: "#152238" }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Image {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                source: "file:/" + Branding.imagePath(Branding.ProductLogo)
                sourceSize.width: 104
                sourceSize.height: 104
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    text: "Cyan1de"
                    color: "#eef4ff"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                }

                Text {
                    text: "v2026.12"
                    color: "#5f6a80"
                    font.family: "JetBrainsMono Nerd Font Mono"
                    font.pixelSize: 10
                }
            }
        }

        Item { Layout.preferredHeight: 26 }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#2b405d"
        }

        Item { Layout.preferredHeight: 18 }

        Text {
            text: qsTr("INSTALLATION")
            color: "#5f6a80"
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 9
            font.weight: Font.DemiBold
            font.letterSpacing: 1.5
        }

        Item { Layout.preferredHeight: 10 }

        Column {
            id: steps
            Layout.fillWidth: true
            spacing: 3

            Repeater {
                model: ViewManager

                delegate: Item {
                    id: stepRow
                    required property int index
                    required property string display

                    readonly property bool current:
                        index === ViewManager.currentStepIndex
                    readonly property bool done:
                        index < ViewManager.currentStepIndex

                    width: steps.width
                    height: 44

                    Rectangle {
                        anchors.fill: parent
                        radius: 11
                        color: stepRow.current
                            ? "#243a58" : "transparent"
                        border.width: stepRow.current ? 1 : 0
                        border.color: "#35506f"

                        Behavior on color {
                            ColorAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Rectangle {
                        id: bubble
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 23
                        height: 23
                        radius: 12
                        color: stepRow.current ? "#7cc7f5"
                            : (stepRow.done ? "#2b6d8f" : "#20344f")
                        border.width: 1
                        border.color: stepRow.current ? "#7cc7f5" : "#35506f"

                        Behavior on color {
                            ColorAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: stepRow.done ? "✓" : String(stepRow.index + 1)
                            color: stepRow.current ? "#071018"
                                : (stepRow.done ? "#d8f2ff" : "#6f7d92")
                            font.family: "JetBrainsMono Nerd Font Mono"
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        anchors.left: bubble.right
                        anchors.leftMargin: 11
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: stepRow.display
                        color: stepRow.current ? "#eef4ff"
                            : (stepRow.done ? "#8b96ab" : "#667386")
                        font.family: "JetBrainsMono Nerd Font Mono"
                        font.pixelSize: 10
                        elide: Text.ElideRight

                        Behavior on color {
                            ColorAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: "#2b405d"
        }

        Item { Layout.preferredHeight: 12 }

        Text {
            Layout.fillWidth: true
            text: qsTr("Cyan1de Linux · Calamares")
            color: "#5f6a80"
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 9
            elide: Text.ElideRight
        }
    }
}
