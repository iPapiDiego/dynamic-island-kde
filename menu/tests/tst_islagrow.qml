import QtQuick
import QtTest
import "ui"

// How the outline grows out of the menu's icon when the menu opens.
TestCase {
    id: tc
    name: "IslaGrow"
    width: 100
    height: 100
    visible: true
    when: windowShown

    Component {
        id: growComp
        IslaGrow { fullX: 8; fullWidth: 600; fullHeight: 500; originX: 20; originWidth: 34 }
    }

    function test_at_rest_it_is_the_whole_body_and_nothing_ticks() {
        const g = createTemporaryObject(growComp, tc)
        verify(!g.running)
        compare([g.bodyX, g.bodyWidth, g.bodyHeight], [8, 600, 500])
        // It follows the popup when the user resizes it, without animating.
        g.fullHeight = 420
        compare(g.bodyHeight, 420)
        verify(!g.running)
    }

    function test_opening_grows_from_the_icon_and_stops() {
        const g = createTemporaryObject(growComp, tc)
        g.open()
        verify(g.running)
        compare(Math.round(g.bodyWidth), 34)
        compare(Math.round(g.bodyHeight), 0)
        compare(Math.round(g.bodyX + g.bodyWidth / 2), 20)
        tryCompare(g, "running", false, 3000)
        compare([g.bodyX, g.bodyWidth, g.bodyHeight], [8, 600, 500])
    }

    // Closed and opened again half-way: it starts over from the icon.
    function test_opening_again_starts_over() {
        const g = createTemporaryObject(growComp, tc)
        g.open()
        tryVerify(() => g.bodyHeight > 100, 2000)
        g.open()
        compare(Math.round(g.bodyHeight), 0)
        tryCompare(g, "running", false, 3000)
        compare(g.bodyHeight, 500)
    }
}
