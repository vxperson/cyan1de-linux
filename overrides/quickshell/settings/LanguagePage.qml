import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: "Language & Region"
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: "Language, timezone and keyboard for the installed system. Apply also updates the live hostname, timezone and locale."
    }

    SectionCard {
        Layout.fillWidth: true
        title: "LANGUAGE & REGION"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 132
                    text: "Language"
                }

                OptionCombo {
                    Layout.fillWidth: true
                    options: ["en_US.UTF-8", "en_GB.UTF-8", "de_DE.UTF-8",
                        "fr_FR.UTF-8", "es_ES.UTF-8", "it_IT.UTF-8",
                        "nl_NL.UTF-8", "pl_PL.UTF-8", "pt_BR.UTF-8",
                        "ru_RU.UTF-8", "ja_JP.UTF-8", "zh_CN.UTF-8"]
                    selected: root.app.distroLocale
                    onPicked: value => {
                        root.app.distroLocale = value;
                        root.app.queueDistroSave();
                    }
                }
            }

            TextFieldRow {
                Layout.fillWidth: true
                label: "Timezone"
                value: root.app.distroTimezone
                placeholder: "Europe/Berlin"
                onEdited: value => {
                    root.app.distroTimezone = value.trim();
                    root.app.queueDistroSave();
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 132
                    text: "Keyboard"
                }

                OptionCombo {
                    Layout.fillWidth: true
                    options: ["us", "gb", "de", "fr", "es", "it", "nl",
                        "pl", "pt", "br", "ru", "jp", "cn"]
                    selected: root.app.distroKeyboard
                    onPicked: value => {
                        root.app.distroKeyboard = value;
                        root.app.queueDistroSave();
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: "The session keyboard layout is changed on the Input page. This value is used for the console and the installed system."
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
