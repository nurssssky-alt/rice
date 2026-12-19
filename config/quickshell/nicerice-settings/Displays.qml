pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "Geometry.js" as Geo

PaneBody {
    id: view
    property int selected: 0
    readonly property var outputs: Store.drafts.displays ?? []
    readonly property int current: Math.min(selected, outputs.length - 1)
    readonly property var output: outputs[current] ?? ({})
    readonly property var info: Store.data.screens?.[output.name] ?? ({})
    readonly property var modes: info.modes ?? []
    function change(fields) { Store.put(Geo.change(outputs, current, fields)) }
    function resolution(m) { return m.width + " × " + m.height }
    function frequency(n) { return n ? (n / 1000).toLocaleString(Qt.locale("ru_RU"), "f", n % 1000 ? 2 : 0) + " Гц" : "Авто" }
    readonly property var logical: outputs.length ? Geo.rect(output) : ({w:0, h:0})
    readonly property bool canApply: !scaleControl.invalid
    Component.onCompleted: {
        selected = Math.max(0, outputs.findIndex(o => Store.data.screens[o.name]?.focused))
    }
    Rectangle {
        id: board
        Layout.fillWidth: true
        // Reserve five rows so the scale editor stays put when crossing 100%.
        Layout.preferredHeight: Math.min(242, Math.max(174, view.height - 392))
        color: Qt.alpha(Theme.colors.surface_container_lowest ?? "#101418", .6)
        border.color: Qt.alpha(Theme.ink, .08)
        radius: 15
        clip: true
        readonly property var region: view.outputs.length ? Geo.bounds(view.outputs) : ({x:0,y:0,w:1,h:1})
        readonly property real ratio: Math.min((width-66)/region.w, (height-64)/region.h)
        readonly property real startX: (width - region.w*ratio)/2
        readonly property real startY: (height - region.h*ratio)/2 - 7
        Canvas {
            anchors.fill: parent
            readonly property color dots: Qt.alpha(Theme.muted, .18)
            onDotsChanged: requestPaint()
            onPaint: {
                const c = getContext("2d")
                c.reset()
                c.fillStyle = dots
                for (let x = (width%16)/2 + 8; x < width-4; x += 16)
                    for (let y = (height%16)/2 + 8; y < height-4; y += 16)
                        c.fillRect(Math.round(x),Math.round(y),1.2,1.2)
            }
        }
        Repeater {
            model: view.outputs.length
            Item {
                id: monitor
                required property int index
                readonly property var entry: view.outputs[index]
                readonly property string brand: {
                    const label = Store.data.screens[entry.name]?.label
                    return label && label !== entry.name ? label.split(" ")[0] : ""
                }
                readonly property var box: Geo.rect(entry)
                readonly property bool chosen: view.current === index
                readonly property bool dragging: pointer.pressed && view.outputs.length > 1
                readonly property real originX: Math.round(board.startX + (box.x-board.region.x)*board.ratio) + 5
                readonly property real originY: Math.round(board.startY + (box.y-board.region.y)*board.ratio) + 5
                x: originX + (dragging ? pointer.deltaX : 0)
                y: originY + (dragging ? pointer.deltaY : 0)
                width: Math.max(24, Math.round(box.w*board.ratio)-10)
                height: Math.max(22, Math.round(box.h*board.ratio)-10)
                z: dragging ? 3 : chosen ? 2 : 1
                scale: dragging && !Theme.reduce ? 1.035 : 1
                Behavior on x { enabled: !monitor.dragging && !Theme.reduce; Motion { duration: Theme.enter; curve: Theme.unfold } }
                Behavior on y { enabled: !monitor.dragging && !Theme.reduce; Motion { duration: Theme.enter; curve: Theme.unfold } }
                Behavior on width { enabled: !Theme.reduce; Motion { duration: Theme.enter; curve: Theme.unfold } }
                Behavior on height { enabled: !Theme.reduce; Motion { duration: Theme.enter; curve: Theme.unfold } }
                Behavior on scale { Motion {} }
                Rectangle {
                    anchors.fill: parent
                    color: Theme.colors.surface_container_lowest ?? "#101316"
                    radius: 10
                    border.width: monitor.chosen ? 2 : 1
                    border.color: monitor.chosen ? Theme.accent : Qt.alpha(Theme.ink, pointer.containsMouse ? .85 : .45)
                    Behavior on border.color { ColorAnimation { duration: Theme.fade } }
                }
                ClippingRectangle {
                    anchors.fill: parent; anchors.margins: 5
                    radius: 6
                    color: Theme.surface
                    Image {
                        anchors.fill: parent
                        source: Theme.palette.url ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 620
                        opacity: monitor.chosen ? .91 : pointer.containsMouse ? .8 : .65
                        Behavior on opacity { Motion {} }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(identity.implicitWidth + 26, parent.width)
                        height: Math.min(42, parent.height)
                        color: Qt.rgba(.04, .065, .095, .67)
                        radius: 12
                        RowLayout {
                            id: identity
                            anchors.centerIn: parent
                            spacing: 8
                            LabelText {
                                text: monitor.index + 1
                                font.pixelSize: 21
                                font.family: Theme.rounded
                                font.weight: Font.DemiBold
                                color: "white"
                            }
                            LabelText {
                                visible: !!monitor.brand && monitor.width > implicitWidth + 72
                                text: monitor.brand
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                color: "white"
                            }
                        }
                    }
                }
                Rectangle {
                    anchors { top: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    width: Math.min(24, monitor.width / 5); height: 8
                    color: monitor.chosen ? Qt.alpha(Theme.accent, .66) : Qt.alpha(Theme.muted, .35)
                    Rectangle {
                        anchors { top: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: parent.width * 2.4; height: 3; radius: 1.5
                        color: parent.color
                    }
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Store.data.screens[monitor.entry.name]?.label ?? monitor.entry.name
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property point start
                    property real deltaX: 0
                    property real deltaY: 0
                    onPressed: e => {
                        deltaX = 0; deltaY = 0
                        start = mapToItem(board, e.x, e.y)
                        if (view.selected !== monitor.index) scaleControl.finish()
                        view.selected = monitor.index
                    }
                    onPositionChanged: e => {
                        if (!pressed) return
                        const p = mapToItem(board,e.x,e.y)
                        deltaX = p.x-start.x; deltaY = p.y-start.y
                    }
                    onReleased: {
                        if (Math.abs(deltaX) + Math.abs(deltaY) < 6) return
                        const a = monitor.box
                        Store.put(Geo.snap(view.outputs, monitor.index, a.x+deltaX/board.ratio, a.y+deltaY/board.ratio))
                    }
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 10
        Note { text: view.outputs.length > 1 ? "Перетащи экраны, чтобы изменить их расположение." : "Подключён один монитор." }
        Btn {
            visible: view.outputs.length === 2
            mark: "move"; text: "Поменять местами"
            onClicked: Store.put(Geo.swap(view.outputs))
        }
    }
    Divider {}
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 6
        spacing: 10
        LabelText {
            Layout.fillWidth: true
            text: (view.current+1) + "   " + (view.info.label ?? "Экран")
            font.family: Theme.rounded
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
        LabelText { text: view.output.name ?? ""; visible: text !== view.info.label; color: Theme.muted }
    }
    Setting {
        title: "Разрешение"
        Choice {
            caption: "Разрешение"
            options: Array.from(new Set(view.modes.map(view.resolution))).map(s => ({name:s, id:s}))
            selected: view.resolution(view.output)
            onPicked: id => {
                const choices = view.modes.filter(m => view.resolution(m) === id)
                view.change(choices.find(m => m.hz === view.output.hz) ?? choices[0])
            }
        }
    }
    Setting {
        title: "Частота обновления"
        Choice {
            caption: "Частота обновления"
            options: view.modes.filter(m => view.resolution(m) === view.resolution(view.output))
                               .map(m => ({name:view.frequency(m.hz), id:m.hz}))
            selected: view.output.hz
            onPicked: n => view.change({hz:n})
        }
    }
    Setting {
        title: "Масштаб"
        detail: scaleControl.invalid ? "Введи от 25 до 400 %"
                : view.logical.w + " × " + view.logical.h + " в интерфейсе"
        ScaleEditor {
            id: scaleControl
            factor: view.output.scale ?? 1
            monitor: view.output.name ?? ""
            onPicked: v => view.change({scale:v})
        }
    }
    Setting {
        visible: view.output.scale < 1
        title: "Повысить резкость"
        detail: "Для всего экрана, включая фото и видео"
        SwitchButton {
            text: "Повысить резкость"
            value: view.output.sharpen ?? false
            onFlipped: yes => view.change({sharpen: yes})
        }
    }
    Setting {
        title: "Поворот"
        Choice {
            options: [{name:"Обычный",id:"normal"},{name:"90°",id:"90"},{name:"180°",id:"180"},{name:"270°",id:"270"},
                      {name:"Зеркально",id:"flipped"},{name:"Зеркально, 90°",id:"flipped-90"},
                      {name:"Зеркально, 180°",id:"flipped-180"},{name:"Зеркально, 270°",id:"flipped-270"}]
            selected: view.output.transform
            onPicked: v => view.change({transform:v})
        }
    }
}
