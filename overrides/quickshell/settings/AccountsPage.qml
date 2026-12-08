import QtQuick
import QtQuick.Layouts
import Quickshell.Io

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: "Accounts"
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: "The primary account created by the installer. The live session account is separate and is not carried over."
    }

    SectionCard {
        Layout.fillWidth: true
        title: "PRIMARY ACCOUNT"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            TextFieldRow {
                Layout.fillWidth: true
                label: "Username"
                value: root.app.accountUsername
                placeholder: "cyan"
                onEdited: value => {
                    root.app.accountUsername = value.trim().toLowerCase();
                    root.app.queueDistroSave();
                }
            }

            TextFieldRow {
                Layout.fillWidth: true
                label: "Full name"
                value: root.app.accountFullName
                placeholder: "Optional"
                monoValue: false
                onEdited: value => {
                    root.app.accountFullName = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Administrator"
                hint: "Add the account to wheel so it can use sudo"
                checked: root.app.accountAdmin
                onToggled: value => {
                    root.app.accountAdmin = value;
                    root.app.queueDistroSave();
                }
            }

            ToggleRow {
                Layout.fillWidth: true
                label: "Automatic login"
                hint: "Sign in on tty1 and start the desktop at boot"
                checked: root.app.accountAutologin
                onToggled: value => {
                    root.app.accountAutologin = value;
                    root.app.queueDistroSave();
                }
            }

            PasswordRow {
                Layout.fillWidth: true
                label: "Password"
                value: root.app.accountPassword
                placeholder: root.app.accountPasswordHash !== ""
                    ? "A password is already set" : "Password for the installed system"
                onEdited: value => root.app.accountPassword = value
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    icon: "󰌾"
                    text: root.app.accountPasswordHash !== ""
                        ? "Change password" : "Set password"
                    primary: true
                    onClicked: {
                        if (root.app.accountPassword.length === 0) {
                            root.app.setStatus("Enter a password first", Theme.yellow);
                            return;
                        }
                        hashProc.running = false;
                        hashProc.running = true;
                    }
                }

                SettingsButton {
                    icon: "󰅖"
                    text: "Clear"
                    visible: root.app.accountPasswordHash !== ""
                    onClicked: {
                        root.app.accountPasswordHash = "";
                        root.app.accountPassword = "";
                        root.app.saveDistro();
                        root.app.setStatus("Password cleared", Theme.yellow);
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.app.accountPasswordHash !== ""
                        ? "Password set" : "No password set"
                    font.family: Theme.mono
                    font.pixelSize: 9
                    color: root.app.accountPasswordHash !== ""
                        ? Theme.green : Theme.dim
                }
            }

            Text {
                Layout.fillWidth: true
                text: "A password is required to install. If you leave this empty the installer asks for one."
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

    Process {
        id: hashProc
        command: ["openssl", "passwd", "-6", "-stdin"]
        stdinEnabled: true

        onStarted: hashProc.write(root.app.accountPassword + "\n")

        stdout: StdioCollector {
            onStreamFinished: {
                const hash = String(text).trim();
                if (hash.length === 0) {
                    root.app.setStatus("Could not hash the password", Theme.red);
                    return;
                }
                root.app.accountPasswordHash = hash;
                root.app.accountPassword = "";
                root.app.saveDistro();
                root.app.setStatus("Password set for " + root.app.accountUsername,
                    Theme.green);
            }
        }

        onExited: function (exitCode) {
            if (exitCode !== 0)
                root.app.setStatus("Could not hash the password", Theme.red);
        }
    }
}
