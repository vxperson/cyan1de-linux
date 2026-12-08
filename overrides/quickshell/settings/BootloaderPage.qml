import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: "Bootloader"
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: "Cyan1de Linux uses systemd-boot. It is UEFI-only, so the installer refuses to run in a legacy BIOS session."
    }

    SectionCard {
        Layout.fillWidth: true
        title: "SYSTEMD-BOOT"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 150
                    text: "Loader"
                }

                Text {
                    Layout.fillWidth: true
                    text: "systemd-boot (UEFI only)"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 150
                    text: "Default entry"
                }

                Text {
                    Layout.fillWidth: true
                    text: "cyan1de-linux"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            SliderField {
                Layout.fillWidth: true
                label: "Menu timeout"
                from: 1
                to: 30
                stepSize: 1
                suffix: "s"
                value: root.app.bootloaderTimeout
                onMoved: value => {
                    root.app.bootloaderTimeout = Math.round(value);
                    root.app.queueDistroSave();
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 150
                    text: "Console mode"
                }

                OptionCombo {
                    Layout.fillWidth: true
                    options: ["auto", "max", "keep"]
                    selected: root.app.bootloaderConsoleMode
                    onPicked: value => {
                        root.app.bootloaderConsoleMode = value;
                        root.app.queueDistroSave();
                    }
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Allow editing boot entries"
                hint: "Write editor yes to loader.conf"
                checked: root.app.bootloaderEditor
                onToggled: value => {
                    root.app.bootloaderEditor = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Auto-discover entries"
                hint: "List other installed operating systems"
                checked: root.app.bootloaderAutoEntries
                onToggled: value => {
                    root.app.bootloaderAutoEntries = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Auto-discover firmware"
                hint: "Show the firmware setup entry in the boot menu"
                checked: root.app.bootloaderAutoFirmware
                onToggled: value => {
                    root.app.bootloaderAutoFirmware = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Quiet boot"
                hint: "Hide kernel messages on the installed system"
                checked: root.app.bootloaderQuiet
                onToggled: value => {
                    root.app.bootloaderQuiet = value;
                    root.app.queueDistroSave();
                }
            }

            Text {
                Layout.fillWidth: true
                text: "The live ISO always boots quietly. The installed system is verbose unless Quiet boot is enabled."
                font.family: Theme.mono
                font.pixelSize: 9
                color: Theme.dim
                wrapMode: Text.WordWrap
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        SettingsButton {
            icon: "󰄬"
            text: "Apply all settings"
            primary: true
            onClicked: root.app.applyAll()
        }

        Item { Layout.fillWidth: true }
    }
}
