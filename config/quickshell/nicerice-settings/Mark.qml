import QtQuick
import QtQuick.Shapes

// One stroke weight throughout the settings sidebar, including at fractional scales.
Item {
    id: icon
    required property string name
    property color ink: Theme.ink
    property int size: 18
    implicitWidth: size
    implicitHeight: size
    readonly property var strokes: ({
        displays: "M5 4H19Q22 4 22 7V14Q22 17 19 17H5Q2 17 2 14V7Q2 4 5 4ZM12 17V21M8 21H16",
        keyboard: "M5 5H19Q22 5 22 8V16Q22 19 19 19H5Q2 19 2 16V8Q2 5 5 5ZM6 9h.1M10 9h.1M14 9h.1M18 9h.1M6 12h.1M10 12h.1M14 12h.1M18 12h.1M8 15h8",
        keys: "M9 9H6A3 3 0 1 1 9 6V18A3 3 0 1 1 6 15H18A3 3 0 1 1 15 18V6A3 3 0 1 1 18 9Z",
        windows: "M10 8V18Q10 21 7 21H5Q2 21 2 18V6Q2 3 5 3H7Q10 3 10 6ZM14 6Q14 3 17 3H19Q22 3 22 6V18Q22 21 19 21H17Q14 21 14 18V6Z",
        motion: "M4 8H8M2 12H6M4 16H8M10 12a6 6 0 1 0 12 0a6 6 0 1 0 -12 0",
        appearance: "M6 3H18Q21 3 21 6V18Q21 21 18 21H6Q3 21 3 18V6Q3 3 6 3ZM3 17L9 11L14 16L17 13L21 17M14 8a1.4 1.4 0 1 0 2.8 0a1.4 1.4 0 1 0 -2.8 0",
        bar: "M5 4H19Q22 4 22 7V17Q22 20 19 20H5Q2 20 2 17V7Q2 4 5 4ZM2 9H22",
        lock: "M7 10V7a5 5 0 1 1 10 0V10M7 10H17Q20 10 20 13V18Q20 21 17 21H7Q4 21 4 18V13Q4 10 7 10ZM12 14.5V16.5",
        startup: "M12 2V12M6 5.3A9 9 0 1 0 18 5.3",
        profiles: "M2 8L12 3L22 8L12 13ZM2 12L12 17L22 12M2 16L12 21L22 16",
        add: "M5 12H19M12 5V19", remove: "M5 12H19",
        up: "M6 14L12 8L18 14", down: "M6 10L12 16L18 10",
        move: "M4 9H20L16 5M20 15H4L8 19",
        export: "M4 14V18Q4 21 7 21H17Q20 21 20 18V14M12 15V3M7 8L12 3L17 8",
        import: "M4 14V18Q4 21 7 21H17Q20 21 20 18V14M12 3V15M7 10L12 15L17 10",
        trash: "M3 6H21M9 6V3H15V6M5 6L6 19Q6 21 9 21H15Q18 21 18 19L19 6M10 10V17M14 10V17",
        edit: "M4 16L16 4Q17.5 2.5 19 4L20 5Q21.5 6.5 20 8L8 20L3 21ZM14 6L18 10"
    })
    Shape {
        width: 24; height: 24
        scale: icon.size / 24
        anchors.centerIn: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.ink
            strokeWidth: 1.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.strokes[icon.name] ?? "" }
        }
    }
}
