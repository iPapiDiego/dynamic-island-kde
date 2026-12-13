import QtQuick
import QtTest
import "ui"

// The outline, pixel by pixel: what is filled decides what the eye and the blur see.
TestCase {
    id: tc
    name: "IslaShape"
    width: 300
    height: 200
    visible: true
    when: windowShown

    Component {
        id: shapeComp
        IslaShape { width: 200; height: 120; bodyX: 10; bodyWidth: 180; radius: 30; fill: "#ff0000" }
    }

    function render(props) {
        const s = createTemporaryObject(shapeComp, tc, props)
        waitForRendering(s)
        return grabImage(s)
    }
    // The fill colour, not whatever the test window has behind it.
    function filled(image, x, y) { return image.red(x, y) > 200 && image.green(x, y) < 90 }

    function test_notch_has_ears_that_curve_into_the_panel() {
        const image = render({ ears: 10, pill: false })
        verify(filled(image, 100, 60), "middle")
        // The ears reach out along the top edge...
        verify(filled(image, 9, 0), "left ear, against the panel")
        verify(filled(image, 190, 0), "right ear, against the panel")
        // ...and curve back in below it.
        verify(!filled(image, 2, 7), "under the left ear")
        verify(!filled(image, 197, 7), "under the right ear")
        verify(!filled(image, 5, 60), "beside the body")
        // Square against the panel, round at the bottom.
        verify(filled(image, 11, 1), "top left of the body")
        verify(!filled(image, 12, 117), "bottom left corner")
        verify(!filled(image, 187, 117), "bottom right corner")
        verify(filled(image, 100, 118), "bottom edge")
    }

    function test_pill_is_round_on_all_four_corners() {
        const image = render({ ears: 10, pill: true })
        verify(filled(image, 100, 60), "middle")
        verify(!filled(image, 12, 2), "top left corner")
        verify(!filled(image, 187, 2), "top right corner")
        verify(!filled(image, 12, 117), "bottom left corner")
        verify(filled(image, 100, 1), "top edge")
        verify(!filled(image, 5, 0), "no ears")
    }
}
