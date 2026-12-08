pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "shared"

// Live-ISO installer launcher. This is the glass panel opened by the
// "Install Cyan1de" pill in the top bar. The actual guided install is
// Calamares; this panel is only the animated front door.
ShellRoot {
    id: root

    property real reveal: 0

    Behavior on reveal {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }

    property bool launching: false
    property bool uefi: true
    property string errorText: ""

    Process {
        command: ["test", "-d", "/sys/firmware/efi"]
        running: true
        onExited: function (code) { root.uefi = (code === 0) }
    }

    function startInstall() {
        if (!root.uefi) {
            root.errorText = "Cyan1de Linux needs UEFI. Reboot the live ISO in UEFI mode.";
            return;
        }
        if (root.launching)
            return;
        root.launching = true;
        root.errorText = "";

        const command = ["sudo", "-n", "env",
            "XDG_RUNTIME_DIR=" + (Quickshell.env("XDG_RUNTIME_DIR") || ""),
            "QT_QPA_PLATFORM=wayland"];
        const display = Quickshell.env("WAYLAND_DISPLAY");
        if (display)
            command.push("WAYLAND_DISPLAY=" + display);
        command.push("calamares");

        Quickshell.execDetached(command);
        Qt.quit();
    }

    function cancel() {
        Qt.quit();
    }

    Component.onCompleted: root.reveal = 1

    PanelWindow {
        id: window

        visible: true
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusiveZone: 0
        color: "transparent"
        focusable: true

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-installer-launcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        DesktopBackdrop {
            id: backdrop
            screen: window.screen
            wallpaperSource: Theme.resolvedWallpaper.length > 0
                ? "file://" + Theme.resolvedWallpaper : ""
            wallpaperMode: Theme.wallpaperMode
            backgroundColor: Theme.bg
            active: true
            opacity: 0.001
        }

        Rectangle {
            anchors.fill: parent
            color: "#66060a10"
            opacity: root.reveal
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.cancel()
        }

        Rectangle {
            id: card

            readonly property real fitScale: Math.max(0.7, Math.min(1,
                (parent.width - 80) / 660, (parent.height - 80) / 520))

            width: 660
            height: 520
            anchors.centerIn: parent
            radius: Theme.panelRadius
            color: Theme.glassEnabled ? "transparent" : Theme.surface
            border.width: Theme.glassEnabled ? 0 : 1
            border.color: Theme.border
            opacity: root.reveal
            scale: (Theme.motionEnterScale
                + (1 - Theme.motionEnterScale) * root.reveal) * fitScale

            Loader {
                anchors.fill: parent
                active: Theme.glassEnabled
                sourceComponent: Component {
                    GlassSurface {
                        anchors.fill: parent
                        radius: card.radius
                        active: Theme.glassEnabled
                        backdrop: backdrop
                        hideBackdrop: false
                        sourceRect: {
                            const p = card.mapToItem(window.contentItem, 0, 0);
                            const s = card.scale;
                            return Qt.rect(p.x, p.y,
                                card.width * s, card.height * s);
                        }
                        margin: 48
                        pad: 10
                        blur: Theme.glassBlur * 1.4
                        tint: Theme.glassTint * 0.55
                        tintColor: Theme.surface
                        lighten: 0
                        grain: 0
                        lift: Theme.glassLift * 0.7
                        strength: Theme.glassStrength
                        dark: !Theme.lightMode
                        fallbackColor: Qt.rgba(Theme.surface.r,
                            Theme.surface.g, Theme.surface.b, 0.92)
                        z: -1
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 34
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18

                    Item {
                        Layout.preferredWidth: 118
                        Layout.preferredHeight: 118

                        Rectangle {
                            id: glow
                            anchors.centerIn: parent
                            width: 104
                            height: width
                            radius: width / 2
                            color: Theme.accent

                            SequentialAnimation on scale {
                                loops: Animation.Infinite
                                NumberAnimation {
                                    from: 0.92
                                    to: 1.18
                                    duration: 2200
                                    easing.type: Easing.InOutQuad
                                }
                                NumberAnimation {
                                    from: 1.18
                                    to: 0.92
                                    duration: 2200
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                NumberAnimation {
                                    from: 0.10
                                    to: 0.24
                                    duration: 2200
                                    easing.type: Easing.InOutQuad
                                }
                                NumberAnimation {
                                    from: 0.24
                                    to: 0.10
                                    duration: 2200
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 104
                            height: 104
                            source: "file:///usr/share/cyan1de/logo.png"
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Install Cyan1de"
                            font.family: Theme.font
                            font.pixelSize: 30
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "A guided installation with Calamares"
                            font.family: Theme.mono
                            font.pixelSize: 12
                            color: Theme.subtext
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Your live session keeps running while the installer works."
                            font.family: Theme.mono
                            font.pixelSize: 10
                            color: Theme.dim
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                Item { Layout.preferredHeight: 24 }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.border
                }

                Item { Layout.preferredHeight: 20 }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 18
                    rowSpacing: 14

                    Repeater {
                        model: [
                            { icon: "󰗊", title: "Language & region",
                              detail: "Locale, timezone and keyboard" },
                            { icon: "󰋊", title: "Disk & bootloader",
                              detail: "Erase a disk and install systemd-boot" },
                            { icon: "󰀄", title: "User account",
                              detail: "Name, password and hostname" },
                            { icon: "󰒓", title: "Cyan1de desktop",
                              detail: "The latest config from the main repository" }
                        ]

                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 10

                            Text {
                                text: modelData.icon
                                font.family: Theme.font
                                font.pixelSize: 18
                                color: Theme.accent
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: modelData.title
                                    font.family: Theme.mono
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.detail
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    color: Theme.dim
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    visible: root.errorText !== ""
                    text: root.errorText
                    font.family: Theme.mono
                    font.pixelSize: 10
                    color: Theme.red
                    wrapMode: Text.WordWrap
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.uefi
                    text: "Cyan1de Linux needs UEFI. Reboot the live ISO in UEFI mode."
                    font.family: Theme.mono
                    font.pixelSize: 10
                    color: Theme.red
                    wrapMode: Text.WordWrap
                }

                Item { Layout.preferredHeight: 10 }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 118
                        Layout.preferredHeight: 42
                        radius: 21
                        color: cancelMouse.containsMouse
                            ? Theme.hover : Theme.surfaceAlt
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: Theme.mono
                            font.pixelSize: 11
                            color: Theme.subtext
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancel()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 220
                        Layout.preferredHeight: 42
                        radius: 21
                        color: startMouse.containsMouse
                            ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
                        scale: startMouse.containsMouse ? 1.02 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: 120
                                easing.type: Easing.OutCubic
                            }
                        }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "󰇚"
                                font.family: Theme.font
                                font.pixelSize: 15
                                color: Theme.accentInk
                            }

                            Text {
                                text: root.launching
                                    ? "Opening installer…" : "Start installation"
                                font.family: Theme.mono
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.accentInk
                            }
                        }

                        MouseArea {
                            id: startMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.launching
                            onClicked: root.startInstall()
                        }
                    }
                }
            }
        }
    }
}
