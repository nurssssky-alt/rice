pragma ComponentBehavior: Bound

import QtQuick

// Each anchor owns its surface. Related pages slide inside one piece of glass.
MenuSurface {
    id: panel
    required property var views
    required property int preferredWidth
    property bool underTrack: false
    readonly property string requested: views[Hub.page] ? Hub.page : ""
    shown: requested !== ""
    property var front: first
    // Keep the search field stationary as the result count changes.
    readonly property real anchorHeight: front.page === "search" && front.item
            ? front.item.maximumHeight + 2 * Theme.padding : height
    width: Math.min(parent.width - 2 * Theme.edge, preferredWidth)
    height: Math.min(parent.height - 2 * Theme.edge, front.implicitHeight + 2 * Theme.padding)
    x: centered || underTrack ? Math.round((parent.width - width) / 2) : parent.width - width - Theme.edge
    y: centered ? Math.max(Theme.edge, Math.round((parent.height - anchorHeight) * 0.39)) : Theme.edge
    Behavior on height {
        enabled: panel.shown && panel.reveal > .98 && !panel.centered && !Theme.reduce
        Motion { id: resize; duration: Theme.shift; curve: Theme.unfold }
    }

    function release() {
        if (opacity === 0 && !shown) {
            first.clearPage()
            second.clearPage()
        }
    }
    onRequestedChanged: {
        if (!requested) {
            release()
            return
        }
        if (!front.page && !centered && !underTrack)
            pivot = requested === "calendar" ? .84 : requested === "network" ? .45 : .62
        viewport.contentY = 0
        if (!front.page || front.page === requested) {
            front.page = requested
        } else {
            const old = front
            const direction = requested === "controls" ? -1 : 1
            const next = old === first ? second : first
            const returning = next.page === requested
            next.page = requested
            front = next
            next.slide(returning ? next.position : direction, 0)
            old.slide(old.position, -direction)
        }
        front.item?.forceActiveFocus()
    }
    onOpacityChanged: release()

    component Pane: Loader {
        id: pane
        property string page: ""
        property real position: 0
        readonly property bool current: panel.front === pane
        enabled: current && panel.shown
        focus: enabled
        z: current ? 1 : 0
        x: Theme.padding / 2 + (Theme.reduce ? 0 : position * 20)
        y: Theme.padding / 2
        width: viewport.width - Theme.padding
        opacity: Math.pow(1 - Math.abs(position), Theme.reduce ? 1 : 2)
        source: page ? panel.views[page] + ".qml" : ""
        Keys.onEscapePressed: Hub.close()
        function clearPage() {
            slideMotion.stop()
            page = ""
            position = 0
        }
        function slide(start, end) {
            slideMotion.stop()
            position = start
            slideMotion.to = end
            slideMotion.start()
        }
        Motion {
            id: slideMotion
            target: pane
            property: "position"
            duration: pane.current ? Theme.shift : Theme.fade
            curve: pane.current ? Theme.unfold : Theme.settle
            onFinished: if (!pane.current) pane.clearPage()
        }
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Flickable {
        id: viewport
        anchors.fill: parent
        anchors.margins: Theme.padding / 2
        contentHeight: panel.front.implicitHeight + Theme.padding
        interactive: contentHeight > height
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Pane { id: first }
        Pane { id: second }
    }
    Rectangle {
        visible: viewport.interactive && !resize.running
        width: 2
        radius: 1
        color: Qt.alpha(Theme.muted, 0.48)
        x: panel.width - 6
        y: Theme.padding + viewport.visibleArea.yPosition * (panel.height - 2 * Theme.padding)
        height: viewport.visibleArea.heightRatio * (panel.height - 2 * Theme.padding)
    }
}
