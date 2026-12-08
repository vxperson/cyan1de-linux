import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

// Password field with the same row layout as TextFieldRow. The value is only
// held in memory; AccountsPage hashes it with openssl before persisting.
RowLayout {
    id: root

    property string label: ""
    property string value: ""
    property string placeholder: ""
    property int labelWidth: 132
    property string tooltip: ""

    signal edited(string value)

    spacing: 10

    SettingLabel {
        Layout.preferredWidth: root.labelWidth
        text: root.label
        tooltipText: root.tooltip
        elide: Text.ElideRight
    }

    TextField {
        id: field

        Layout.fillWidth: true
        Layout.preferredHeight: 28
        text: root.value
        placeholderText: root.placeholder
        placeholderTextColor: Theme.dim
        color: Theme.accentSoft
        font.family: Theme.mono
        font.pixelSize: 11
        echoMode: TextInput.Password
        passwordCharacter: "•"
        selectByMouse: true
        leftPadding: 8
        rightPadding: 8
        background: Rectangle {
            color: Theme.bg
            radius: Theme.controlRadius
            border.width: 1
            border.color: field.activeFocus ? Theme.accent : Theme.border
        }

        Component.onCompleted: text = root.value

        onTextEdited: root.edited(text)
        onEditingFinished: {
            if (text !== root.value)
                root.edited(text);
        }
    }

    onValueChanged: {
        if (field.text !== root.value)
            field.text = root.value;
    }
}
