import QtQuick
import QtCore
import QtTest
// Run from the staged copy in build/menu-test, where logic.js sits beside ui/ as it does installed.
import "ui"

TestCase {
    id: tc
    name: "IslaStyle"

    Component { id: styleComp; IslaStyle {} }
    Component {
        id: writerComp
        Settings { category: "style" }
    }

    property int files: 0
    function newFile() {
        return StandardPaths.writableLocation(StandardPaths.TempLocation) + "/isla-style-" + Date.now() + "-" + (++files) + ".conf"
    }
    // What the island's own settings window saves.
    function save(file, values) {
        const w = writerComp.createObject(tc, { location: file })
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
