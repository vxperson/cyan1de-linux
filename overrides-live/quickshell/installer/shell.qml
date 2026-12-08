pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "shared"

// Cyan1de Linux installer. The shell is the full installer UI; the backend
// in /usr/local/lib/cyan1de/install.sh does the destructive work and streams
// line-oriented progress events.
ShellRoot {
    id: root

    property real reveal: 0
    property int step: 0
    property bool uefi: true

    property var disks: []
    property string liveDisk: ""
    property string selectedDisk: ""

    property string locale: "en_US.UTF-8"
    property string timezone: "Europe/Berlin"
    property string keyboard: "us"

    property string fullName: ""
    property string username: "cyan"
    property string hostname: "cyan1de"
    property string password: ""
    property string passwordConfirm: ""
    property string passwordHash: ""
    property bool autologin: true

    property bool hashing: false
    property bool installing: false
    property bool done: false
    property bool installFailed: false
    property int progress: 0
    property string stepText: "Ready"
    property string logText: ""
    property string errorText: ""

    readonly property var stepTitles: [
        "Welcome", "Language", "Disk", "Account", "Summary", "Install", "Finish"
    ]

    readonly property var localeModel: [
        { value: "en_US.UTF-8", label: "English (United States)" },
        { value: "en_GB.UTF-8", label: "English (United Kingdom)" },
        { value: "de_DE.UTF-8", label: "Deutsch (Deutschland)" },
        { value: "fr_FR.UTF-8", label: "Français (France)" },
        { value: "es_ES.UTF-8", label: "Español (España)" },
        { value: "it_IT.UTF-8", label: "Italiano (Italia)" },
        { value: "nl_NL.UTF-8", label: "Nederlands (Nederland)" },
        { value: "pl_PL.UTF-8", label: "Polski (Polska)" },
        { value: "pt_BR.UTF-8", label: "Português (Brasil)" },
        { value: "ru_RU.UTF-8", label: "Русский (Россия)" },
        { value: "ja_JP.UTF-8", label: "日本語 (日本)" },
        { value: "zh_CN.UTF-8", label: "中文 (中国)" },
        { value: "tr_TR.UTF-8", label: "Türkçe (Türkiye)" }
    ]

    readonly property var keyboardModel: [
        { value: "us", label: "English (US)" },
        { value: "gb", label: "English (UK)" },
        { value: "de", label: "German" },
        { value: "fr", label: "French" },
        { value: "es", label: "Spanish" },
        { value: "it", label: "Italian" },
        { value: "nl", label: "Dutch" },
        { value: "pl", label: "Polish" },
        { value: "pt", label: "Portuguese" },
        { value: "br", label: "Portuguese (Brazil)" },
        { value: "ru", label: "Russian" },
        { value: "jp", label: "Japanese" },
        { value: "cn", label: "Chinese" },
        { value: "tr", label: "Turkish" }
    ]

    readonly property string logTail: logText.length > 0
        ? logText.split("\n").filter(line => line.length > 0).slice(-10).join("\n")
        : ""

    readonly property var summaryRows: [
        { label: "Language", value: root.locale },
        { label: "Timezone", value: root.timezone },
        { label: "Keyboard", value: root.keyboard },
        { label: "Disk", value: root.selectedDisk || "Not selected" },
        { label: "User", value: root.username },
        { label: "Full name", value: root.fullName || "—" },
        { label: "Hostname", value: root.hostname },
        { label: "Automatic login", value: root.autologin ? "On" : "Off" }
    ]

    function indexOfValue(model, value) {
        for (let i = 0; i < model.length; i++) {
            if (model[i].value === value)
                return i;
        }
        return 0;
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
            const data = JSON.parse(raw);
            for (let i = 0; i < (data.blockdevices || []).length; i++) {
                const disk = data.blockdevices[i];
                if (disk.type !== "disk")
                    continue;
                if (String(disk.name).startsWith("loop"))
                    continue;
                items.push({
                    dev: "/dev/" + disk.name,
                    name: disk.name,
                    size: root.formatSize(disk.size),
                    model: disk.model || "Disk"
                });
            }
        } catch (e) {
            items = [];
        }
        root.disks = items;
        root.selectFirstDisk();
    }

    function selectFirstDisk() {
        if (root.liveDisk !== ""
            && root.selectedDisk === "/dev/" + root.liveDisk)
            root.selectedDisk = "";
        if (root.selectedDisk !== "")
            return;
        for (let i = 0; i < root.disks.length; i++) {
            if (root.disks[i].name !== root.liveDisk) {
                root.selectedDisk = root.disks[i].dev;
                return;
            }
        }
    }

    function isLiveDisk(disk) {
        return root.liveDisk !== "" && disk.name === root.liveDisk;
    }

    function usernameValid() {
        return /^[a-z_][a-z0-9_-]*$/.test(root.username);
    }

    function hostnameValid() {
        return /^[A-Za-z0-9][A-Za-z0-9.-]*$/.test(root.hostname);
    }

    function passwordValid() {
        return root.password.length >= 6 && root.password === root.passwordConfirm;
    }

    function canContinue() {
        if (root.step === 0)
            return root.uefi;
        if (root.step === 1)
            return root.locale.length > 0 && root.timezone.indexOf("/") > 0
                && root.keyboard.length > 0;
        if (root.step === 2)
            return root.selectedDisk !== ""
                && (root.liveDisk === ""
                    || root.selectedDisk !== "/dev/" + root.liveDisk);
        if (root.step === 3)
            return root.usernameValid() && root.hostnameValid() && root.passwordValid();
        if (root.step === 4)
            return root.selectedDisk !== "" && root.passwordValid();
        return false;
    }

    function nextStep() {
        if (root.step < 4) {
            root.step++;
            return;
        }
        if (root.step === 4)
            root.beginInstall();
    }

    function backStep() {
        if (root.step > 0 && root.step <= 4)
            root.step--;
    }

    function appendLog(line) {
        root.logText = (root.logText + line + "\n").slice(-16000);
    }

    function handleLine(line) {
        if (line.indexOf("PROGRESS ") === 0) {
            const value = parseInt(line.slice(9), 10);
            if (isFinite(value))
                root.progress = Math.max(0, Math.min(100, value));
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

    function beginInstall() {
        if (!root.canContinue())
            return;
        root.errorText = "";
        root.installFailed = false;
        root.done = false;
        root.hashing = true;
        root.step = 5;
        root.stepText = "Preparing the installer";
        root.progress = 0;
        root.logText = "";
        hashProc.command = ["openssl", "passwd", "-6", "--", root.password];
        hashProc.running = false;
        hashProc.running = true;
    }

    function writeConfig() {
        const data = {
            language: {
                locale: root.locale,
                timezone: root.timezone,
                keyboard: root.keyboard
            },
            accounts: {
                primary: {
                    username: root.username,
                    fullName: root.fullName,
                    admin: true,
                    autologin: root.autologin,
                    passwordHash: root.passwordHash
                }
            },
            bootloader: {
                timeout: 3,
                defaultEntry: "cyan1de-linux.conf",
                editor: false,
                consoleMode: "auto",
                autoEntries: true,
                autoFirmware: true,
                quiet: false
            },
            system: {
                hostname: root.hostname
            }
        };
        configWriter.setText(JSON.stringify(data, null, 2) + "\n");
        writeTimer.restart();
    }

    function startBackend() {
        if (root.installing)
            return;
        root.installing = true;
        root.stepText = "Starting the installer";
        installProc.running = false;
        installProc.command = [
            "sudo", "-n", "/usr/local/lib/cyan1de/install.sh",
            "--disk", root.selectedDisk,
            "--config", "/tmp/cyan1de-install.json"
        ];
        installProc.running = true;
    }

    function closeInstaller() {
        Qt.quit();
    }

    function rebootNow() {
        Quickshell.execDetached(["sudo", "-n", "systemctl", "reboot"]);
    }

    IpcHandler {
        target: "installer"

        function next(): void { root.nextStep() }
        function back(): void { root.backStep() }
        function go(index: int): void {
            if (index >= 0 && index <= 6)
                root.step = index;
        }
        function begin(): void { root.beginInstall() }
        function close(): void { root.closeInstaller() }
    }

    Component.onCompleted: {
        root.reveal = 1;
        lsblkProc.running = true;
        liveDiskProc.running = true;
        uefiProc.running = true;
    }

    Behavior on reveal {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }

    Process {
        id: lsblkProc
        command: ["lsblk", "-J", "-b", "-o", "NAME,SIZE,MODEL,TYPE"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDisks(text)
        }
    }

    Process {
        id: liveDiskProc
        command: ["bash", "-c",
            "source=$(findmnt -n -o SOURCE /run/archiso/bootmnt 2>/dev/null || true); " +
            "[ -n \"$source\" ] && lsblk -no PKNAME \"$source\" | head -1 || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.liveDisk = String(text).trim();
                root.selectFirstDisk();
            }
        }
    }

    Process {
        id: uefiProc
        command: ["sh", "-c", "test -d /sys/firmware/efi"]
        onExited: function (code) { root.uefi = (code === 0) }
    }

    Process {
        id: hashProc
        stdout: StdioCollector {
            onStreamFinished: {
                const hash = String(text).trim();
                root.hashing = false;
                if (hash.length === 0) {
                    root.errorText = "Could not hash the password.";
                    root.installFailed = true;
                    root.step = 6;
                    return;
                }
                root.passwordHash = hash;
                root.password = "";
                root.passwordConfirm = "";
                root.writeConfig();
            }
        }
        onExited: function (code) {
            if (code !== 0 && root.passwordHash === "") {
                root.hashing = false;
                root.errorText = "Could not hash the password.";
                root.installFailed = true;
                root.step = 6;
            }
        }
    }

    FileView {
        id: configWriter
        path: "/tmp/cyan1de-install.json"
        blockWrites: false
        atomicWrites: false
        printErrors: false
        onSaved: if (root.hashing === false && !root.installing && root.passwordHash !== "")
            root.startBackend()
    }

    Timer {
        id: writeTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (!root.installing && root.passwordHash !== "")
                root.startBackend();
        }
    }

    Process {
        id: installProc
        running: false
        stdout: SplitParser {
            onRead: line => root.handleLine(line)
        }
        stderr: SplitParser {
            onRead: line => {
                if (String(line).trim().length > 0)
                    root.appendLog(String(line));
            }
        }
        onExited: function (code) {
            root.installing = false;
            root.step = 6;
            if (code === 0 && root.done) {
                root.progress = 100;
            } else {
                root.installFailed = true;
                if (root.errorText === "")
                    root.errorText = "The installer exited with code " + code + ".";
            }
        }
    }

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
        WlrLayershell.namespace: "quickshell-installer"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            id: backdrop
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#22354f" }
                GradientStop { position: 0.5; color: "#1e2c43" }
                GradientStop { position: 1.0; color: "#152238" }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 960
            height: 520
            radius: 260
            color: "#7cc7f5"
            opacity: 0.05

            SequentialAnimation on scale {
                loops: Animation.Infinite
                NumberAnimation { from: 1.05; to: 1.16; duration: 4200; easing.type: Easing.InOutQuad }
                NumberAnimation { from: 1.16; to: 1.05; duration: 4200; easing.type: Easing.InOutQuad }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        Rectangle {
            id: card

            readonly property real fitScale: Math.max(0.7, Math.min(1,
                (parent.width - 70) / 1040, (parent.height - 70) / 700))

            width: 1040
            height: 700
            anchors.centerIn: parent
            radius: 26
            color: Theme.glassEnabled ? "transparent" : Qt.rgba(0.08, 0.13, 0.21, 0.96)
            border.width: Theme.glassEnabled ? 0 : 1
            border.color: "#3a5a7d"
            opacity: root.reveal
            scale: (Theme.motionEnterScale + (1 - Theme.motionEnterScale) * root.reveal)
                * fitScale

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
                            return Qt.rect(p.x, p.y, card.width * s, card.height * s);
                        }
                        margin: 48
                        pad: 10
                        blur: Theme.glassBlur * 1.5
                        tint: Theme.glassTint * 0.5
                        tintColor: "#1b2b43"
                        lighten: 0
                        grain: 0
                        lift: Theme.glassLift * 0.7
                        strength: Theme.glassStrength
                        dark: true
                        fallbackColor: Qt.rgba(0.08, 0.13, 0.21, 0.94)
                        z: -1
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: card.radius
                color: "transparent"
                border.width: 1
                border.color: "#4a5f7e"
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                Item {
                    id: rail
                    Layout.preferredWidth: 238
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: card.radius
                        color: Qt.rgba(0.05, 0.09, 0.15, 0.55)
                    }

                    Rectangle {
                        width: 1
                        height: parent.height
                        anchors.right: parent.right
                        color: "#2b405d"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 22
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 11

                            Image {
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 46
                                source: "file:///usr/share/cyan1de/logo.png"
                                sourceSize.width: 92
                                sourceSize.height: 92
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    text: "Cyan1de"
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: 17
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    text: "Linux installer"
                                    color: Theme.dim
                                    font.family: Theme.mono
                                    font.pixelSize: 9
                                }
                            }
                        }

                        Item { Layout.preferredHeight: 20 }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#2b405d"
                        }

                        Item { Layout.preferredHeight: 14 }

                        Text {
                            text: "INSTALLATION"
                            color: Theme.dim
                            font.family: Theme.mono
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.4
                        }

                        Item { Layout.preferredHeight: 8 }

                        Repeater {
                            model: root.stepTitles

                            delegate: Item {
                                id: stepRow
                                required property int index
                                required property string modelData

                                readonly property bool current: index === root.step
                                readonly property bool done: index < root.step

                                Layout.fillWidth: true
                                Layout.preferredHeight: 40

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: stepRow.current
                                        ? "#243a58" : "transparent"
                                    border.width: stepRow.current ? 1 : 0
                                    border.color: "#35506f"

                                    Behavior on color {
                                        ColorAnimation { duration: 160 }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: stepRow.current
                                        ? "#7cc7f5"
                                        : (stepRow.done ? "#2b6d8f" : "#20344f")
                                    border.width: 1
                                    border.color: stepRow.current ? "#7cc7f5" : "#35506f"

                                    Behavior on color { ColorAnimation { duration: 160 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: stepRow.done ? "✓" : String(stepRow.index + 1)
                                        color: stepRow.current
                                            ? "#071018"
                                            : (stepRow.done ? "#d8f2ff" : Theme.subtext)
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 40
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: stepRow.modelData
                                    color: stepRow.current ? Theme.text
                                        : (stepRow.done ? Theme.subtext : "#7f92a8")
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: stepRow.index < root.step
                                        && root.step <= 4 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (stepRow.index < root.step && root.step <= 4)
                                            root.step = stepRow.index;
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: "#2b405d"
                        }

                        Item { Layout.preferredHeight: 10 }

                        Text {
                            Layout.fillWidth: true
                            text: "Cyan1de Linux · installer"
                            color: Theme.dim
                            font.family: Theme.mono
                            font.pixelSize: 9
                            elide: Text.ElideRight
                        }
                    }
                }

                Item {
                    id: contentArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        id: pageFlick
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: navBar.top
                        clip: true
                        interactive: false
                        contentWidth: root.stepTitles.length * width
                        contentHeight: height
                        contentX: root.step * width

                        Behavior on contentX {
                            NumberAnimation {
                                duration: 280
                                easing.type: Easing.OutCubic
                            }
                        }

                        Row {
                            id: pageRow
                            height: pageFlick.height

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 14

                                    Text {
                                        text: "Install Cyan1de"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 30
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        text: "A guided installation with the latest Cyan1de desktop configuration."
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                    }

                                    Item { Layout.preferredHeight: 6 }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 26

                                        Item {
                                            Layout.preferredWidth: 156
                                            Layout.preferredHeight: 156

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 142
                                                height: 142
                                                radius: 71
                                                color: "#7cc7f5"
                                                opacity: 0.13

                                                SequentialAnimation on scale {
                                                    loops: Animation.Infinite
                                                    NumberAnimation { from: 0.9; to: 1.12; duration: 2600; easing.type: Easing.InOutQuad }
                                                    NumberAnimation { from: 1.12; to: 0.9; duration: 2600; easing.type: Easing.InOutQuad }
                                                }
                                            }

                                            Image {
                                                anchors.centerIn: parent
                                                width: 132
                                                height: 132
                                                source: "file:///usr/share/cyan1de/logo.png"
                                                sourceSize.width: 264
                                                sourceSize.height: 264
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 12

                                            Repeater {
                                                model: [
                                                    { icon: "󰗊", title: "Language & region", text: "Locale, timezone and keyboard" },
                                                    { icon: "󰋊", title: "Disk & bootloader", text: "Erase a disk and install systemd-boot" },
                                                    { icon: "󰀄", title: "User account", text: "Name, password and hostname" },
                                                    { icon: "󰒓", title: "Cyan1de desktop", text: "Pulled from the main repository at install time" }
                                                ]

                                                delegate: RowLayout {
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    spacing: 12

                                                    Text {
                                                        text: modelData.icon
                                                        color: "#7cc7f5"
                                                        font.family: Theme.font
                                                        font.pixelSize: 18
                                                    }

                                                    ColumnLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 1

                                                        Text {
                                                            text: modelData.title
                                                            color: Theme.text
                                                            font.family: Theme.mono
                                                            font.pixelSize: 11
                                                            font.weight: Font.DemiBold
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: modelData.text
                                                            color: Theme.subtext
                                                            font.family: Theme.mono
                                                            font.pixelSize: 9
                                                            elide: Text.ElideRight
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: !root.uefi
                                        text: "Cyan1de Linux needs UEFI. Reboot the live ISO in UEFI mode."
                                        color: Theme.red
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 14

                                    Text {
                                        text: "Language & region"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        text: "Choose how the installed system should speak."
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                    }

                                    Item { Layout.preferredHeight: 8 }

                                    Text {
                                        text: "LANGUAGE"
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }

                                    GlassCombo {
                                        id: localeCombo
                                        Layout.fillWidth: true
                                        model: root.localeModel
                                        textRole: "label"
                                        valueField: "value"
                                        currentIndex: root.indexOfValue(root.localeModel, root.locale)
                                        onActivated: root.locale = localeCombo.pickedValue
                                    }

                                    Text {
                                        text: "TIMEZONE"
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }

                                    GlassField {
                                        Layout.fillWidth: true
                                        text: root.timezone
                                        placeholderText: "Europe/Berlin"
                                        onTextEdited: root.timezone = text.trim()
                                    }

                                    Text {
                                        text: "KEYBOARD"
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        font.weight: Font.DemiBold
                                    }

                                    GlassCombo {
                                        id: keyboardCombo
                                        Layout.fillWidth: true
                                        model: root.keyboardModel
                                        textRole: "label"
                                        valueField: "value"
                                        currentIndex: root.indexOfValue(root.keyboardModel, root.keyboard)
                                        onActivated: root.keyboard = keyboardCombo.pickedValue
                                    }

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "The keyboard layout can also be changed later in Settings."
                                        color: Theme.dim
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                    }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 10

                                    Text {
                                        text: "Where should Cyan1de go?"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "The selected disk will be erased and replaced with Cyan1de Linux."
                                        color: Theme.red
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        wrapMode: Text.WordWrap
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: "#2b405d"
                                    }

                                    ListView {
                                        id: diskList
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 300
                                        clip: true
                                        spacing: 6
                                        model: root.disks
                                        boundsBehavior: Flickable.StopAtBounds

                                        delegate: Rectangle {
                                            id: diskRow
                                            required property var modelData

                                            readonly property bool live: root.isLiveDisk(modelData)
                                            readonly property bool selected: root.selectedDisk === modelData.dev

                                            width: diskList.width
                                            height: 64
                                            radius: 11
                                            color: selected ? "#2a4261"
                                                : (diskMouse.containsMouse && !live ? "#20344f" : "transparent")
                                            border.width: selected ? 1 : 1
                                            border.color: selected ? "#7cc7f5"
                                                : (live ? "#4a2b31" : "#2b405d")
                                            opacity: live ? 0.55 : 1.0

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 14
                                                anchors.rightMargin: 14
                                                spacing: 12

                                                Text {
                                                    text: "󰋊"
                                                    color: selected ? "#7cc7f5" : Theme.subtext
                                                    font.family: Theme.font
                                                    font.pixelSize: 18
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1

                                                    Text {
                                                        text: modelData.dev + (diskRow.live ? "  ·  live medium" : "")
                                                        color: Theme.text
                                                        font.family: Theme.mono
                                                        font.pixelSize: 11
                                                        font.weight: Font.DemiBold
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.model + "  ·  " + modelData.size
                                                        color: Theme.dim
                                                        font.family: Theme.mono
                                                        font.pixelSize: 9
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Text {
                                                    visible: selected
                                                    text: "✓"
                                                    color: "#7cc7f5"
                                                    font.family: Theme.mono
                                                    font.pixelSize: 14
                                                }
                                            }

                                            MouseArea {
                                                id: diskMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: diskRow.live ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                onClicked: if (!diskRow.live) root.selectedDisk = diskRow.modelData.dev
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: root.disks.length === 0
                                        text: "No disks found. Connect a target disk and refresh."
                                        color: Theme.dim
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true

                                        GlassButton {
                                            text: "Refresh disks"
                                            onClicked: lsblkProc.running = true
                                        }

                                        Item { Layout.fillWidth: true }
                                    }

                                    Item { Layout.fillHeight: true }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 8

                                    Text {
                                        text: "Create your account"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        text: "This is the user that will own the installed desktop."
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                    }

                                    Item { Layout.preferredHeight: 4 }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "FULL NAME"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 8; font.weight: Font.DemiBold }
                                            GlassField {
                                                Layout.fillWidth: true
                                                text: root.fullName
                                                placeholderText: "Optional"
                                                onTextEdited: root.fullName = text
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "USERNAME"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 8; font.weight: Font.DemiBold }
                                            GlassField {
                                                Layout.fillWidth: true
                                                text: root.username
                                                placeholderText: "cyan"
                                                onTextEdited: root.username = text.trim().toLowerCase()
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Text { text: "HOSTNAME"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 8; font.weight: Font.DemiBold }
                                        GlassField {
                                            Layout.fillWidth: true
                                            text: root.hostname
                                            placeholderText: "cyan1de"
                                            onTextEdited: root.hostname = text.trim()
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "PASSWORD"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 8; font.weight: Font.DemiBold }
                                            GlassField {
                                                Layout.fillWidth: true
                                                echoMode: TextInput.Password
                                                passwordCharacter: "•"
                                                text: root.password
                                                placeholderText: "At least 6 characters"
                                                onTextEdited: root.password = text
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "CONFIRM PASSWORD"; color: Theme.dim; font.family: Theme.mono; font.pixelSize: 8; font.weight: Font.DemiBold }
                                            GlassField {
                                                Layout.fillWidth: true
                                                echoMode: TextInput.Password
                                                passwordCharacter: "•"
                                                text: root.passwordConfirm
                                                placeholderText: "Repeat password"
                                                onTextEdited: root.passwordConfirm = text
                                            }
                                        }
                                    }

                                    GlassToggle {
                                        Layout.fillWidth: true
                                        label: "Automatic login"
                                        hint: "Start the Cyan1de desktop at boot"
                                        checked: root.autologin
                                        onToggled: value => root.autologin = value
                                    }

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: root.username.length > 0 && !root.usernameValid()
                                        text: "Use lowercase letters, numbers, underscores or dashes for the username."
                                        color: Theme.red
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        visible: root.password.length > 0 && !root.passwordValid()
                                        text: root.password.length < 6
                                            ? "The password must have at least 6 characters."
                                            : "The passwords do not match."
                                        color: Theme.red
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 8

                                    Text {
                                        text: "Ready to install"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 25
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Review the choices before writing anything to disk."
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 11
                                    }

                                    Item { Layout.preferredHeight: 6 }

                                    Repeater {
                                        model: root.summaryRows

                                        delegate: RowLayout {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            spacing: 12

                                            Text {
                                                Layout.preferredWidth: 132
                                                text: modelData.label
                                                color: Theme.dim
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.value
                                                color: Theme.text
                                                font.family: Theme.mono
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    Item { Layout.fillHeight: true }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 1
                                        color: "#2b405d"
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Every partition on " + root.selectedDisk + " will be erased. Cyan1de Linux and systemd-boot will be installed."
                                        color: Theme.red
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        wrapMode: Text.WordWrap
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "The desktop configuration is fetched from github.com/lnxperson/cyan1de during installation. If the network is unavailable, the copy on this ISO is used."
                                        color: Theme.dim
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 10

                                    Item {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.preferredWidth: 170
                                        Layout.preferredHeight: 170

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 148
                                            height: 148
                                            radius: 74
                                            color: "#7cc7f5"
                                            opacity: 0.13

                                            SequentialAnimation on scale {
                                                loops: Animation.Infinite
                                                NumberAnimation { from: 0.86; to: 1.16; duration: 2100; easing.type: Easing.InOutQuad }
                                                NumberAnimation { from: 1.16; to: 0.86; duration: 2100; easing.type: Easing.InOutQuad }
                                            }
                                        }

                                        Image {
                                            anchors.centerIn: parent
                                            width: 126
                                            height: 126
                                            source: "file:///usr/share/cyan1de/logo.png"
                                            sourceSize.width: 252
                                            sourceSize.height: 252
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.hashing ? "Preparing the installer" : "Installing Cyan1de"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 24
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.fillWidth: true
                                        text: root.stepText
                                        color: Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                    }

                                    Item { Layout.preferredHeight: 6 }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 8
                                        radius: 4
                                        color: "#20344f"

                                        Rectangle {
                                            width: parent.width * Math.max(0, Math.min(1, root.progress / 100))
                                            height: parent.height
                                            radius: 4
                                            color: "#7cc7f5"

                                            Behavior on width {
                                                NumberAnimation {
                                                    duration: 240
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignRight
                                        text: root.progress + "%"
                                        color: Theme.dim
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                    }

                                    Flickable {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 160
                                        clip: true
                                        contentHeight: logLabel.height
                                        boundsBehavior: Flickable.StopAtBounds

                                        Text {
                                            id: logLabel
                                            width: parent.width
                                            text: root.logTail.length > 0
                                                ? root.logTail : "Waiting for the installer…"
                                            color: Theme.dim
                                            font.family: Theme.mono
                                            font.pixelSize: 9
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }
                            }

                            Item {
                                width: pageFlick.width
                                height: pageFlick.height

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 30
                                    spacing: 12

                                    Item { Layout.fillHeight: true }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.installFailed ? "󰅖" : "󰄬"
                                        color: root.installFailed ? Theme.red : Theme.green
                                        font.family: Theme.font
                                        font.pixelSize: 58
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.installFailed
                                            ? "Installation failed" : "Installation complete"
                                        color: Theme.text
                                        font.family: Theme.font
                                        font.pixelSize: 27
                                        font.weight: Font.DemiBold
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.maximumWidth: 560
                                        Layout.alignment: Qt.AlignHCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.installFailed
                                            ? root.errorText
                                            : "Cyan1de Linux is installed. Reboot to start the new system, or close this window and keep using the live session."
                                        color: root.installFailed ? Theme.red : Theme.subtext
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        wrapMode: Text.WordWrap
                                    }

                                    Item { Layout.preferredHeight: 8 }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 10

                                        GlassButton {
                                            visible: !root.installFailed
                                            text: "Reboot now"
                                            primary: true
                                            onClicked: root.rebootNow()
                                        }

                                        GlassButton {
                                            text: "Close"
                                            onClicked: root.closeInstaller()
                                        }
                                    }

                                    Item { Layout.fillHeight: true }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: navBar
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: root.step <= 4 ? 70 : 0
                        visible: root.step <= 4
                        color: Qt.rgba(0.05, 0.09, 0.15, 0.35)

                        Rectangle {
                            width: parent.width
                            height: 1
                            anchors.top: parent.top
                            color: "#2b405d"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 22
                            anchors.rightMargin: 22
                            spacing: 10

                            GlassButton {
                                text: "Back"
                                enabled: root.step > 0
                                onClicked: root.backStep()
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: "Step " + (root.step + 1) + " of 5"
                                color: Theme.dim
                                font.family: Theme.mono
                                font.pixelSize: 9
                            }

                            Item { Layout.fillWidth: true }

                            GlassButton {
                                text: "Cancel"
                                onClicked: root.closeInstaller()
                            }

                            GlassButton {
                                text: root.step === 4 ? "Install" : "Next"
                                primary: true
                                enabled: root.canContinue()
                                onClicked: root.nextStep()
                            }
                        }
                    }
                }
            }
        }
    }
}
