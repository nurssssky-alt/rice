pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Modal {
    id: sheet
    required property string title
    required property string hint
    required property var items
    property string empty: "Ничего не найдено"
    signal chosen(var item)
    readonly property var matches: {
        const q = search.text.trim().toLowerCase()
        return items.filter(o => !q || (o.name + " " + o.id + " " + (o.tags ?? "")).toLowerCase().includes(q))
    }
    function select(index) {
        if (index >= 0 && matches[index]) {
            const item = matches[index]
            close()
            chosen(item)
        }
    }
    onOpened: { search.clear(); list.currentIndex = 0; search.forceActiveFocus() }
    onMatchesChanged: if (visible) list.currentIndex = 0
    preferred: 450
    contentItem: ColumnLayout {
        spacing: 12
        RowLayout {
            LabelText { text: sheet.title; font.pixelSize: 18; font.weight: Font.DemiBold; Layout.fillWidth: true }
            IconButton { glyph: "close"; text: "Закрыть"; size: 15; onClicked: sheet.close() }
        }
        Field {
            id: search
            search: true
            Layout.fillWidth: true
            placeholderText: sheet.hint
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            onAccepted: sheet.select(list.currentIndex)
        }
        ListView {
            id: list
            model: sheet.matches
            clip: true
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(300, Math.max(130, (sheet.Overlay.overlay?.height ?? 600)-236))
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationWraps: true
            highlightMoveDuration: Theme.tap
            ScrollIndicator.vertical: ScrollIndicator {}
            Note { text: sheet.empty; visible: !list.count; anchors.centerIn: parent }
            delegate: Pressable {
                id: item
                required property var modelData
                required property int index
                width: list.width
                height: 40
                text: modelData.name
                Accessible.name: text
                base: list.currentIndex === index ? Qt.alpha(Theme.accent, .14) : "transparent"
                onClicked: sheet.select(index)
                contentItem: RowLayout {
                    LabelText { Layout.leftMargin: 12; Layout.fillWidth: true; text: item.text }
                    LabelText { Layout.rightMargin: 12; text: item.modelData.detail ?? ""; color: Theme.muted }
                }
            }
        }
    }
}
