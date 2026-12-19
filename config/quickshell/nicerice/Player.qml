import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Widgets

ColumnLayout {
    id: card
    property bool compact: false
    readonly property var p: Hub.player
    readonly property var launcher: !p ? DesktopEntries.applications.values.find(app =>
        !app.noDisplay && app.categories.includes("Player") && app.categories.includes("Audio")) : null
    readonly property string title: p?.trackTitle || p?.identity || "Музыка"
    readonly property string artist: p?.trackArtist || p?.trackAlbum || (p ? p.identity : "Ничего не играет")
    property real playhead: 0
    spacing: 4

    function stamp(t) {
        const s = Math.max(0, Math.floor(t))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    function sync() {
        const pos = p?.positionSupported ? Math.max(0, p.position) : 0
        playhead = p?.lengthSupported && p.length > 0 ? Math.min(pos, p.length) : pos
    }
    function openPlayer() {
        if (p?.canRaise) { Hub.close(); p.raise() }
        else if (!p && launcher) Hub.launchEntry(launcher)
    }
    onPChanged: sync()
    Component.onCompleted: sync()
    Timer { running: !card.compact && !!card.p && !seek.pressed; repeat: true; interval: 750; onTriggered: card.sync() }

    GridLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: card.compact ? 48 : 76
        columns: card.compact ? 3 : 2
        columnSpacing: card.compact ? 8 : 12
        rowSpacing: 4

        Pressable {
            id: cover
            Layout.rowSpan: card.compact ? 1 : 2
            Layout.preferredWidth: card.compact ? 32 : 76
            Layout.preferredHeight: Layout.preferredWidth
            text: card.compact ? "Открыть плеер" : card.p?.identity || card.launcher?.name || "Музыка"
            rounding: card.compact ? 8 : 10
            onClicked: card.compact ? Hub.page = "music" : card.openPlayer()
            contentItem: ClippingRectangle {
                radius: cover.rounding
                color: card.compact ? "transparent" : Theme.fill
                Glyph {
                    anchors.centerIn: parent
                    name: "music"
                    ink: Theme.accent
                    size: card.compact ? 18 : 26
                    visible: art.status !== Image.Ready
                }
                Image {
                    id: art
                    anchors.fill: parent
                    source: card.p?.trackArtUrl ?? ""
                    asynchronous: true
                    retainWhileLoading: true
                    sourceSize.width: 192
                    fillMode: Image.PreserveAspectCrop
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 4
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0
                HoverHandler { id: hover }
                TapHandler { enabled: card.compact; onTapped: Hub.page = "music" }
                Hint {
                    visible: card.enabled && hover.hovered && (titleLabel.truncated || artistLabel.truncated)
                    text: card.title + "\n" + card.artist
                }
                LabelText {
                    id: titleLabel
                    text: card.title
                    Layout.fillWidth: true
                    font.pixelSize: card.compact ? 13 : 15
                    font.weight: Font.DemiBold
                }
                LabelText { id: artistLabel; text: card.artist; Layout.fillWidth: true; color: Theme.muted; font.pixelSize: 12 }
            }
            IconButton {
                visible: !card.compact
                text: "Закрыть"
                glyph: "close"
                size: 14
                onClicked: Hub.close()
            }
        }
        Row {
            spacing: card.compact ? 0 : 6
            IconButton {
                visible: !!card.p
                text: "Предыдущий трек"
                glyph: "prev"
                available: card.p?.canGoPrevious ?? false
                onClicked: card.p.previous()
            }
            IconButton {
                id: play
                text: !card.p ? (card.launcher ? "Открыть " + card.launcher.name : "Нет плеера") : card.p.isPlaying ? "Пауза" : "Воспроизвести"
                glyph: card.p?.isPlaying ? "pause" : "play"
                base: card.p ? Theme.accent : Theme.fill
                over: card.p ? Qt.lighter(Theme.accent, 1.08) : Theme.hover
                ink: card.p ? Theme.onAccent : Theme.ink
                available: card.p ? card.p.canTogglePlaying : !!card.launcher
                onClicked: card.p ? card.p.togglePlaying() : card.openPlayer()
                onGlyphChanged: if (visible && !Theme.reduce) feedback.restart()
                Motion {
                    id: feedback
                    target: play.contentItem
                    property: "scale"
                    from: .92
                    to: 1
                    duration: Theme.fade
                }
            }
            IconButton {
                visible: !!card.p
                text: "Следующий трек"
                glyph: "next"
                available: card.p?.canGoNext ?? false
                onClicked: card.p.next()
            }
        }
    }
    RowLayout {
        visible: !card.compact && !!card.p?.lengthSupported && card.p.length > 0
        Layout.fillWidth: true
        spacing: 8
        LabelText { text: card.stamp(card.playhead); color: Theme.muted; font.pixelSize: 12 }
        Slider {
            id: seek
            Layout.fillWidth: true
            Layout.minimumWidth: 48
            Layout.preferredHeight: 24
            enabled: card.p?.canSeek ?? false
            to: Math.max(1, card.p?.length ?? 0)
            value: card.playhead
            padding: 0
            horizontalPadding: 5
            Accessible.name: "Позиция в треке"
            onMoved: {
                if (card.p?.canSeek) {
                    card.playhead = value
                    card.p.position = value
                }
            }
            background: Rectangle {
                x: seek.leftPadding
                y: (seek.height - 4) / 2
                height: 4
                width: seek.availableWidth
                color: Theme.hover
                radius: 2
                Rectangle { width: parent.width * seek.visualPosition; height: 4; color: Theme.accent; radius: 2 }
            }
            handle: Rectangle {
                width: 10; height: 10; radius: 5; color: Theme.ink
                border.width: seek.visualFocus ? 2 : 0
                border.color: Theme.onAccent
                scale: seek.pressed && !Theme.reduce ? 1.2 : 1
                Behavior on scale { Motion { duration: seek.pressed ? Theme.tap : Theme.leave } }
                x: seek.visualPosition * seek.availableWidth
                y: (seek.height - height) / 2
            }
        }
        LabelText { text: card.stamp(card.p?.length ?? 0); color: Theme.muted; font.pixelSize: 12 }
    }
    Volume { visible: !card.compact; Layout.fillWidth: true }
}
