import QtQuick

// A value that follows `target` like a spring, stepped once per drawn frame.
// (Qt's SpringAnimation only steps every 16 ms, which judders on screens faster than 60 Hz.)
// It keeps its speed when the target moves half-way, and stops ticking once at rest.
FrameAnimation {
    id: spring

    property real target: 0
    property real value: 0
    property real velocity: 0
    // Seconds for one swing; smaller is snappier.
    property real response: 0.35
    // 1 never overshoots from rest; below 1 bounces a little.
    property real dampingRatio: 0.8
    // Never below this (a height folding to 0 mustn't dip under the top edge).
    property real minimum: -Infinity

    // The first target is taken as is; later ones are animated to.
    property bool ready: false
    Component.onCompleted: {
        value = target
        ready = true
    }
    onTargetChanged: {
        if (!ready)
            return
        if (!running)
            start()
    }
    function jump() {
        stop()
        velocity = 0
        value = target
    }

    onTriggered: {
        const omega = 2 * Math.PI / Math.max(0.01, response)
        const k = omega * omega
        const c = 2 * dampingRatio * omega
        // A long stall (window hidden) shouldn't fling it.
        const dt = Math.min(frameTime, 1 / 30)
        const n = Math.max(1, Math.ceil(dt * 480))
        const h = dt / n
        let x = value, v = velocity
        for (let i = 0; i < n; i++) {
            v += (k * (target - x) - c * v) * h
            x += v * h
        }
        if (Math.abs(target - x) < 0.5 && Math.abs(v) < 30) {
            x = target
            v = 0
            stop()
        }
        velocity = v
        value = Math.max(minimum, x)
    }
}
