import QtQuick
import QtQuick.Layouts

// Animation and blur settings. These affect Hyprland and Alacritty rather than
// the shell itself, so they get their own page instead of a hidden tab.
ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: I18n.tr("Effects")
        font.family: Theme.mono
        font.pixelSize: 20
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.tr("Animations and blur. Press Apply to write hyprland/animations.lua and the blur configs.")
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("ANIMATIONS")
        subtitle: I18n.tr("Built-in Hyprland styles and curves only. Speed scales every animation. Press Apply to write hyprland/animations.lua.")

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Window open")
            }

            OptionCombo {
                options: root.app.windowAnimStyles
                labels: root.app.animStyleLabels
                selected: root.app.animWindowOpen
                onPicked: value => root.app.animWindowOpen = value
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Window close")
            }

            OptionCombo {
                options: root.app.windowAnimStyles
                labels: root.app.animStyleLabels
                selected: root.app.animWindowClose
                onPicked: value => root.app.animWindowClose = value
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Workspace switch")
            }

            OptionCombo {
                options: root.app.workspaceAnimStyles
                labels: root.app.animStyleLabels
                selected: root.app.animWorkspace
                onPicked: value => root.app.animWorkspace = value
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Layer / popup")
            }

            OptionCombo {
                options: root.app.layerAnimStyles
                labels: root.app.animStyleLabels
                selected: root.app.animLayer
                onPicked: value => root.app.animLayer = value
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Open easing")
            }

            OptionCombo {
                options: root.app.animCurves
                labels: root.app.animCurveLabels
                selected: root.app.animOpenCurve
                onPicked: value => root.app.animOpenCurve = value
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            SettingLabel {
                Layout.preferredWidth: 150
                text: I18n.tr("Close easing")
            }

            OptionCombo {
                options: root.app.animCurves
                labels: root.app.animCurveLabels
                selected: root.app.animCloseCurve
                onPicked: value => root.app.animCloseCurve = value
            }

            Item { Layout.fillWidth: true }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Animation speed")
            from: 1
            to: 20
            value: root.app.animSpeed
            suffix: ""
            onMoved: value => root.app.animSpeed = Math.round(value)
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("QUICKSHELL GLASS")
        subtitle: I18n.tr("Liquid glass is drawn by Quickshell itself behind the bar and its popups, with real backdrop blur and edge refraction. It does not use Hyprland's window blur.")

        ToggleRow {
            Layout.fillWidth: true
            label: I18n.tr("Liquid glass")
            hint: I18n.tr("Frosted translucent panels with refracted edges")
            checked: root.app.glassEnabled
            onToggled: value => {
                root.app.glassEnabled = value
                root.app.queueSave()
                root.app.refreshGlassSurface()
            }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Glass strength")
            from: 25
            to: 200
            value: root.app.glassStrength
            suffix: "%"
            enabled: root.app.glassEnabled
            opacity: enabled ? 1 : 0.45
            onMoved: value => {
                root.app.glassStrength = Math.round(value)
                root.app.queueSave()
            }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Glass blur")
            from: 2
            to: 48
            value: root.app.glassBlur
            suffix: "px"
            enabled: root.app.glassEnabled
            opacity: enabled ? 1 : 0.45
            onMoved: value => {
                root.app.glassBlur = Math.round(value)
                root.app.queueSave()
            }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Glass tint")
            from: 0
            to: 80
            value: root.app.glassTint
            suffix: "%"
            enabled: root.app.glassEnabled
            opacity: enabled ? 1 : 0.45
            onMoved: value => {
                root.app.glassTint = Math.round(value)
                root.app.queueSave()
            }
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("BLUR")

        ToggleRow {
            Layout.fillWidth: true
            label: I18n.tr("Hyprland blur")
            hint: I18n.tr("Blur behind transparent windows")
            checked: root.app.hyprBlur
            onToggled: value => {
                root.app.hyprBlur = value
                root.app.queueSave()
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            label: I18n.tr("Alacritty blur")
            hint: I18n.tr("Transparent terminal shows the desktop blur")
            checked: root.app.alacrittyBlur
            onToggled: value => {
                root.app.alacrittyBlur = value
                root.app.queueSave()
            }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Alacritty blur strength")
            from: 0
            to: 100
            value: root.app.alacrittyBlurStrength
            suffix: "%"
            enabled: root.app.alacrittyBlur
            opacity: enabled ? 1 : 0.45
            onMoved: value => {
                root.app.alacrittyBlurStrength = Math.round(value)
                root.app.queueSave()
            }
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Hyprland blur radius")
            from: 1
            to: 20
            value: root.app.hyprBlurSize
            suffix: "px"
            enabled: root.app.hyprBlur
            opacity: enabled ? 1 : 0.45
            onMoved: value => {
                root.app.hyprBlurSize = Math.round(value)
                root.app.queueSave()
            }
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
            text: I18n.tr("hyprland/ui_overrides.lua + animations.lua")
            font.family: Theme.mono
            font.pixelSize: 10
            color: Theme.dim
        }

        SettingsButton {
            icon: "󰄬"
            text: I18n.tr("Apply all settings")
            primary: true
            onClicked: root.app.applyAll()
        }
    }
}
