import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var app

    readonly property var localeOptions: [
        "en_US.UTF-8", "en_GB.UTF-8", "de_DE.UTF-8", "fr_FR.UTF-8",
        "es_ES.UTF-8", "it_IT.UTF-8", "nl_NL.UTF-8", "pl_PL.UTF-8",
        "pt_BR.UTF-8", "ru_RU.UTF-8", "ja_JP.UTF-8", "zh_CN.UTF-8",
        "tr_TR.UTF-8"
    ]
    readonly property var localeLabels: ({
        "en_US.UTF-8": "English (United States)",
        "en_GB.UTF-8": "English (United Kingdom)",
        "de_DE.UTF-8": "Deutsch (Deutschland)",
        "fr_FR.UTF-8": "Français (France)",
        "es_ES.UTF-8": "Español (España)",
        "it_IT.UTF-8": "Italiano (Italia)",
        "nl_NL.UTF-8": "Nederlands (Nederland)",
        "pl_PL.UTF-8": "Polski (Polska)",
        "pt_BR.UTF-8": "Português (Brasil)",
        "ru_RU.UTF-8": "Русский (Россия)",
        "ja_JP.UTF-8": "日本語 (日本)",
        "zh_CN.UTF-8": "中文 (中国)",
        "tr_TR.UTF-8": "Türkçe (Türkiye)"
    })

    spacing: 14

    Text {
        text: I18n.t("lang.title")
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.t("lang.subtitle")
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("lang.section")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingLabel {
                    Layout.preferredWidth: 132
                    text: I18n.t("lang.language")
                }

                OptionCombo {
                    Layout.fillWidth: true
                    options: root.localeOptions
                    labels: root.localeLabels
                    selected: root.app.distroLocale
                    onPicked: value => {
                        root.app.distroLocale = value;
                        I18n.code = root.app.uiLanguage(value);
                        root.app.queueDistroSave();
                    }
                }
            }

            TextFieldRow {
                Layout.fillWidth: true
                label: I18n.t("lang.timezone")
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
                    text: I18n.t("lang.keyboard")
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
                text: I18n.t("lang.note")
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
