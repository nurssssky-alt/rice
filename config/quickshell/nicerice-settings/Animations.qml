import QtQuick
import QtQuick.Layouts

PaneBody {
    id: view
    readonly property var prefs: Store.drafts.motion
    readonly property bool reduced: Store.data.forceReduce || prefs.reduce
    function replay() {
        sample.reverse = !sample.reverse
        animation.restart()
    }
    // Same second-order response as the Umbriel travel spring, sampled over 0.6s.
    function travel(time) {
        const d = prefs.spring / 100 + .05
        const t = time * .6 * Math.sqrt(440)
        if (time === 1) return 1
        if (d === 1) return 1 - (1+t)*Math.exp(-t)
        const f = Math.sqrt(Math.abs(1 - d*d))
        const s = f*t
        const value = d < 1 ? Math.cos(s)+d/f*Math.sin(s) : Math.cosh(s)+d/f*Math.sinh(s)
        return 1 - Math.exp(-d*t) * value
    }
    Backdrop {
        id: sample
        Layout.fillWidth: true
        Layout.preferredHeight: 204
        property real elapsed: 1
        property bool reverse: false
        readonly property real progress: view.reduced ? elapsed : view.travel(elapsed)
        readonly property real position: reverse ? progress : 1-progress
        NumberAnimation {
            id: animation
            target: sample; property: "elapsed"
            from: 0; to: 1
            duration: view.reduced ? 120 : 60000/view.prefs.speed
            easing.type: view.reduced ? Easing.OutCubic : Easing.Linear
        }
        SampleWindow {
            width: Math.min(sample.width * .52, 236); height: 128
            anchors.verticalCenter: parent.verticalCenter
            x: (sample.width - width)/2 - (view.reduced ? 0 : sample.position * sample.width)
            opacity: view.reduced ? 1 - sample.position : 1
            active: true
        }
        SampleWindow {
            width: Math.min(sample.width * .48, 198); height: 114
            anchors.verticalCenter: parent.verticalCenter
            x: (sample.width - width)/2 + (view.reduced ? 0 : (1-sample.position) * sample.width)
            opacity: view.reduced ? sample.position : 1
            active: true
            glyph: "music"
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: view.replay() }
        IconButton {
            anchors { right: parent.right; bottom: parent.bottom; margins: 12 }
            glyph: "reload"; text: "Показать переход"
            base: Qt.alpha(Theme.surface,.9); over: Theme.surface
            onClicked: view.replay()
        }
    }
    Note { text: "Нажми на превью, чтобы посмотреть смену рабочего стола."; Layout.topMargin: 7; Layout.bottomMargin: 12 }
    ScaleRow { title: "Скорость"; field: "speed"; start: 50; end: 180; step: 5; unit: "%"; enabled: !view.reduced }
    ScaleRow {
        title: "Плавность"
        detail: "Влево — упруго, вправо — спокойнее."
        field: "spring"; start: 65; end: 110; enabled: !view.reduced
        format: v => v < 78 ? "Бодро" : v < 96 ? "Мягко" : "Плавно"
    }
    Divider {}
    Setting {
        title: "Меньше движения"
        detail: Store.data.forceReduce ? "Включено вне приложения, в настройках сеанса." :
                "Убрать движение окон и оставить короткие затухания в меню."
        SwitchButton {
            text: "Меньше движения"
            enabled: !Store.data.forceReduce
            value: view.reduced
            onFlipped: yes => Store.edit("reduce", yes)
        }
    }
}
