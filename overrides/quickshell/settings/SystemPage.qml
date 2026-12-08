import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: "System"
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: "Hostname, distro release information and the installation entry point."
    }

    SectionCard {
        Layout.fillWidth: true
        title: "IDENTITY"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            TextFieldRow {
                Layout.fillWidth: true
                label: "Hostname"
                value: root.app.distroHostname
                onEdited: value => {
                    root.app.distroHostname = value.trim();
                    root.app.queueDistroSave();
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Apply updates the running live hostname as well as the value used by the installer."
                font.family: Theme.mono
                font.pixelSize: 9
                color: Theme.dim
                wrapMode: Text.WordWrap
            }
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: "CYAN1DE LINUX"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 18
                rowSpacing: 5

                SettingLabel { text: "Version" }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroVersion !== "" ? root.app.distroVersion : "development"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }

                SettingLabel { text: "Config commit" }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroConfigCommit !== "" ? root.app.distroConfigCommit : "unknown"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }

                SettingLabel { text: "Build date" }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroBuildDate !== "" ? root.app.distroBuildDate : "unknown"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }

                SettingLabel { text: "Bootloader" }
                Text {
                    Layout.fillWidth: true
                    text: "systemd-boot (UEFI only)"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                SettingsButton {
                    icon: "󰈔"
                    text: "Open distro settings"
                    onClicked: root.app.openFile(root.app.distroPath)
                }

                Item { Layout.fillWidth: true }

                SettingsButton {
                    icon: "󰒓"
                    text: "Install Cyan1de Linux"
                    primary: true
                    onClicked: root.app.launchInstaller()
                }
            }

            Text {
                Layout.fillWidth: true
                text: "The installer requires UEFI firmware. Your accounts, language and bootloader settings are used as defaults."
                font.family: Theme.mono
                font.pixelSize: 9
                color: Theme.dim
                wrapMode: Text.WordWrap
            }
        }
    }
}
