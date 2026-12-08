import QtQuick
import QtQuick.Layouts
import Quickshell.Io

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: I18n.t("acc.title")
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.t("acc.subtitle")
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("acc.section")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            TextFieldRow {
                Layout.fillWidth: true
                label: I18n.t("acc.username")
                value: root.app.accountUsername
                placeholder: "cyan"
                onEdited: value => {
                    root.app.accountUsername = value.trim().toLowerCase();
                    root.app.queueDistroSave();
                }
            }

            TextFieldRow {
                Layout.fillWidth: true
                label: I18n.t("acc.fullname")
                value: root.app.accountFullName
                placeholder: I18n.t("acc.optional")
                monoValue: false
                onEdited: value => {
                    root.app.accountFullName = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: I18n.t("acc.admin")
                hint: I18n.t("acc.admin_hint")
                checked: root.app.accountAdmin
                onToggled: value => {
                    root.app.accountAdmin = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: I18n.t("acc.autologin")
                hint: I18n.t("acc.autologin_hint")
                checked: root.app.accountAutologin
                onToggled: value => {
                    root.app.accountAutologin = value;
                    root.app.queueDistroSave();
                }
            }

            PasswordRow {
                Layout.fillWidth: true
                label: I18n.t("acc.password")
                value: root.app.accountPassword
                placeholder: root.app.accountPasswordHash !== ""
                    ? I18n.t("acc.password_set")
                    : I18n.t("acc.password_placeholder")
                onEdited: value => root.app.accountPassword = value
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    icon: "󰌾"
                    text: root.app.accountPasswordHash !== ""
                        ? I18n.t("acc.change_password")
                        : I18n.t("acc.set_password")
                    primary: true
                    onClicked: {
                        if (root.app.accountPassword.length === 0) {
                            root.app.setStatus(I18n.t("acc.enter_password"), Theme.yellow);
                            return;
                        }
                        hashProc.running = false;
                        hashProc.running = true;
                    }
                }

                SettingsButton {
                    icon: "󰅖"
                    text: I18n.t("acc.clear")
                    visible: root.app.accountPasswordHash !== ""
                    onClicked: {
                        root.app.accountPasswordHash = "";
                        root.app.accountPassword = "";
                        root.app.saveDistro();
                        root.app.setStatus(I18n.t("acc.password_cleared"), Theme.yellow);
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.app.accountPasswordHash !== ""
                        ? I18n.t("acc.password_set") : I18n.t("acc.no_password")
                    font.family: Theme.mono
                    font.pixelSize: 9
                    color: root.app.accountPasswordHash !== ""
                        ? Theme.green : Theme.dim
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("acc.required_note")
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

    Process {
        id: hashProc
        command: ["openssl", "passwd", "-6", "-stdin"]
        stdinEnabled: true

        onStarted: hashProc.write(root.app.accountPassword + "\n")

        stdout: StdioCollector {
            onStreamFinished: {
                const hash = String(text).trim();
                if (hash.length === 0) {
                    root.app.setStatus(I18n.t("acc.hash_failed"), Theme.red);
                    return;
                }
                root.app.accountPasswordHash = hash;
                root.app.accountPassword = "";
                root.app.saveDistro();
                root.app.setStatus(I18n.t("acc.password_set_for")
                    + root.app.accountUsername, Theme.green);
            }
        }

        onExited: function (exitCode) {
            if (exitCode !== 0)
                root.app.setStatus(I18n.t("acc.hash_failed"), Theme.red);
        }
    }
}
