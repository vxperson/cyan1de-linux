import QtQuick
import QtQuick.Layouts

// Default applications exported by programs.lua to the other modules.
ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: I18n.tr("Default Programs")
        font.family: Theme.mono
        font.pixelSize: 18
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.tr("Applications used by the bar, launcher and keybindings.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("APPLICATIONS")
        subtitle: I18n.tr("Use a command name, or a ~/ path for scripts in your home directory.")

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Terminal")
            value: root.app.displayProgram(root.app.progTerminal)
            placeholder: I18n.tr("alacritty")
            onEdited: value => root.app.setProgram("progTerminal", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("File manager")
            value: root.app.displayProgram(root.app.progFileManager)
            placeholder: I18n.tr("nautilus --no-default-window")
            onEdited: value => root.app.setProgram("progFileManager", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Launcher")
            value: root.app.displayProgram(root.app.progMenu)
            placeholder: I18n.tr("~/.config/quickshell/launcher/toggle.sh")
            onEdited: value => root.app.setProgram("progMenu", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Browser")
            value: root.app.displayProgram(root.app.progBrowser)
            placeholder: I18n.tr("firefox")
            onEdited: value => root.app.setProgram("progBrowser", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Text editor")
            value: root.app.displayProgram(root.app.progTextEditor)
            placeholder: I18n.tr("gnome-text-editor")
            onEdited: value => root.app.setProgram("progTextEditor", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Image viewer")
            value: root.app.displayProgram(root.app.progImageViewer)
            placeholder: I18n.tr("loupe")
            onEdited: value => root.app.setProgram("progImageViewer", value)
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("PDF viewer")
            value: root.app.displayProgram(root.app.progPdfViewer)
            placeholder: I18n.tr("papers")
            onEdited: value => root.app.setProgram("progPdfViewer", value)
        }

    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        SettingsButton {
            icon: "󰉋"
            text: I18n.tr("Open config folder")
            onClicked: root.app.openHyprFolder()
        }

        Item { Layout.fillWidth: true }

        Text {
            text: I18n.tr("hyprland/programs.lua")
            font.family: Theme.mono
            font.pixelSize: 10
            color: Theme.dim
        }
    }
}
