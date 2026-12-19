import QtQuick

// Draw a single piece of glass. Fading the children separately leaves darker
// silhouettes wherever overlapping items cross Umbriel's blur threshold.
Rectangle {
    id: surface
    property bool shown: false
    property real pivot: 0.5
    property bool centered: false
    property real reveal: shown ? 1 : 0
    readonly property real distance: Theme.reduce ? 0 : 1 - reveal

    visible: shown || reveal > 0
    enabled: shown
    radius: centered ? 20 : 16
    border.color: Theme.line
    border.width: 1
    layer.enabled: visible
    layer.smooth: true
    opacity: reveal
    // Inside the layer keep an opaque backing through the fade. Once the
    // whole surface is visible, the background settles at Theme.panel.a.
    color: Qt.alpha(Theme.surface, opacity <= Theme.panel.a ? 1 : Theme.panel.a / opacity)
    transform: [
        Scale {
            origin.x: surface.width * surface.pivot
            origin.y: surface.centered ? surface.height / 2 : 0
            xScale: 1 - (surface.centered ? 0.025 : 0.055) * surface.distance
            yScale: xScale
        },
        Translate { y: surface.centered ? 0 : -Theme.edge * surface.distance }
    ]
    Behavior on reveal {
        id: transition
        Motion {
            // targetValue is set before the animation starts, including reversals.
            duration: transition.targetValue ? Theme.enter : Theme.leave
            curve: Theme.unfold
        }
    }
}
