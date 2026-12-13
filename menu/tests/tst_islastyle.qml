import QtQuick
import QtCore
import QtTest
// Run from the staged copy in build/menu-test, where logic.js sits beside ui/ as it does installed.
import "ui"
import "code/logic.js" as L

TestCase {
    id: tc
    name: "IslaStyle"

    Component { id: styleComp; IslaStyle {} }
    Component {
        id: writerComp
        Settings {}
    }

    property int files: 0
    function newFile() {
        return StandardPaths.writableLocation(StandardPaths.TempLocation) + "/isla-style-" + Date.now() + "-" + (++files) + ".conf"
    }
    // What the island's own settings window saves.
    function save(file, values, category) {
        const w = writerComp.createObject(tc, { location: file, category: category || "style" })
        for (const key in values)
            w.setValue(key, values[key])
        w.sync()
        w.destroy()
    }
    function make(file) {
        const s = createTemporaryObject(styleComp, tc, { file: file })
        s.reload()
        return s
    }

    function test_without_the_island_it_is_dark() {
        const s = make(newFile())
        verify(!s.light)
        verify(Qt.colorEqual(s.colors.window, "#000000"))
        verify(Qt.colorEqual(s.colors.windowText, "#ffffff"))
        verify(Qt.colorEqual(s.accent, "#0a84ff"))
    }

    function test_follows_the_islands_theme_and_accent() {
        const file = newFile()
        save(file, { theme: "light", color: "", accent: "#ff9500" })
        const s = make(file)
        verify(s.light)
        verify(Qt.colorEqual(s.colors.window, "#f2f2f7"))
        verify(Qt.colorEqual(s.colors.windowText, "#1c1c1e"))
        verify(Qt.colorEqual(s.accent, "#ff9500"))
    }

    function test_custom_colour_wins_over_the_theme() {
        const file = newFile()
        save(file, { theme: "light", color: "#203040", accent: "#0a84ff" })
        const s = make(file)
        verify(Qt.colorEqual(s.colors.window, "#203040"))
        verify(Qt.colorEqual(s.colors.windowText, "#ffffff"))
    }

    // Each time the menu opens, so a change made in the island's settings shows without restarting.
    function test_reload_picks_up_a_change() {
        const file = newFile()
        save(file, { theme: "dark", color: "", accent: "#0a84ff" })
        const s = make(file)
        save(file, { accent: "#34c759" })
        s.reload()
        verify(Qt.colorEqual(s.accent, "#34c759"))
    }

    // The file is the island's, with the user's calendar links in it: the menu only ever reads it.
    function content(file) {
        const request = new XMLHttpRequest()
        request.open("GET", file, false)
        request.send()
        return request.responseText
    }
    function test_reading_never_writes_data() {
        return [
            { tag: "full file", values: { theme: "light", color: "#203040", accent: "#ff9500" } },
            { tag: "partial file", values: { accent: "#ff9500" } },
            { tag: "no file", values: null },
        ]
    }
    function test_reading_never_writes(data) {
        const file = newFile()
        if (data.values)
            save(file, data.values)
        const before = content(file)
        compare(before !== "", data.values !== null)
        const s = make(file)
        s.reload()
        s.destroy()
        wait(700) // Settings saves lazily
        compare(content(file), before)
    }

    // As see-through as the island, by its own rule, with no floor of the menu's own.
    function test_opacity_and_blur_like_the_island_data() {
        return [
            { tag: "user's", values: { opacity: 20, translucent: true }, fill: 0.20, blur: true },
            { tag: "see-through, unset", values: { opacity: -1, translucent: true }, fill: 0.78, blur: true },
            { tag: "solid, unset", values: { translucent: false }, fill: 1, blur: false },
            { tag: "below the minimum", values: { opacity: 5, translucent: true }, fill: 0.20, blur: true },
            { tag: "see-through without blur", values: { opacity: 50, translucent: false }, fill: 0.50, blur: false },
            { tag: "blur, opaque", values: { opacity: 100, translucent: true }, fill: 1, blur: false },
        ]
    }
    function test_opacity_and_blur_like_the_island(data) {
        const file = newFile()
        save(file, data.values)
        const s = make(file)
        fuzzyCompare(s.fillOpacity, data.fill, 0.001)
        compare(s.blur, data.blur)
        // Raised surfaces are washes over it when see-through, as in the island.
        compare(Qt.color(s.colors.button).a < 1, data.fill < 0.999)
    }

    // All four corners round, whatever the island's look: a notch's ears end in points against the
    // panel, which the user didn't want on the menu. The radius and the gap are the island's pill's.
    function test_always_a_floating_rounded_box_data() {
        return [
            { tag: "notch island", values: { look: "notch" }, shape: { ears: 12 }, radius: L.panelRadius },
            { tag: "pill island", values: { look: "pill" }, shape: { ears: 12, height: 34 }, radius: L.panelRadius },
            // Island.qml: a pill on a very tall bar takes half its height.
            { tag: "tall bar", values: { look: "notch" }, shape: { height: 80 }, radius: 40 },
            { tag: "unset", values: {}, shape: {}, radius: 30 },
        ]
    }
    function test_always_a_floating_rounded_box(data) {
        const file = newFile()
        save(file, data.values)
        save(file, data.shape, "shape")
        const s = make(file)
        compare(s.pill, true)
        compare(s.ears, 0)
        compare(s.gap, L.pillGap)
        compare(s.radius, data.radius)
    }

    function test_faint_edge_on_light_looks_only() {
        const file = newFile()
        save(file, { theme: "dark" })
        const s = make(file)
        verify(!s.lightLook)
        save(file, { theme: "light" })
        s.reload()
        verify(s.lightLook)
        // A pale colour of the user's own counts as light, whatever the theme says.
        save(file, { theme: "dark", color: "#f0e8d8" })
        s.reload()
        verify(s.lightLook)
    }

    function test_text_on_the_accent_stays_readable() {
        const file = newFile()
        save(file, { accent: "#0a84ff" })
        const s = make(file)
        verify(Qt.colorEqual(s.accentText, "#ffffff"))
        save(file, { accent: "#ffd60a" })
        s.reload()
        verify(Qt.colorEqual(s.accentText, "#000000"))
    }
}
