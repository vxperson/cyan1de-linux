pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "settings"

// Cyan1de Linux installer. The backend does the destructive work; this UI
// selects a disk, confirms, and streams the backend's progress lines.
ShellRoot {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string distroPath: home + "/.config/cyan1de/distro.json"

    property var cfg: ({})
    property var disks: []
    property string liveDisk: ""
    property string selectedDisk: ""
    property string page: "disk"
    property bool uefi: true
    property string errorText: ""

    property string password: ""
    property string passwordConfirm: ""
    property string passwordHash: ""
    property bool hashPending: false
    property bool pendingInstall: false
    property string hashingError: ""

    property int progress: 0
    property string stepText: "Ready"
    property string logText: ""
    property bool installing: false
    property bool done: false

    property string accountName: "cyan"
    property string languageText: ""
    property string timezoneText: ""
    property string keyboardText: ""
    property string hostnameText: ""
    property string bootText: "systemd-boot"

    function loadConfig() {
        let d = null;
        try {
            const raw = distroFile.text();
            if (raw && raw.trim().length > 0)
                d = JSON.parse(raw);
        } catch (e) {
            d = null;
        }
        root.cfg = d || ({});
        const l = root.cfg.language || ({});
        const a = root.cfg.accounts && root.cfg.accounts.primary
            ? root.cfg.accounts.primary : ({});
        const b = root.cfg.bootloader || ({});
        const s = root.cfg.system || ({});
        root.accountName = a.username || "cyan";
        root.languageText = l.locale || "en_US.UTF-8";
        root.timezoneText = l.timezone || "Europe/Berlin";
        root.keyboardText = l.keyboard || "us";
        root.hostnameText = s.hostname || "cyan1de";
        root.passwordHash = a.passwordHash || "";
        root.bootText = "systemd-boot · " + (b.timeout || 3) + "s"
            + (b.quiet === true ? " · quiet" : " · verbose");
    }

    function formatSize(bytes) {
        const n = Number(bytes);
        if (!isFinite(n) || n <= 0)
            return "?";
        if (n >= 1024 * 1024 * 1024)
            return (n / (1024 * 1024 * 1024)).toFixed(1) + " GiB";
        return (n / (1024 * 1024)).toFixed(0) + " MiB";
    }

    function parseDisks(raw) {
        let items = [];
        try {
            const j = JSON.parse(raw);
            for (let i = 0; i < (j.blockdevices || []).length; i++) {
                const d = j.blockdevices[i];
                if (d.type !== "disk")
                    continue;
                items.push({
                    dev: "/dev/" + d.name,
                    name: d.name,
                    size: root.formatSize(d.size),
                    model: d.model || "Disk"
                });
            }
        } catch (e) {
            items = [];
        }
        root.disks = items;
        if (root.selectedDisk === "" && items.length > 0)
            root.selectedDisk = items[0].dev;
    }

    function appendLog(line) {
        root.logText = (root.logText + line + "\n").slice(-12000);
    }

    function handleLine(line) {
        if (line.indexOf("PROGRESS ") === 0) {
            const n = parseInt(line.slice(9));
            if (isFinite(n))
                root.progress = Math.max(0, Math.min(100, n));
        } else if (line.indexOf("STEP ") === 0) {
            root.stepText = line.slice(5);
        } else if (line.indexOf("LOG ") === 0) {
            root.appendLog(line.slice(4));
        } else if (line.indexOf("ERROR ") === 0) {
            root.errorText = line.slice(6);
            root.appendLog(line);
        } else if (line.trim() === "DONE") {
            root.done = true;
            root.progress = 100;
        } else if (line.trim().length > 0) {
            root.appendLog(line);
        }
    }

    function hashPassword() {
        if (root.password.length === 0) {
            root.hashingError = "Enter a password first.";
            return;
        }
        if (root.password !== root.passwordConfirm) {
            root.hashingError = "The passwords do not match.";
            return;
        }
        root.hashingError = "";
        root.hashPending = true;
        hashProc.running = false;
        hashProc.running = true;
    }

    function continueFromDisk() {
        if (!root.uefi) {
            root.errorText = "systemd-boot requires UEFI. Reboot the live ISO in UEFI mode.";
            return;
        }
        if (root.selectedDisk === "") {
            root.errorText = "Select a disk first.";
            return;
        }
        if (root.liveDisk !== "" && root.selectedDisk.endsWith("/" + root.liveDisk)) {
            root.errorText = "That disk is the live medium.";
            return;
        }
        if (root.passwordHash === "") {
            root.hashPassword();
            if (root.hashingError !== "")
                return;
            root.pendingInstall = true;
            return;
        }
        root.page = "confirm";
    }

    function beginInstall() {
        root.page = "progress";
        root.installing = true;
        root.progress = 0;
        root.done = false;
        root.errorText = "";
        root.logText = "";
        root.stepText = "Starting";
        installProc.environment = ({
            CYAN1DE_CONFIG: root.distroPath,
            CYAN1DE_PASSWORD_HASH: root.passwordHash
        });
        installProc.command = ["sudo", "-n", "/usr/local/lib/cyan1de/install.sh",
            "--disk", root.selectedDisk];
        installProc.running = true;
    }

    function closeInstaller() {
        if (root.installing)
            return;
        Qt.quit();
    }

    FileView {
        id: distroFile
        path: root.distroPath
        preload: true
        blockLoading: true
        printErrors: false
    }

    Process {
        id: lsblkProc
        command: ["lsblk", "-J", "-b", "-o", "NAME,SIZE,MODEL,TYPE,MOUNTPOINTS"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDisks(text)
        }
    }

    Process {
        id: liveDiskProc
        command: ["bash", "-c",
            "s=$(findmnt -n -o SOURCE /run/archiso/bootmnt 2>/dev/null || true); " +
            "[ -n \"$s\" ] && lsblk -no PKNAME \"$s\" | head -1 || true"]
        stdout: StdioCollector {
            onStreamFinished: root.liveDisk = text.trim()
        }
    }

    Process {
        id: uefiProc
        command: ["sh", "-c", "test -d /sys/firmware/efi"]
        onExited: function (code) { root.uefi = code === 0; }
    }

    Process {
        id: hashProc
        command: ["openssl", "passwd", "-6", "-stdin"]
        stdinEnabled: true
        onStarted: hashProc.write(root.password + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                const hash = String(text).trim();
                root.hashPending = false;
                if (hash.length === 0) {
                    root.hashingError = "Could not hash the password.";
                    root.pendingInstall = false;
                    return;
                }
                root.passwordHash = hash;
                root.password = "";
                root.passwordConfirm = "";
                if (root.pendingInstall) {
                    root.pendingInstall = false;
                    root.page = "confirm";
                }
            }
        }
        onExited: function (code) {
            if (code !== 0) {
                root.hashPending = false;
                root.pendingInstall = false;
                root.hashingError = "Could not hash the password.";
            }
        }
    }

    Process {
        id: installProc
        running: false
        stdout: SplitParser {
            onRead: data => root.handleLine(data)
        }
        stderr: SplitParser {
            onRead: data => {
                if (String(data).trim().length > 0)
                    root.appendLog(String(data));
            }
        }
        onExited: function (code) {
            root.installing = false;
            if (code === 0 && root.done) {
                root.page = "done";
            } else if (code !== 0) {
                if (root.errorText === "")
                    root.errorText = "The installer exited with code " + code + ".";
                root.page = "error";
            }
        }
    }

    Timer {
        interval: 400
        running: true
        repeat: false
        onTriggered: {
            root.loadConfig();
            lsblkProc.running = true;
            liveDiskProc.running = true;
            uefiProc.running = true;
        }
    }

    PanelWindow {
        id: window

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusiveZone: 0
        color: "transparent"
        visible: true
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-installer"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: "#72000000"
        }

        Rectangle {
            id: card

            width: 780
            height: 620
            anchors.centerIn: parent
            radius: Theme.panelRadius
            color: Theme.surface
            border.width: 1
            border.color: Theme.border

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Install Cyan1de Linux"
                            font.family: Theme.mono
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }

                        Text {
                            text: "UEFI · systemd-boot · " + root.hostnameText
                            font.family: Theme.mono
                            font.pixelSize: 10
                            color: Theme.dim
                        }
                    }

                    SettingsButton {
                        icon: "󰅙"
                        text: ""
                        visible: !root.installing
                        onClicked: root.closeInstaller()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.border
                }

                // ---------------- Disk selection ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.page === "disk"
                    spacing: 12

                    SectionCard {
                        Layout.fillWidth: true
                        title: "DESTINATION"

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: "Every partition on the selected disk will be erased. The live medium is excluded."
                                font.family: Theme.mono
                                font.pixelSize: 10
                                color: Theme.dim
                                wrapMode: Text.WordWrap
                            }

                            ListView {
                                id: diskList
                                Layout.fillWidth: true
                                Layout.preferredHeight: 150
                                clip: true
                                spacing: 4
                                model: root.disks

                                delegate: Rectangle {
                                    required property var modelData
                                    width: diskList.width
                                    height: 46
                                    radius: Theme.controlRadius
                                    color: root.selectedDisk === modelData.dev
                                        ? Theme.active : Theme.surfaceAlt
                                    border.width: 1
                                    border.color: root.selectedDisk === modelData.dev
                                        ? Theme.accent : Theme.border

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

                                        Text {
                                            text: "󰋊"
                                            font.family: Theme.font
                                            font.pixelSize: 16
                                            color: Theme.accent
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            Text {
                                                text: modelData.dev + "  ·  " + modelData.size
                                                font.family: Theme.mono
                                                font.pixelSize: 11
                                                color: Theme.text
                                            }

                                            Text {
                                                text: modelData.model
                                                font.family: Theme.mono
                                                font.pixelSize: 9
                                                color: Theme.dim
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Text {
                                            visible: root.liveDisk !== ""
                                                && modelData.dev.endsWith("/" + root.liveDisk)
                                            text: "live medium"
                                            font.family: Theme.mono
                                            font.pixelSize: 9
                                            color: Theme.yellow
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedDisk = modelData.dev
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                SettingsButton {
                                    icon: "󰑐"
                                    text: "Rescan"
                                    onClicked: lsblkProc.running = true
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: root.liveDisk !== ""
                                        ? "live disk: " + root.liveDisk
                                        : "live medium: not detected"
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                    color: Theme.dim
                                }
                            }
                        }
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        title: "PASSWORD"

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.passwordHash !== ""
                                    ? "A password is already set in Settings → Accounts."
                                    : "Set the password for " + root.accountName + ". It is stored as a hash and used by the account and lockscreen."
                                font.family: Theme.mono
                                font.pixelSize: 10
                                color: Theme.dim
                                wrapMode: Text.WordWrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                visible: root.passwordHash === ""

                                SettingLabel {
                                    Layout.preferredWidth: 132
                                    text: "Password"
                                }

                                TextField {
                                    id: passwordField
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    echoMode: TextInput.Password
                                    passwordCharacter: "•"
                                    placeholderText: "Password"
                                    placeholderTextColor: Theme.dim
                                    color: Theme.text
                                    font.family: Theme.mono
                                    onTextEdited: root.password = text
                                    background: Rectangle {
                                        color: Theme.bg
                                        radius: Theme.controlRadius
                                        border.width: 1
                                        border.color: passwordField.activeFocus
                                            ? Theme.accent : Theme.border
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                visible: root.passwordHash === ""

                                SettingLabel {
                                    Layout.preferredWidth: 132
                                    text: "Confirm"
                                }

                                TextField {
                                    id: confirmField
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    echoMode: TextInput.Password
                                    passwordCharacter: "•"
                                    placeholderText: "Repeat the password"
                                    placeholderTextColor: Theme.dim
                                    color: Theme.text
                                    font.family: Theme.mono
                                    onTextEdited: root.passwordConfirm = text
                                    background: Rectangle {
                                        color: Theme.bg
                                        radius: Theme.controlRadius
                                        border.width: 1
                                        border.color: confirmField.activeFocus
                                            ? Theme.accent : Theme.border
                                    }
                                }
                            }

                            SettingsButton {
                                visible: root.passwordHash === ""
                                icon: "󰌾"
                                text: root.hashPending ? "Hashing…" : "Set password"
                                onClicked: root.hashPassword()
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: root.hashingError !== ""
                                text: root.hashingError
                                font.family: Theme.mono
                                font.pixelSize: 10
                                color: Theme.red
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            text: "Account: " + root.accountName + "  ·  "
                                + root.languageText + "  ·  " + root.timezoneText
                                + "  ·  " + root.bootText
                            font.family: Theme.mono
                            font.pixelSize: 9
                            color: Theme.dim
                            elide: Text.ElideRight
                        }

                        SettingsButton {
                            icon: "󰁕"
                            text: "Continue"
                            primary: true
                            enabled: root.selectedDisk !== "" && root.passwordHash !== ""
                            onClicked: root.continueFromDisk()
                        }
                    }
                }

                // ---------------- Confirmation ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.page === "confirm"
                    spacing: 14

                    Text {
                        Layout.fillWidth: true
                        text: "Erase " + root.selectedDisk + "?"
                        font.family: Theme.mono
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        color: Theme.text
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "All data on the disk will be destroyed. Cyan1de Linux will be installed with systemd-boot."
                        font.family: Theme.mono
                        font.pixelSize: 11
                        color: Theme.subtext
                        wrapMode: Text.WordWrap
                    }

                    SectionCard {
                        Layout.fillWidth: true
                        title: "SUMMARY"

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout { Layout.fillWidth: true
                                SettingLabel { Layout.preferredWidth: 132; text: "Disk" }
                                Text { text: root.selectedDisk; font.family: Theme.mono; font.pixelSize: 11; color: Theme.text }
                            }
                            RowLayout { Layout.fillWidth: true
                                SettingLabel { Layout.preferredWidth: 132; text: "Account" }
                                Text { text: root.accountName; font.family: Theme.mono; font.pixelSize: 11; color: Theme.text }
                            }
                            RowLayout { Layout.fillWidth: true
                                SettingLabel { Layout.preferredWidth: 132; text: "Language" }
                                Text { text: root.languageText; font.family: Theme.mono; font.pixelSize: 11; color: Theme.text }
                            }
                            RowLayout { Layout.fillWidth: true
                                SettingLabel { Layout.preferredWidth: 132; text: "Timezone" }
                                Text { text: root.timezoneText; font.family: Theme.mono; font.pixelSize: 11; color: Theme.text }
                            }
                            RowLayout { Layout.fillWidth: true
                                SettingLabel { Layout.preferredWidth: 132; text: "Bootloader" }
                                Text { text: root.bootText; font.family: Theme.mono; font.pixelSize: 11; color: Theme.text }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        SettingsButton {
                            icon: "󰁍"
                            text: "Back"
                            onClicked: root.page = "disk"
                        }

                        Item { Layout.fillWidth: true }

                        SettingsButton {
                            icon: "󰆴"
                            text: "Erase disk and install"
                            danger: true
                            onClicked: root.beginInstall()
                        }
                    }
                }

                // ---------------- Progress ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.page === "progress"
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: root.stepText
                        font.family: Theme.mono
                        font.pixelSize: 15
                        color: Theme.text
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 10
                        radius: 5
                        color: Theme.bg

                        Rectangle {
                            width: parent.width * (root.progress / 100)
                            height: parent.height
                            radius: parent.radius
                            color: Theme.accent
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: root.progress + "%"
                            font.family: Theme.mono
                            font.pixelSize: 10
                            color: Theme.dim
                        }
                        Text {
                            text: root.installing ? "Installing…" : (root.done ? "Done" : "")
                            font.family: Theme.mono
                            font.pixelSize: 10
                            color: Theme.dim
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.controlRadius
                        color: Theme.bg
                        border.width: 1
                        border.color: Theme.border

                        TextArea {
                            anchors.fill: parent
                            anchors.margins: 10
                            readOnly: true
                            selectByMouse: true
                            text: root.logText
                            color: Theme.subtext
                            font.family: Theme.mono
                            font.pixelSize: 9
                            wrapMode: Text.WrapAnywhere
                            background: null
                        }
                    }
                }

                // ---------------- Done / error ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.page === "done" || root.page === "error"
                    spacing: 14

                    Text {
                        Layout.fillWidth: true
                        text: root.page === "done"
                            ? "Installation complete"
                            : "Installation failed"
                        font.family: Theme.mono
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        color: root.page === "done" ? Theme.green : Theme.red
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.page === "error"
                        text: root.errorText
                        font.family: Theme.mono
                        font.pixelSize: 11
                        color: Theme.text
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.page === "done"
                        text: "You can reboot into the installed system now. The live medium can be removed."
                        font.family: Theme.mono
                        font.pixelSize: 11
                        color: Theme.subtext
                        wrapMode: Text.WordWrap
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        SettingsButton {
                            icon: "󰅙"
                            text: "Close"
                            onClicked: root.closeInstaller()
                        }

                        Item { Layout.fillWidth: true }

                        SettingsButton {
                            visible: root.page === "done"
                            icon: "󰒓"
                            text: "Reboot"
                            primary: true
                            onClicked: Quickshell.execDetached(["sudo", "-n", "systemctl", "reboot"])
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        loadConfig();
        lsblkProc.running = true;
        liveDiskProc.running = true;
        uefiProc.running = true;
    }
}
