import QtQuick
import QtQuick.Controls.Basic

ComboBox {
    id: root

    property string valueField: "value"
    readonly property string pickedValue: {
        const item = root.model[root.currentIndex];
        if (item && item[root.valueField] !== undefined)
            return item[root.valueField];
        return root.currentText;
    }

    implicitHeight: 44
    font.family: Theme.mono
    font.pixelSize: 11
    leftPadding: 14
    rightPadding: 38

    contentItem: Text {
        leftPadding: 14
        rightPadding: 34
        text: root.displayText
        color: Theme.text
        font: root.font
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    indicator: Text {
        x: root.width - width - 14
        y: (root.height - height) / 2
        text: "󰅀"
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: 13
    }

    background: Rectangle {
        radius: 10
        color: "#22ffffff"
        border.width: 1
        border.color: root.activeFocus ? "#7cc7f5" : "#35ffffff"
    }

    popup: Popup {
        y: root.height + 6
        width: root.width
        padding: 6
        background: Rectangle {
            radius: 12
            color: "#e61b2b43"
            border.width: 1
            border.color: "#35506f"
        }
        contentItem: ListView {
            clip: true
            implicitHeight: Math.min(contentHeight, 280)
            currentIndex: root.highlightedIndex
            model: root.popup.visible ? root.delegateModel : null
        }
    }

    delegate: ItemDelegate {
        width: root.width
        height: 36
        highlighted: root.highlightedIndex === index

        contentItem: Text {
            text: root.textRole
                ? (typeof modelData === "object" && modelData[root.textRole] !== undefined
                    ? modelData[root.textRole] : modelData)
                : modelData
            color: highlighted ? "#7cc7f5" : Theme.text
            font.family: Theme.mono
            font.pixelSize: 10
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            leftPadding: 8
        }

        background: Rectangle {
            radius: 7
            color: highlighted ? "#243a58" : "transparent"
        }
    }
}
