import QtQuick
import QtQuick.Layouts

// Keyboard / pointer / touchpad / gesture settings from input.lua.
ColumnLayout {
    id: root

    property var app

    spacing: 14

    Text {
        text: I18n.tr("Input")
        font.family: Theme.mono
        font.pixelSize: 18
        font.weight: Font.DemiBold
        color: Theme.text
    }

    SettingLabel {
        text: I18n.tr("Keyboard, mouse and touchpad settings from ~/.config/hypr/hyprland/input.lua.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("KEYBOARD")

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Layout")
            tooltip: I18n.tr("XKB keyboard layout, for example us or de.")
            value: root.app.inKbLayout
            placeholder: I18n.tr("us")
            onEdited: value => root.app.inKbLayout = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Variant")
            value: root.app.inKbVariant
            placeholder: I18n.tr("")
            onEdited: value => root.app.inKbVariant = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Model")
            value: root.app.inKbModel
            placeholder: I18n.tr("")
            onEdited: value => root.app.inKbModel = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Options")
            value: root.app.inKbOptions
            placeholder: I18n.tr("e.g. caps:swapescape")
            onEdited: value => root.app.inKbOptions = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Rules")
            value: root.app.inKbRules
            placeholder: I18n.tr("")
            onEdited: value => root.app.inKbRules = value
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("POINTER")

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Follow mouse")
            from: 0
            to: 2
            value: root.app.inFollowMouse
            onMoved: value => root.app.inFollowMouse = Math.round(value)
        }

        SliderField {
            Layout.fillWidth: true
            label: I18n.tr("Sensitivity")
            tooltip: I18n.tr("Global pointer sensitivity multiplier.")
            from: -1
            to: 1
            stepSize: 0.05
            decimals: 2
            value: root.app.inSensitivity
            onMoved: value => root.app.inSensitivity = Math.round(value * 100) / 100
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Accel profile")
            value: root.app.inAccelProfile
            placeholder: I18n.tr("flat")
            onEdited: value => root.app.inAccelProfile = value
        }

        ToggleRow {
            Layout.fillWidth: true
            label: I18n.tr("Disable acceleration")
            hint: I18n.tr("force_no_accel")
            checked: root.app.inForceNoAccel
            onToggled: value => root.app.inForceNoAccel = value
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("TOUCHPAD")

        ToggleRow {
            Layout.fillWidth: true
            label: I18n.tr("Natural scrolling")
            hint: I18n.tr("touchpad.natural_scroll")
            checked: root.app.inNaturalScroll
            onToggled: value => root.app.inNaturalScroll = value
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("GESTURES")

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Fingers")
            value: String(root.app.gestureFingers)
            placeholder: I18n.tr("3")
            onEdited: value => root.app.gestureFingers = parseInt(value, 10) || 3
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Direction")
            value: root.app.gestureDirection
            placeholder: I18n.tr("horizontal")
            onEdited: value => root.app.gestureDirection = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Action")
            value: root.app.gestureAction
            placeholder: I18n.tr("workspace")
            onEdited: value => root.app.gestureAction = value
        }
    }

    SectionCard {
        Layout.fillWidth: true
        title: I18n.tr("PER-DEVICE OVERRIDE")
        subtitle: I18n.tr("Optional sensitivity override for a named device.")

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Device name")
            value: root.app.deviceName
            placeholder: I18n.tr("epic-mouse-v1")
            onEdited: value => root.app.deviceName = value
        }

        TextFieldRow {
            Layout.fillWidth: true
            label: I18n.tr("Sensitivity")
            tooltip: I18n.tr("Sensitivity override for the selected input device.")
            value: String(root.app.deviceSensitivity)
            placeholder: I18n.tr("-0.5")
            onEdited: value => root.app.deviceSensitivity = parseFloat(value) || 0
        }
    }
}
