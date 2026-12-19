pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Rectangle {
    id: nav
    required property bool collapsed
    signal drag()
    function search() { if (!collapsed) { query.forceActiveFocus(); query.selectAll() } }
    color: Qt.alpha(Theme.colors.surface_container_lowest ?? "#0c1015", .69)
    Rectangle { width: 1; height: parent.height; anchors.right: parent.right; color: Qt.alpha(Theme.ink, .06) }
    MouseArea { anchors.fill: brand; onPressed: nav.drag() }
    RowLayout {
        id: brand
        x: nav.collapsed ? 20 : 22
        height: 67
        spacing: 10
        Item {
            implicitWidth: 24; implicitHeight: 24
            Rectangle {
                x: 0; y: 1; width: 10; height: 22; radius: 4
                color: Theme.accent
            }
            Rectangle {
                x: 13; y: 1; width: 10; height: 12; radius: 4
                color: Theme.accent
            }
            Rectangle {
                x: 13; y: 16; width: 10; height: 7; radius: 3
                color: Qt.alpha(Theme.accent, .5)
            }
        }
        LabelText {
            visible: !nav.collapsed
            text: "NiceRice"
            font.family: Theme.rounded
            font.pixelSize: 20
            font.weight: Font.Bold
            font.letterSpacing: -.55
        }
    }
    Field {
        id: query
        x: 14; y: 68
        width: nav.width - 28
        visible: !nav.collapsed
        search: true
        placeholderText: "Поиск настроек"
        Keys.onEscapePressed: { clear(); focus = false }
        Keys.onDownPressed: list.forceActiveFocus()
        onAccepted: {
            if (list.count) { Store.navigate(list.model[Math.max(0, list.currentIndex)].idx); clear() }
        }
    }
    ListView {
        id: list
        readonly property string term: query.visible ? query.text.trim().toLowerCase() : ""
        x: 10; y: query.visible ? 119 : 68
        width: nav.width - 20
        height: nav.height - y - 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationWraps: true
        model: Store.sections.map((s, i) => Object.assign({idx:i}, s)).filter(s =>
            !term || (s.title + " " + s.tags).toLowerCase().includes(term))
        currentIndex: term ? 0 : Store.index
        onActiveFocusChanged: if (!activeFocus && !term) currentIndex = Qt.binding(() => list.term ? 0 : Store.index)
        Keys.onReturnPressed: if (currentItem) { Store.navigate(model[currentIndex].idx); query.clear() }
        ScrollIndicator.vertical: ScrollIndicator {}
        LabelText {
            visible: !list.count
            width: parent.width
            y: 10
            text: "Ничего не найдено"
            color: Theme.muted
            horizontalAlignment: Text.AlignHCenter
        }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool chosen: row.modelData.idx === Store.index
            readonly property bool split: !list.term && [3, 5, 8].includes(row.modelData.idx)
            height: (nav.collapsed ? 42 : 40) + (split ? 15 : 0)
            width: list.width
            Rectangle {
                visible: row.split
                height: 1
                x: 11; y: 7
                width: parent.width - 22
                color: Qt.alpha(Theme.ink, .08)
            }
            Pressable {
                id: button
                anchors { bottom: parent.bottom; bottomMargin: 2 }
                width: parent.width
                height: nav.collapsed ? 40 : 38
                text: row.modelData.title
                Accessible.name: text
                Accessible.selected: row.chosen
                base: row.chosen ? Qt.alpha(Theme.accent, .17) :
                      list.activeFocus && list.currentIndex === row.index ? Theme.fill : "transparent"
                over: row.chosen ? Qt.alpha(Theme.accent, .215) : Theme.fill
                onClicked: { Store.navigate(row.modelData.idx); query.clear() }
                Hint { visible: nav.collapsed && button.hovered; text: button.text }
                contentItem: RowLayout {
                    spacing: 11
                    Mark {
                        Layout.leftMargin: nav.collapsed ? 12 : 13
                        name: row.modelData.key
                        ink: row.chosen ? Theme.accent : Theme.muted
                        size: 18
                    }
                    LabelText {
                        Layout.fillWidth: true
                        visible: !nav.collapsed
                        text: button.text
                        color: row.chosen ? Theme.accent : Theme.ink
                        font.pixelSize: 14
                        font.weight: row.chosen ? Font.DemiBold : Font.Medium
                    }
                }
            }
        }
    }
}
