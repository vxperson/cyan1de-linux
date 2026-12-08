import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: I18n.t("boot.title")
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.t("boot.subtitle")
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("boot.section")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 150
                    text: I18n.t("boot.loader")
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("boot.loader_value")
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
                    text: I18n.t("boot.default")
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
                label: I18n.t("boot.timeout")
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
                    text: I18n.t("boot.console")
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
                label: I18n.t("boot.editor")
                hint: I18n.t("boot.editor_hint")
                checked: root.app.bootloaderEditor
                onToggled: value => {
                    root.app.bootloaderEditor = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: I18n.t("boot.auto_entries")
                hint: I18n.t("boot.auto_entries_hint")
                checked: root.app.bootloaderAutoEntries
                onToggled: value => {
                    root.app.bootloaderAutoEntries = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: I18n.t("boot.auto_firmware")
                hint: I18n.t("boot.auto_firmware_hint")
                checked: root.app.bootloaderAutoFirmware
                onToggled: value => {
                    root.app.bootloaderAutoFirmware = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: I18n.t("boot.quiet")
                hint: I18n.t("boot.quiet_hint")
                checked: root.app.bootloaderQuiet
                onToggled: value => {
                    root.app.bootloaderQuiet = value;
                    root.app.queueDistroSave();
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("boot.installed_note")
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
            text: I18n.t("applyAll")
            primary: true
            onClicked: root.app.applyAll()
        }

        Item { Layout.fillWidth: true }
    }
}
