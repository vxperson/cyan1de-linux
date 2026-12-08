import QtQuick
import QtQuick.Layouts

Item {
    id: show

    property bool activatedInCalamares: false
    property int tipIndex: 0

    function onActivate() {
        show.activatedInCalamares = true;
        show.tipIndex = 0;
        tipTimer.start();
        pulse.start();
    }

    function onLeave() {
        show.activatedInCalamares = false;
        tipTimer.stop();
        pulse.stop();
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#22354f" }
            GradientStop { position: 0.55; color: "#1e2c43" }
            GradientStop { position: 1.0; color: "#152238" }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 0

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 300
            Layout.preferredHeight: 300

            Rectangle {
                id: outerRing
                anchors.centerIn: parent
                width: 240
                height: 240
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: "#2b4a63"
                opacity: 0.7

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: 18000
                    loops: Animation.Infinite
                    running: show.activatedInCalamares
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.topMargin: -3
                    width: 6
                    height: 6
                    radius: 3
                    color: "#7cc7f5"
                }
            }

            Rectangle {
                id: midRing
                anchors.centerIn: parent
                width: 188
                height: 188
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: "#1d394f"
                opacity: 0.7

                RotationAnimator on rotation {
                    from: 360
                    to: 0
                    duration: 24000
                    loops: Animation.Infinite
                    running: show.activatedInCalamares
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: -3
                    width: 5
                    height: 5
                    radius: 3
                    color: "#7cc7f5"
                }
            }

            Rectangle {
                id: glow
                anchors.centerIn: parent
                width: 156
                height: 156
                radius: width / 2
                color: "#7cc7f5"
                opacity: 0.14

                SequentialAnimation on scale {
                    id: pulse
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 0.86
                        to: 1.12
                        duration: 2400
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        from: 1.12
                        to: 0.86
                        duration: 2400
                        easing.type: Easing.InOutQuad
                    }
                }
            }

            Image {
                anchors.centerIn: parent
                width: 136
                height: 136
                source: "logo.png"
                sourceSize.width: 272
                sourceSize.height: 272
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
            }
        }

        Item { Layout.preferredHeight: 10 }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: qsTr("Installing Cyan1de Linux")
            color: "#eef4ff"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 26
            font.weight: Font.DemiBold
        }

        Item { Layout.preferredHeight: 8 }

        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 520
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Writing the system, installing the desktop and applying your configuration.")
            color: "#8b96ab"
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 11
            wrapMode: Text.WordWrap
        }

        Item { Layout.preferredHeight: 30 }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 380
            Layout.preferredHeight: 6
            radius: 3
            color: "#17222e"

            Rectangle {
                id: progressPulse
                width: 120
                height: parent.height
                radius: 3
                color: "#7cc7f5"

                SequentialAnimation on x {
                    loops: Animation.Infinite
                    running: show.activatedInCalamares
                    NumberAnimation {
                        from: -120
                        to: 380
                        duration: 1800
                        easing.type: Easing.InOutQuad
                    }
                }

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    running: show.activatedInCalamares
                    NumberAnimation {
                        from: 0.55
                        to: 1.0
                        duration: 900
                        easing.type: Easing.InOutQuad
                    }
                    NumberAnimation {
                        from: 1.0
                        to: 0.55
                        duration: 900
                        easing.type: Easing.InOutQuad
                    }
                }
            }
        }

        Item { Layout.preferredHeight: 26 }

        Text {
            id: tip
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 540
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Fetching the latest Cyan1de desktop configuration…")
            color: "#5f6a80"
            font.family: "JetBrainsMono Nerd Font Mono"
            font.pixelSize: 10
            wrapMode: Text.WordWrap

            Behavior on opacity { NumberAnimation { duration: 260 } }

            ListModel {
                id: tips
                ListElement { text: "Fetching the latest Cyan1de desktop configuration…" }
                ListElement { text: "Setting up your account, locale and keyboard…" }
                ListElement { text: "Installing systemd-boot and the kernel…" }
                ListElement { text: "Your live session is still running while this finishes." }
                ListElement { text: "Almost there. The new system will boot straight into Hyprland." }
            }

            Timer {
                id: tipTimer
                interval: 4200
                repeat: true
                running: false
                onTriggered: {
                    show.tipIndex = (show.tipIndex + 1) % tips.count;
                    tip.text = tips.get(show.tipIndex).text;
                }
            }
        }
    }
}
