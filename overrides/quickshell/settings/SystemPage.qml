import QtQuick
import QtQuick.Layouts
import Quickshell.Io

ColumnLayout {
    id: root

    property var app
    property var info: ({})

    spacing: 14

    function applyInfo(raw) {
        const out = {};
        const lines = String(raw).split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            const split = line.indexOf("|");
            if (split > 0)
                out[line.slice(0, split)] = line.slice(split + 1);
        }
        root.info = out;
    }

    function formatPair(key, suffix) {
        const value = String(root.info[key] || "");
        if (value.length === 0)
            return "—";
        const parts = value.split("|");
        if (parts.length < 2)
            return value;
        const third = parts.length > 2 ? parts[2] : "";
        return parts[0] + " / " + parts[1] + (suffix || "") + (third ? " (" + third + ")" : "");
    }

    function cpuValue() {
        const cpu = root.info.cpu || "—";
        const cores = root.info.cores || "";
        return cores.length > 0 ? cpu + " · " + cores + " " + I18n.t("sys.threads") : cpu;
    }

    readonly property var systemRows: [
        { label: I18n.t("sys.os"), value: root.info.os || "—" },
        { label: I18n.t("sys.kernel"), value: root.info.kernel || "—" },
        { label: I18n.t("sys.arch"), value: root.info.arch || "—" },
        { label: I18n.t("sys.cpu"), value: root.cpuValue() },
        { label: I18n.t("sys.gpu"), value: root.info.gpu || "—" },
        { label: I18n.t("sys.memory"), value: root.formatPair("memory", "") },
        { label: I18n.t("sys.disk"), value: root.formatPair("disk", "") },
        { label: I18n.t("sys.battery"), value: root.info.battery || "—" },
        { label: I18n.t("sys.uptime"), value: root.info.uptime || "—" },
        { label: I18n.t("sys.session"), value: root.info.session || "—" },
        { label: I18n.t("sys.load"), value: root.info.load || "—" }
    ]

    Text {
        text: I18n.t("sys.title")
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.t("sys.subtitle")
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("sys.identity")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            TextFieldRow {
                Layout.fillWidth: true
                label: I18n.t("sys.hostname")
                value: root.app.distroHostname
                onEdited: value => {
                    root.app.distroHostname = value.trim();
                    root.app.queueDistroSave();
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("sys.hostname_hint")
                font.family: Theme.mono
                font.pixelSize: 9
                color: Theme.dim
                wrapMode: Text.WordWrap
            }
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("sys.device")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7

            Repeater {
                model: root.systemRows

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10

                    SettingLabel {
                        Layout.preferredWidth: 132
                        text: modelData.label
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.value
                        font.family: Theme.mono
                        font.pixelSize: 11
                        color: Theme.text
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.t("sys.about")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                SettingLabel { Layout.preferredWidth: 132; text: I18n.t("sys.version") }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroVersion !== "" ? root.app.distroVersion : "development"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                SettingLabel { Layout.preferredWidth: 132; text: I18n.t("sys.commit") }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroConfigCommit !== "" ? root.app.distroConfigCommit : "unknown"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                SettingLabel { Layout.preferredWidth: 132; text: I18n.t("sys.build") }
                Text {
                    Layout.fillWidth: true
                    text: root.app.distroBuildDate !== "" ? root.app.distroBuildDate : "unknown"
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                SettingLabel { Layout.preferredWidth: 132; text: I18n.t("sys.bootloader") }
                Text {
                    Layout.fillWidth: true
                    text: I18n.t("boot.loader_value")
                    font.family: Theme.mono
                    font.pixelSize: 11
                    color: Theme.text
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("sys.installer_note")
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
        id: sysinfoProc
        command: ["/usr/local/lib/cyan1de/sysinfo.sh"]
        stdout: StdioCollector {
            onStreamFinished: root.applyInfo(text)
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            if (!sysinfoProc.running)
                sysinfoProc.running = true;
        }
    }

    Component.onCompleted: sysinfoProc.running = true
}
