import QtQuick
import QtTest
import "../qml"
import "../qml/logic.js" as L

// The parts split out of Island.qml, each on its own with a stand-in for the island.
Item {
    id: stage
    width: 600
    height: 300

    Component {
        id: barsComp
        Bars {}
    }
    Component {
        id: coverComp
        CoverArt { width: 120; height: 120 }
    }
    Component {
        id: flyerIslandFake
        Item {
            width: 330
            height: 60
            property var size: ({ w: 330, h: 60 })
            property var player: ({ iconName: "" })
            property string artUrl: "file:///nonexistent-cover.png"
        }
    }
    Component {
        id: flyerComp
        CoverFlyer {}
    }
    Component {
        id: lazyComp
        LazyWindow {
            sourceComponent: Window {
                property int page: 0
                width: 100
                height: 100
            }
        }
    }
    Component {
        id: idleArtComp
        IdleArt { width: 180; height: 32 }
    }

    Component {
        id: slideComp
        Slide { width: 200; height: 40 }
    }

    // Just what the parts read from the island.
    Component {
        id: islandFake
        Item {
            id: fake
            width: 330
            height: 60
            property string mode: "peek"
            property var player: ({ position: 50000000, length: 200000000, canSeek: true })
            property real livePosition: player.position
            property bool coverTinted: false
            property color coverTint: "transparent"
            property int tourStep: 0
            property var menuRows: L.pillMenu({ dnd: false, hidden: false })
            property var picked: []
            property int nextCalls: 0
            property int skipCalls: 0
            function pickMenu(key, minutes) { picked.push(key + (minutes ? ":" + minutes : "")) }
            function nextTourStep() { nextCalls++ }
            function skipTour() { skipCalls++ }
        }
    }
    Component {
        id: seekComp
        PeekSeekBar { width: 300; height: 10 }
    }
    Component {
        id: tourComp
        TourCard {}
    }
    Component {
        id: menuComp
        PillMenu {}
    }

    TestCase {
        name: "Components"
        when: windowShown

        function test_slide_shows_and_hides() {
            const s = createTemporaryObject(slideComp, stage, { shown: false })
            compare(s.visible, false)
            s.shown = true
            tryCompare(s, "opacity", 1)
            verify(s.visible)
            s.shown = false
            tryCompare(s, "visible", false)
        }

        function test_seek_bar_on_its_own() {
            const isl = createTemporaryObject(islandFake, stage)
            const bar = createTemporaryObject(seekComp, stage, { island: isl, y: 100 })
            compare(bar.fraction, 0.25)
            const area = findChild(bar, "peekSeekArea")
            mouseClick(area, Math.round(area.width * 0.75), area.height / 2)
            verify(Math.abs(bar.island.player.position - 150000000) < 1000000)
        }

        function test_tour_card_on_its_own() {
            const isl = createTemporaryObject(islandFake, stage)
            isl.mode = "tour"
            const card = createTemporaryObject(tourComp, isl, { island: isl })
            compare(findChild(card, "tourTitle").text, L.TOUR[0].title)
            mouseClick(findChild(card, "tourNext"))
            compare(isl.nextCalls, 1)
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
            mouseClick(findChild(card, "tourSkip"))
            compare(isl.skipCalls, 1)
        }

        function test_menu_on_its_own() {
            const isl = createTemporaryObject(islandFake, stage)
            isl.mode = "menu"
            isl.width = 290
            isl.height = 16 + 4 * 36
            const menu = createTemporaryObject(menuComp, isl, { island: isl })
            tryVerify(() => findChild(menu, "menu-settings") !== null)
            mouseClick(findChild(menu, "menu-settings"))
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
            mouseClick(findChild(menu, "menu-timer-25"))
            compare(isl.picked, ["settings", "timers:25"])
        }
    }

    TestCase {
        name: "Lighter"
        when: windowShown

        function test_hidden_bars_do_not_animate() {
            const bars = createTemporaryObject(barsComp, stage, { running: true, visible: false })
            const bar = findChild(bars, "bar1")
            wait(300)
            compare(bar.height, 3)
            bars.visible = true
            tryVerify(() => bar.height > 3)
        }

        function test_cover_is_decoded_sharp_enough_for_scaled_screens() {
            const art = createTemporaryObject(coverComp, stage)
            compare(findChild(art, "coverImage").sourceSize.width, 256)
        }

        function test_idle_flyer_loads_no_cover() {
            const fake = createTemporaryObject(flyerIslandFake, stage)
            const flyer = createTemporaryObject(flyerComp, stage, { island: fake })
            const art = findChild(flyer, "flyerArt")
            compare(String(art.source), "")
            flyer.visible = true
            compare(String(art.source), fake.artUrl)
        }

        function test_window_exists_only_while_open() {
            const lazy = createTemporaryObject(lazyComp, stage)
            compare(lazy.item, null)
            lazy.open()
            verify(lazy.item !== null)
            tryCompare(lazy.item, "visible", true)
            lazy.item.page = 3
            lazy.close()
            tryCompare(lazy, "item", null)
            // Reopens where it was left.
            lazy.open()
            compare(lazy.item.page, 3)
            // Closed and opened again before it was torn down: it stays.
            lazy.close()
            lazy.open()
            wait(100)
            verify(lazy.item !== null && lazy.item.visible)
        }

        function test_pixel_cat_is_built_only_when_chosen() {
            const art = createTemporaryObject(idleArtComp, stage, { name: "aurora" })
            compare(findChild(art, "pixelCat"), null)
            art.name = "cat"
            verify(findChild(art, "pixelCat") !== null)
            // Kept from then on, so the cat stays where it was.
            const cat = findChild(art, "pixelCat")
            art.name = ""
            art.name = "cat"
            compare(findChild(art, "pixelCat"), cat)
        }
    }
}
