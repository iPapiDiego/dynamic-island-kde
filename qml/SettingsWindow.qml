import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import org.kde.kirigami as Kirigami
import Island
import "logic.js" as L

QQC.ApplicationWindow {
    id: win

    required property var prefs
    property var calendar: null
    // ISO country of the weather place, for the automatic holiday country.
    property string placeCountry: ""
    // The AppConfig singleton; passed in so the window also loads without the C++ module (tests).
    property var appConfig: null
    // BlurSettings: KWin's blur strength. Passed in, like appConfig, so tests load without it.
    property var blur: null
    signal tourRequested()

    title: qsTr("Dynamic Island settings")
    width: 760
    height: 600
    minimumWidth: 620
    minimumHeight: 400
    // The island is a layer-shell surface, which can't parent a normal window.
    transientParent: null

    readonly property var calendarUrls: L.toList(prefs.calendar.icsUrls)
    readonly property var disabledUrls: L.toList(prefs.calendar.disabled)
    readonly property var hiddenButtons: L.toList(prefs.quickButtons.hidden)
    readonly property var lyricSourcesOff: L.toList(prefs.behaviour.lyricSourcesOff)
    readonly property var links: L.parseLinks(prefs.tools.links)
    readonly property var knownApps: L.parseKnownApps(prefs.history.known)
    readonly property var offApps: L.toList(prefs.history.off)
    readonly property var urgentApps: L.toList(prefs.fullScreen.urgent)

    function saveLinks(list) { prefs.tools.links = JSON.stringify(list) }
    function moved(list, from, to) {
        const out = list.slice()
        out.splice(to, 0, out.splice(from, 1)[0])
        return out
    }

    function toggled(list, item, on) {
        const rest = list.filter(x => x !== item)
        return on ? rest.concat([item]) : rest
    }

    property int page: 0

    // Search: matches the text of every label, switch, check box and button on the pages.
    property string query: ""
    // Filled when the query changes, not as a binding: the labels' text isn't bindable from here.
    property var results: []
    onQueryChanged: results = query.trim().length >= 2 ? searchFor(query) : []
    function searchFor(q) {
        const words = q.toLowerCase().trim().split(/\s+/)
        const out = []
        const seen = {}
        for (let i = 0; i < stack.children.length; ++i) {
            const pg = stack.children[i]
            collectText(pg, i, pg.title, words, out, seen)
        }
        return out.slice(0, 40)
    }
    function collectText(item, pageIndex, pageTitle, words, out, seen) {
        // Text fields hold what the user typed, not a setting's name.
        const editable = item.cursorPosition !== undefined
        if (!editable && typeof item.text === "string" && item.text.length > 1 && item.objectName !== "searchSkip") {
            const label = item.text.replace(/:$/, "").replace(/&/g, "")
            const hay = (label + " " + pageTitle).toLowerCase()
            const key = pageIndex + "|" + label
            if (!seen[key] && label !== pageTitle && words.every(w => hay.includes(w))) {
                seen[key] = true
                out.push({ label: label, page: pageIndex, pageTitle: pageTitle, item: item })
            }
        }
        for (let c = 0; c < item.children.length; ++c)
            collectText(item.children[c], pageIndex, pageTitle, words, out, seen)
    }
    // Opens a result's page, scrolls it into view and flashes it.
    function reveal(r) {
        query = ""
        page = r.page
        const pg = stack.children[r.page]
        Qt.callLater(() => {
            const flick = pg.contentItem
            const p = r.item.mapToItem(flick.contentItem, 0, 0)
            flick.contentY = Math.max(0, Math.min(p.y - 40, flick.contentHeight - flick.height))
            const q = r.item.mapToItem(win.contentItem, 0, 0)
            flash.x = q.x - 6
            flash.y = q.y - 4
            flash.width = r.item.width + 12
            flash.height = r.item.height + 8
            flash.target = r.item
            flashAnim.restart()
        })
    }
    readonly property var pages: [
            { label: qsTr("Look"), icon: "preferences-desktop-theme-global" },
            { label: qsTr("Behaviour"), icon: "preferences-system-windows-behavior" },
            { label: qsTr("Alerts"), icon: "preferences-desktop-notification" },
            { label: qsTr("When idle"), icon: "preferences-desktop-screensaver" },
            { label: qsTr("Calendar"), icon: "view-calendar" },
            { label: qsTr("Weather"), icon: "weather-few-clouds" },
            { label: qsTr("Quick buttons"), icon: "view-grid" },
            { label: qsTr("Quick links"), icon: "link" },
            { label: qsTr("General"), icon: "preferences-system" }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // One page per topic, so no single page turns into a long scroll.
        ColumnLayout {
            Layout.fillHeight: true
            Layout.preferredWidth: 190
            Layout.maximumWidth: 190
            spacing: 0
        Kirigami.SearchField {
            id: search
            objectName: "settingsSearch"
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            placeholderText: qsTr("Search settings")
            text: win.query
            onTextChanged: win.query = text
            Keys.onReturnPressed: if (win.results.length) win.reveal(win.results[0])
            Keys.onEscapePressed: win.query = ""
        }
        QQC.Label {
            objectName: "searchEmpty"
            visible: win.query.trim().length >= 2 && win.results.length === 0
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            text: qsTr("Nothing matches.")
            opacity: 0.7
            wrapMode: Text.WordWrap
        }
        QQC.ScrollView {
            visible: win.results.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                objectName: "searchResults"
                model: win.results
                delegate: QQC.ItemDelegate {
                    required property var modelData
                    required property int index
                    objectName: "searchResult" + index
                    width: ListView.view.width
                    contentItem: Column {
                        QQC.Label {
                            width: parent.width
                            text: modelData.label
                            elide: Text.ElideRight
                        }
                        QQC.Label {
                            width: parent.width
                            text: modelData.pageTitle
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                        }
                    }
                    onClicked: win.reveal(modelData)
                }
            }
        }
        QQC.ScrollView {
            visible: win.query.trim().length < 2
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                topMargin: Kirigami.Units.smallSpacing
                model: win.pages
                delegate: QQC.ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData.label
                    icon.name: modelData.icon
                    highlighted: win.page === index
                    onClicked: win.page = index
                }
            }
        }
        }
        Kirigami.Separator { Layout.fillHeight: true }
        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: win.page
            Page {
                title: qsTr("Look")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: lookGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: qsTr("Style:")
                        text: qsTr("Notch, joined to the top edge")
                        QQC.ButtonGroup.group: lookGroup
                        checked: win.prefs.style.look === "notch"
                        onToggled: win.prefs.style.look = "notch"
                    }
                    QQC.RadioButton {
                        text: qsTr("Pill, floating below the edge")
                        QQC.ButtonGroup.group: lookGroup
                        checked: win.prefs.style.look === "pill"
                        onToggled: win.prefs.style.look = "pill"
                    }
                    RowLayout {
                        Kirigami.FormData.label: qsTr("Accent colour:")
                        spacing: 8
                        Repeater {
                            model: ["#0a84ff", "#5e5ce6", "#bf5af2", "#ff375f", "#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#64d2ff", "#8e8e93"]
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool current: win.prefs.style.accent.toLowerCase() === modelData
                                width: 26
                                height: 26
                                radius: 13
                                color: modelData
                                border.width: current ? 3 : 0
                                border.color: Kirigami.Theme.textColor
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.prefs.style.accent = parent.modelData
                                }
                            }
                        }
                        QQC.Button {
                            text: qsTr("Custom…")
                            icon.name: "color-picker"
                            onClicked: accentDialog.open()
                        }
                    }
                    QQC.CheckBox {
                        objectName: "coverTint"
                        text: qsTr("Tint music controls with the cover's colour")
                        checked: win.prefs.style.coverTint
                        onToggled: win.prefs.style.coverTint = checked
                    }
                    QQC.ComboBox {
                        objectName: "themePicker"
                        Kirigami.FormData.label: qsTr("Colours:")
                        textRole: "label"
                        valueRole: "key"
                        model: [{ key: "dark", label: qsTr("Dark") }, { key: "light", label: qsTr("Light") }, { key: "system", label: qsTr("Follow Plasma") }]
                        currentIndex: Math.max(0, model.findIndex(m => m.key === win.prefs.style.theme))
                        onActivated: win.prefs.style.theme = currentValue
                    }
                    RowLayout {
                        Kirigami.FormData.label: qsTr("Island colour:")
                        spacing: 8
                        Repeater {
                            model: ["", "#000000", "#1c1c1e", "#0b1f33", "#1e1033", "#0f2a1d", "#2a1512", "#f2f2f7", "#fff4dc"]
                            delegate: Rectangle {
                                required property string modelData
                                required property int index
                                objectName: "islandColor" + index
                                readonly property bool current: (win.prefs.style.color || "").toLowerCase() === modelData
                                width: 26
                                height: 26
                                radius: 13
                                // The first one is the theme's own colour, shown half dark, half light.
                                color: modelData || "#000000"
                                border.width: current ? 3 : 1
                                border.color: current ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                                Rectangle {
                                    visible: parent.modelData === ""
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.rightMargin: parent.border.width
                                    width: parent.width / 2 - parent.border.width
                                    height: parent.height - 2 * parent.border.width
                                    radius: height / 2
                                    color: "#f2f2f7"
                                }
                                QQC.ToolTip.visible: swatchArea.containsMouse
                                QQC.ToolTip.text: modelData === "" ? qsTr("The theme's colour") : modelData
                                MouseArea {
                                    id: swatchArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.prefs.style.color = parent.modelData
                                }
                            }
                        }
                        QQC.Button {
                            objectName: "islandColorCustom"
                            text: qsTr("Custom…")
                            icon.name: "color-picker"
                            onClicked: islandColorDialog.open()
                        }
                    }
                    ColorDialog {
                        id: islandColorDialog
                        title: qsTr("Choose the island's colour")
                        selectedColor: win.prefs.style.color || "#000000"
                        onAccepted: win.prefs.style.color = selectedColor.toString().slice(0, 7)
                    }
                    QQC.CheckBox {
                        objectName: "panelAuto"
                        Kirigami.FormData.label: qsTr("Panel size:")
                        text: qsTr("Fit to the screen size")
                        checked: win.prefs.style.panelScale === 0
                        onToggled: win.prefs.style.panelScale = checked ? 0 : Math.round(L.panelScale(0, Screen.width, Screen.height) * 100)
                    }
                    SliderRow {
                        objectName: "panelScale"
                        enabled: win.prefs.style.panelScale > 0
                        from: 50; to: 150; suffix: "%"
                        value: win.prefs.style.panelScale > 0 ? win.prefs.style.panelScale : Math.round(L.panelScale(0, Screen.width, Screen.height) * 100)
                        onMoved: v => win.prefs.style.panelScale = v
                    }
                    SliderRow {
                        objectName: "islandOpacity"
                        Kirigami.FormData.label: qsTr("Opacity:")
                        from: 20; to: 100; suffix: "%"
                        value: L.islandOpacity(win.prefs.style.opacity, win.prefs.style.translucent)
                        onMoved: v => win.prefs.style.opacity = v
                    }
                    QQC.CheckBox {
                        objectName: "translucent"
                        text: qsTr("Blur what shows through")
                        enabled: L.islandOpacity(win.prefs.style.opacity, win.prefs.style.translucent) < 100
                        checked: win.prefs.style.translucent
                        onToggled: {
                            // Old configs have no opacity yet; keep the one they see instead of letting it follow this box.
                            if (win.prefs.style.opacity < 0)
                                win.prefs.style.opacity = L.islandOpacity(-1, win.prefs.style.translucent)
                            win.prefs.style.translucent = checked
                        }
                    }
                    SliderRow {
                        objectName: "blurStrength"
                        Kirigami.FormData.label: qsTr("Blur strength:")
                        visible: win.blur !== null
                        enabled: win.blur !== null && win.blur.effect !== "" && win.prefs.style.translucent
                        from: 1; to: 15; suffix: ""
                        value: win.blur ? win.blur.strength : 12
                        onMoved: v => win.blur.strength = v
                    }
                    QQC.Label {
                        visible: win.blur !== null
                        Layout.maximumWidth: 380
                        wrapMode: Text.WordWrap
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: win.blur && win.blur.effect === "" ? qsTr("No blur effect is running in KWin.")
                            : win.blur && win.blur.effect === "better_blur_dx" ? qsTr("KWin has one blur strength for every window, so this changes the blur everywhere (Better Blur DX's setting).")
                            : qsTr("KWin has one blur strength for every window, so this changes the blur everywhere.")
                    }
                    QQC.CheckBox {
                        objectName: "liveBars"
                        text: qsTr("Level bars follow the sound")
                        checked: win.prefs.style.liveBars
                        onToggled: win.prefs.style.liveBars = checked
                    }
                    ColorDialog {
                        id: accentDialog
                        title: qsTr("Choose an accent colour")
                        selectedColor: win.prefs.style.accent
                        onAccepted: win.prefs.style.accent = selectedColor.toString()
                    }
                    Item { Kirigami.FormData.isSection: true }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Height:")
                        from: 24; to: 48; suffix: " px"
                        value: win.prefs.shape.height
                        onMoved: v => win.prefs.shape.height = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Width when empty:")
                        from: 100; to: 320; suffix: " px"
                        value: win.prefs.shape.idleWidth
                        onMoved: v => win.prefs.shape.idleWidth = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Width with music or timer:")
                        from: 160; to: 420; suffix: " px"
                        value: win.prefs.shape.compactWidth
                        onMoved: v => win.prefs.shape.compactWidth = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Corner roundness:")
                        from: 0; to: 20; suffix: " px"
                        value: win.prefs.shape.radius
                        onMoved: v => win.prefs.shape.radius = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Curves at the top:")
                        enabled: win.prefs.style.look === "notch"
                        from: 0; to: 16; suffix: " px"
                        value: win.prefs.shape.ears
                        onMoved: v => win.prefs.shape.ears = v
                    }
                    Item { Kirigami.FormData.isSection: true }
                    QQC.CheckBox {
                        Kirigami.FormData.label: qsTr("Top of the open panel:")
                        text: qsTr("Time")
                        checked: win.prefs.panel.time
                        onToggled: win.prefs.panel.time = checked
                    }
                    QQC.CheckBox {
                        text: qsTr("Date")
                        checked: win.prefs.panel.date
                        onToggled: win.prefs.panel.date = checked
                    }
                    QQC.CheckBox {
                        objectName: "hour12"
                        Kirigami.FormData.label: qsTr("Clock:")
                        text: qsTr("12-hour (3:45 PM)")
                        checked: win.prefs.panel.hour12
                        onToggled: win.prefs.panel.hour12 = checked
                    }
                }
            }
            Page {
                title: qsTr("Behaviour")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Switch music and timer every:")
                        from: 3; to: 30; suffix: " s"
                        value: win.prefs.behaviour.cycleSeconds
                        onMoved: v => win.prefs.behaviour.cycleSeconds = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("After a swipe, hold for:")
                        from: 5; to: 60; suffix: " s"
                        value: win.prefs.behaviour.swipeHoldSeconds
                        onMoved: v => win.prefs.behaviour.swipeHoldSeconds = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Keep paused music for:")
                        from: 1; to: 60; suffix: " min"
                        value: win.prefs.behaviour.pausedMinutes
                        onMoved: v => win.prefs.behaviour.pausedMinutes = v
                    }
                    QQC.CheckBox {
                        Kirigami.FormData.label: qsTr("Headphones:")
                        text: qsTr("Pause music when headphones or Bluetooth audio disconnect")
                        checked: win.prefs.behaviour.pauseOnUnplug
                        onToggled: win.prefs.behaviour.pauseOnUnplug = checked
                    }
                    QQC.CheckBox {
                        Kirigami.FormData.label: qsTr("Missing song covers:")
                        text: qsTr("Look up on iTunes (sends the artist and title to Apple)")
                        checked: win.prefs.behaviour.coverLookup
                        onToggled: win.prefs.behaviour.coverLookup = checked
                    }
                    QQC.CheckBox {
                        objectName: "lyricsSwitch"
                        Kirigami.FormData.label: qsTr("Lyrics:")
                        text: qsTr("Show lyrics in the Music tab (sends the song to the sources below when shown)")
                        checked: win.prefs.behaviour.lyrics
                        onToggled: win.prefs.behaviour.lyrics = checked
                    }
                    QQC.CheckBox {
                        objectName: "pillLyricsSwitch"
                        text: qsTr("Show the line being sung in place of the title on the pill")
                        enabled: win.prefs.behaviour.lyrics
                        checked: win.prefs.behaviour.pillLyrics
                        onToggled: win.prefs.behaviour.pillLyrics = checked
                    }
                    QQC.CheckBox {
                        objectName: "pillClockSwitch"
                        Kirigami.FormData.label: qsTr("Pill with music:")
                        text: qsTr("Keep the time and weather (the title shows when the song changes)")
                        checked: win.prefs.behaviour.pillClock
                        onToggled: win.prefs.behaviour.pillClock = checked
                    }
                    QQC.CheckBox {
                        objectName: "compactPlayerSwitch"
                        Kirigami.FormData.label: qsTr("Player:")
                        text: qsTr("Compact player on the Home tab (one row, so it doesn't push the calendar down)")
                        checked: win.prefs.behaviour.compactPlayer
                        onToggled: win.prefs.behaviour.compactPlayer = checked
                    }
                    Repeater {
                        model: L.lyricSources
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            objectName: "lyricSource_" + modelData.key
                            Kirigami.FormData.label: index === 0 ? qsTr("Lyrics sources:") : ""
                            text: modelData.label + " (" + L.tr(modelData.note) + ")"
                            enabled: win.prefs.behaviour.lyrics
                            checked: !win.lyricSourcesOff.includes(modelData.key)
                            onToggled: win.prefs.behaviour.lyricSourcesOff = win.toggled(win.lyricSourcesOff, modelData.key, !checked)
                        }
                    }
                    QQC.ButtonGroup { id: openGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: qsTr("Open the panel:")
                        text: qsTr("On click")
                        QQC.ButtonGroup.group: openGroup
                        checked: !win.prefs.behaviour.openOnHover
                        onToggled: win.prefs.behaviour.openOnHover = false
                    }
                    QQC.RadioButton {
                        text: qsTr("When the pointer rests on it")
                        QQC.ButtonGroup.group: openGroup
                        checked: win.prefs.behaviour.openOnHover
                        onToggled: win.prefs.behaviour.openOnHover = true
                    }
                }
            }
            Page {
                title: qsTr("Alerts")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [
                            { key: "levels", label: qsTr("Volume and brightness (hides Plasma's box)") },
                            { key: "notifications", label: qsTr("Notifications (hides Plasma's popups)") },
                            { key: "privacy", label: qsTr("Microphone and camera in use") },
                            { key: "devices", label: qsTr("Bluetooth devices connecting") },
                            { key: "meetings", label: qsTr("Join button for meetings") },
                            { key: "power", label: qsTr("Charger plugged in or out") },
                            { key: "jobs", label: qsTr("Downloads and file copies") },
                            { key: "internet", label: qsTr("Internet down or back") },
                            { key: "disk", label: qsTr("Drive almost full") },
                            { key: "events", label: qsTr("Calendar events 5 minutes before") },
                            { key: "vpn", label: qsTr("VPN connecting or dropping") },
                            { key: "memory", label: qsTr("Memory almost full") },
                            { key: "heat", label: qsTr("Processor too hot") }
                        ]
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? qsTr("Show:") : ""
                            text: modelData.label
                            checked: win.prefs.show[modelData.key]
                            onToggled: win.prefs.show[modelData.key] = checked
                        }
                    }

                    // What still comes in front of a full-screen game or film.
                    Item { Kirigami.FormData.isSection: true }
                    QQC.CheckBox {
                        objectName: "fullScreen-hideNotifications"
                        Kirigami.FormData.label: qsTr("Over full-screen apps:")
                        text: qsTr("Don't show notifications (do not disturb)")
                        checked: win.prefs.fullScreen.hideNotifications
                        onToggled: win.prefs.fullScreen.hideNotifications = checked
                    }
                    QQC.Label {
                        visible: win.prefs.fullScreen.hideNotifications
                        text: qsTr("Volume and brightness still show. Notifications wait in the history.")
                        opacity: 0.7
                    }
                    Repeater {
                        model: [
                            { key: "levels", label: qsTr("Volume and brightness") },
                            { key: "jobs", label: qsTr("Downloads and file copies") },
                            { key: "privacy", label: qsTr("Microphone and camera in use") },
                            { key: "devices", label: qsTr("Bluetooth devices connecting") },
                            { key: "power", label: qsTr("Charger plugged in or out") },
                            { key: "allNotifications", label: qsTr("Show all notifications") }
                        ]
                        delegate: QQC.CheckBox {
                            required property var modelData
                            objectName: "fullScreen-" + modelData.key
                            enabled: modelData.key === "levels" || !win.prefs.fullScreen.hideNotifications
                            text: modelData.label
                            checked: win.prefs.fullScreen[modelData.key]
                            onToggled: win.prefs.fullScreen[modelData.key] = checked
                        }
                    }
                    ColumnLayout {
                        Kirigami.FormData.label: qsTr("Urgent apps:")
                        spacing: 0
                        QQC.Label {
                            visible: win.knownApps.length === 0
                            text: qsTr("Apps show up here once they send a notification.")
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.knownApps
                            delegate: RowLayout {
                                id: urgent
                                required property var modelData
                                QQC.CheckBox {
                                    id: urgentBox
                                    objectName: "urgentApp-" + urgent.modelData.key
                                    enabled: !win.prefs.fullScreen.allNotifications && !win.prefs.fullScreen.hideNotifications
                                    checked: win.urgentApps.includes(urgent.modelData.key)
                                    onToggled: win.prefs.fullScreen.urgent = win.toggled(win.urgentApps, urgent.modelData.key, checked)
                                }
                                Kirigami.Icon {
                                    enabled: urgentBox.enabled
                                    implicitWidth: Kirigami.Units.iconSizes.small
                                    implicitHeight: Kirigami.Units.iconSizes.small
                                    source: urgent.modelData.icon || "preferences-desktop-notification"
                                    fallback: "preferences-desktop-notification"
                                }
                                QQC.Label {
                                    enabled: urgentBox.enabled
                                    text: urgent.modelData.name
                                }
                            }
                        }
                    }

                    Item { Kirigami.FormData.isSection: true }
                    QQC.CheckBox {
                        objectName: "historySave"
                        Kirigami.FormData.label: qsTr("History:")
                        text: qsTr("Save notifications")
                        checked: win.prefs.history.save
                        onToggled: win.prefs.history.save = checked
                    }
                    QQC.ComboBox {
                        objectName: "historyDays"
                        Kirigami.FormData.label: qsTr("Keep them for:")
                        enabled: win.prefs.history.save
                        textRole: "label"
                        valueRole: "days"
                        readonly property var choices: [
                            { days: 1, label: qsTr("1 day") },
                            { days: 7, label: qsTr("7 days") },
                            { days: 30, label: qsTr("30 days") }
                        ]
                        model: choices
                        // indexOfValue() gives -1 before the model loads, so the index is found by hand.
                        currentIndex: Math.max(0, choices.findIndex(c => c.days === win.prefs.history.days))
                        onActivated: win.prefs.history.days = currentValue
                    }
                    // Switching a kind or an app off only stops new ones; what is saved stays.
                    Repeater {
                        model: [
                            { key: "system", label: qsTr("System") },
                            { key: "apps", label: qsTr("Apps") },
                            { key: "others", label: qsTr("Others") }
                        ]
                        delegate: ColumnLayout {
                            id: kind
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? qsTr("Save from:") : ""
                            spacing: 0
                            QQC.CheckBox {
                                objectName: "historyKind-" + kind.modelData.key
                                text: kind.modelData.label
                                enabled: win.prefs.history.save
                                checked: win.prefs.history[kind.modelData.key]
                                onToggled: win.prefs.history[kind.modelData.key] = checked
                            }
                            Repeater {
                                model: win.knownApps.filter(a => a.kind === kind.modelData.key)
                                delegate: RowLayout {
                                    id: app
                                    required property var modelData
                                    Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                                    QQC.CheckBox {
                                        id: appBox
                                        objectName: "historyApp-" + app.modelData.key
                                        enabled: win.prefs.history.save && win.prefs.history[kind.modelData.key]
                                        checked: !win.offApps.includes(app.modelData.key)
                                        onToggled: win.prefs.history.off = win.toggled(win.offApps, app.modelData.key, !checked)
                                    }
                                    Kirigami.Icon {
                                        enabled: appBox.enabled
                                        implicitWidth: Kirigami.Units.iconSizes.small
                                        implicitHeight: Kirigami.Units.iconSizes.small
                                        source: app.modelData.icon || "preferences-desktop-notification"
                                        fallback: "preferences-desktop-notification"
                                    }
                                    QQC.Label {
                                        enabled: appBox.enabled
                                        text: app.modelData.name
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Page {
                title: qsTr("When idle")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: idleGroup }
                    Repeater {
                        model: [
                            { key: "glances", label: qsTr("Glances") },
                            { key: "animation", label: qsTr("My animation") },
                            { key: "nothing", label: qsTr("Nothing") }
                        ]
                        delegate: QQC.RadioButton {
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? qsTr("Show:") : ""
                            text: modelData.label
                            QQC.ButtonGroup.group: idleGroup
                            checked: win.prefs.idle.mode === modelData.key
                            onToggled: win.prefs.idle.mode = modelData.key
                        }
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        Kirigami.FormData.label: qsTr("Glances:")
                        text: qsTr("Events starting in 30 minutes or less")
                        checked: win.prefs.idle.events
                        onToggled: win.prefs.idle.events = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: qsTr("Battery (warns at 15% or less)")
                        checked: win.prefs.idle.battery
                        onToggled: win.prefs.idle.battery = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: qsTr("Time")
                        checked: win.prefs.idle.time
                        onToggled: win.prefs.idle.time = checked
                    }
                    // Also the time the music pill keeps in its middle.
                    SliderRow {
                        objectName: "timeSize"
                        visible: win.prefs.idle.mode === "glances" && win.prefs.idle.time
                        Kirigami.FormData.label: qsTr("Time size:")
                        from: 70; to: 160; suffix: "%"
                        value: win.prefs.style.timeSize
                        onMoved: v => win.prefs.style.timeSize = v
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: qsTr("Weather")
                        checked: win.prefs.idle.weather
                        onToggled: win.prefs.idle.weather = checked
                    }
                    SliderRow {
                        objectName: "weatherSize"
                        visible: win.prefs.idle.mode === "glances" && win.prefs.idle.weather
                        Kirigami.FormData.label: qsTr("Weather size:")
                        from: 70; to: 160; suffix: "%"
                        value: win.prefs.style.weatherSize
                        onMoved: v => win.prefs.style.weatherSize = v
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: qsTr("Pending system updates")
                        checked: win.prefs.idle.updates
                        onToggled: win.prefs.idle.updates = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: qsTr("Next task from the To-Do list")
                        checked: win.prefs.idle.todo
                        onToggled: win.prefs.idle.todo = checked
                    }
                    QQC.ComboBox {
                        id: artPicker
                        visible: win.prefs.idle.mode === "animation"
                        Kirigami.FormData.label: qsTr("Animation:")
                        readonly property string current: win.prefs.idle.animation || "builtin:aurora"
                        textRole: "label"
                        valueRole: "key"
                        model: [
                            { key: "builtin:aurora", label: qsTr("Aurora") },
                            { key: "builtin:wave", label: qsTr("Wave") },
                            { key: "builtin:fireflies", label: qsTr("Fireflies") },
                            { key: "builtin:cat", label: qsTr("Cat") },
                            { key: "file", label: qsTr("My own GIF or WebP…") }
                        ]
                        currentIndex: current.startsWith("builtin:") ? Math.max(0, indexOfValue(current)) : 4
                        onActivated: {
                            if (currentValue === "file")
                                animationDialog.open()
                            else
                                win.prefs.idle.animation = currentValue
                        }
                    }
                    RowLayout {
                        visible: win.prefs.idle.mode === "animation" && !artPicker.current.startsWith("builtin:")
                        Kirigami.FormData.label: qsTr("File:")
                        QQC.Label {
                            Layout.maximumWidth: 200
                            elide: Text.ElideMiddle
                            text: decodeURIComponent(artPicker.current.split("/").pop())
                        }
                        QQC.Button {
                            text: qsTr("Change…")
                            icon.name: "document-open"
                            onClicked: animationDialog.open()
                        }
                    }
                    QQC.Label {
                        visible: win.prefs.idle.mode === "animation"
                        text: qsTr("Point at the island to see it play.")
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "animation"
                        text: qsTr("Only play when the pointer is on the island")
                        checked: win.prefs.idle.animateOnHoverOnly
                        onToggled: win.prefs.idle.animateOnHoverOnly = checked
                    }
                    FileDialog {
                        id: animationDialog
                        title: qsTr("Choose an animation")
                        nameFilters: [qsTr("Animations (*.gif *.webp)")]
                        onAccepted: win.prefs.idle.animation = selectedFile.toString()
                        onRejected: artPicker.currentIndex = artPicker.current.startsWith("builtin:") ? artPicker.indexOfValue(artPicker.current) : 4
                    }
                }
            }
            Page {
                title: qsTr("Calendar")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ComboBox {
                        objectName: "holidayCountry"
                        Kirigami.FormData.label: qsTr("Holidays and festivals:")
                        textRole: "label"
                        valueRole: "key"
                        readonly property string autoKey: L.holidayCountry("auto", Qt.locale().name, win.placeCountry)
                        model: [{ key: "auto", label: autoKey ? qsTr("Automatic (%1)").arg(L.holidayLabel(autoKey)) : qsTr("Automatic") }, { key: "", label: qsTr("None") }]
                               .concat(L.HOLIDAY_COUNTRIES.map(c => ({ key: c.key, label: L.holidayLabel(c.key) })))
                        currentIndex: Math.max(0, model.findIndex(m => m.key === win.prefs.calendar.holidays))
                        onActivated: win.prefs.calendar.holidays = currentValue
                    }
                    QQC.CheckBox {
                        objectName: "observances"
                        text: qsTr("Include festivals and religious days, not only public holidays")
                        enabled: L.holidayCountry(win.prefs.calendar.holidays, Qt.locale().name, win.placeCountry) !== ""
                        checked: win.prefs.calendar.observances
                        onToggled: win.prefs.calendar.observances = checked
                    }
                    SliderRow {
                        Kirigami.FormData.label: qsTr("Check for changes every:")
                        from: 5; to: 120; suffix: " min"
                        value: win.prefs.calendar.refreshMinutes
                        onMoved: v => win.prefs.calendar.refreshMinutes = v
                    }
                    // One child for the whole list: rows added later would otherwise land at the end of the form.
                    ColumnLayout {
                        Kirigami.FormData.label: qsTr("Calendars:")
                        Kirigami.FormData.labelAlignment: Qt.AlignTop
                        QQC.Label {
                            visible: win.calendarUrls.length === 0
                            text: qsTr("None yet")
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.calendarUrls
                            delegate: RowLayout {
                                required property string modelData
                                QQC.Switch {
                                    text: L.calendarLabel(modelData)
                                    checked: !win.disabledUrls.includes(modelData)
                                    onToggled: win.prefs.calendar.disabled = win.toggled(win.disabledUrls, modelData, !checked)
                                }
                                QQC.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    text: qsTr("Remove")
                                    display: QQC.AbstractButton.IconOnly
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: {
                                        win.prefs.calendar.icsUrls = win.calendarUrls.filter(u => u !== modelData)
                                        win.prefs.calendar.disabled = win.disabledUrls.filter(u => u !== modelData)
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Kirigami.FormData.label: qsTr("Add a calendar:")
                        QQC.TextField {
                            id: newUrl
                            Layout.preferredWidth: 240
                            // It's a secret link, so keep it off the screen.
                            echoMode: TextInput.Password
                            placeholderText: qsTr("Secret address in iCal format")
                            onAccepted: addButton.clicked()
                        }
                        QQC.Button {
                            id: addButton
                            text: qsTr("Add")
                            enabled: /^https?:\/\//.test(newUrl.text.trim()) && !win.calendarUrls.includes(newUrl.text.trim())
                            onClicked: {
                                win.prefs.calendar.icsUrls = win.calendarUrls.concat([newUrl.text.trim()])
                                newUrl.clear()
                            }
                        }
                    }
                    QQC.Label {
                        text: qsTr("Google Calendar → Settings → your calendar → Integrate calendar → Secret address in iCal format.")
                        wrapMode: Text.Wrap
                        Layout.maximumWidth: 300
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                    RowLayout {
                        visible: win.calendar !== null && win.calendarUrls.length > 0
                        QQC.Button {
                            text: qsTr("Refresh now")
                            icon.name: "view-refresh"
                            onClicked: win.calendar.refresh()
                        }
                        QQC.Label {
                            opacity: 0.7
                            text: !win.calendar || !win.calendar.loaded ? ""
                                : win.calendar.ok ? qsTr("Updated %1").arg(L.clockTime(win.calendar.lastSuccess, win.prefs.panel.hour12))
                                : qsTr("Couldn't reach the calendar")
                        }
                    }
                }
            }
            Page {
                title: qsTr("Weather")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: placeGroup }
                    QQC.RadioButton {
                        id: autoPlace
                        Kirigami.FormData.label: qsTr("Location:")
                        text: qsTr("Find automatically")
                        QQC.ButtonGroup.group: placeGroup
                        checked: win.prefs.weather.city === ""
                        onToggled: win.prefs.weather.city = ""
                    }
                    QQC.RadioButton {
                        id: manualPlace
                        text: win.prefs.weather.city !== "" ? qsTr("Use %1").arg(win.prefs.weather.city) : qsTr("Use a city I choose")
                        QQC.ButtonGroup.group: placeGroup
                        checked: win.prefs.weather.city !== ""
                    }
                    RowLayout {
                        visible: manualPlace.checked
                        QQC.TextField {
                            id: cityField
                            Layout.preferredWidth: 200
                            placeholderText: qsTr("City name")
                            onAccepted: findButton.clicked()
                        }
                        QQC.Button {
                            id: findButton
                            text: qsTr("Find")
                            enabled: cityField.text.trim() !== ""
                            onClicked: win.findCity(cityField.text.trim())
                        }
                    }
                    QQC.Label {
                        id: cityStatus
                        visible: manualPlace.checked && text !== ""
                        opacity: 0.7
                    }
                    QQC.ButtonGroup { id: unitGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: qsTr("Temperature:")
                        text: qsTr("Celsius (°C)")
                        QQC.ButtonGroup.group: unitGroup
                        checked: !win.prefs.weather.fahrenheit
                        onToggled: win.prefs.weather.fahrenheit = false
                    }
                    QQC.RadioButton {
                        text: qsTr("Fahrenheit (°F)")
                        QQC.ButtonGroup.group: unitGroup
                        checked: win.prefs.weather.fahrenheit
                        onToggled: win.prefs.weather.fahrenheit = true
                    }
                }
            }
            Page {
                title: qsTr("Quick buttons")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [
                            { key: "battery", label: qsTr("Battery") },
                            { key: "volume", label: qsTr("Volume") },
                            { key: "wifi", label: "Wi-Fi" },
                            { key: "bluetooth", label: "Bluetooth" },
                            { key: "dnd", label: qsTr("Do not disturb") },
                            { key: "awake", label: qsTr("Keep screen awake") },
                            { key: "screenshot", label: qsTr("Screenshot") },
                            { key: "lock", label: qsTr("Lock screen") }
                        ]
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? qsTr("Show:") : ""
                            text: modelData.label
                            checked: !win.hiddenButtons.includes(modelData.key)
                            onToggled: win.prefs.quickButtons.hidden = win.toggled(win.hiddenButtons, modelData.key, !checked)
                        }
                    }
                }
            }
            Page {
                title: qsTr("Quick links")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    // One child for the whole list: rows added later would otherwise land at the end of the form.
                    ColumnLayout {
                        Kirigami.FormData.label: qsTr("Links:")
                        Kirigami.FormData.labelAlignment: Qt.AlignTop
                        QQC.Label {
                            visible: win.links.length === 0
                            text: qsTr("None yet")
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.links
                            delegate: RowLayout {
                                required property var modelData
                                required property int index
                                QQC.Label {
                                    Layout.preferredWidth: 220
                                    elide: Text.ElideRight
                                    text: (modelData.name || L.linkName(modelData.url)) + "  ·  " + L.linkName(modelData.url)
                                }
                                QQC.ToolButton {
                                    icon.name: "go-up"
                                    text: qsTr("Move up")
                                    display: QQC.AbstractButton.IconOnly
                                    enabled: index > 0
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: win.saveLinks(win.moved(win.links, index, index - 1))
                                }
                                QQC.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    text: qsTr("Remove")
                                    display: QQC.AbstractButton.IconOnly
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: win.saveLinks(win.links.filter((_, i) => i !== index))
                                }
                            }
                        }
                    }
                    QQC.TextField {
                        id: linkAddress
                        Kirigami.FormData.label: qsTr("Add a link:")
                        Layout.preferredWidth: 280
                        placeholderText: qsTr("Site or folder, e.g. ~/Documents")
                        onAccepted: addLink.clicked()
                    }
                    RowLayout {
                        QQC.TextField {
                            id: linkName
                            Layout.preferredWidth: 200
                            placeholderText: qsTr("Name (optional)")
                            onAccepted: addLink.clicked()
                        }
                        QQC.Button {
                            id: addLink
                            text: qsTr("Add")
                            icon.name: "list-add"
                            enabled: linkAddress.text.trim() !== ""
                            onClicked: {
                                const url = L.linkUrl(linkAddress.text, StandardPaths.writableLocation(StandardPaths.HomeLocation).toString())
                                win.saveLinks(win.links.concat([{ name: linkName.text.trim(), url: url }]))
                                linkAddress.clear()
                                linkName.clear()
                            }
                        }
                    }
                    QQC.Label {
                        text: qsTr("They open from the island: ⋯ → Quick links.")
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
            Page {
                title: qsTr("General")
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.Switch {
                        Kirigami.FormData.label: qsTr("Start at login:")
                        enabled: win.appConfig !== null
                        checked: win.appConfig ? win.appConfig.autostart : false
                        onToggled: if (win.appConfig) win.appConfig.autostart = checked
                    }
                    QQC.Button {
                        objectName: "tourAgain"
                        Kirigami.FormData.label: qsTr("Getting started:")
                        text: qsTr("Show the tour again")
                        icon.name: "help-hint"
                        onClicked: win.tourRequested()
                    }
                    QQC.Button {
                        text: qsTr("Reset to defaults")
                        icon.name: "edit-reset"
                        onClicked: win.prefs.reset()
                    }
                    QQC.Label {
                        text: qsTr("Your calendars and animation file are kept.")
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
        }
    }

    function findCity(name) {
        cityStatus.text = qsTr("Looking…")
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            let hit = null
            try {
                const results = JSON.parse(xhr.responseText).results
                hit = results && results.length ? results[0] : null
            } catch (e) {}
            if (xhr.status !== 200 || !hit) {
                cityStatus.text = xhr.status === 200 ? qsTr("No city found with that name") : qsTr("Couldn't search right now")
                return
            }
            win.prefs.weather.latitude = hit.latitude
            win.prefs.weather.longitude = hit.longitude
            win.prefs.weather.country = hit.country_code || ""
            win.prefs.weather.city = hit.name
            cityStatus.text = qsTr("Using %1").arg(hit.name + (hit.country ? ", " + hit.country : ""))
            cityField.clear()
        }
        xhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=1&language=" + L.uiLanguage() + "&name=" + encodeURIComponent(name))
        xhr.send()
    }

    // The setting a search result led to, flashed for a moment.
    Rectangle {
        id: flash
        property var target: null
        parent: win.contentItem
        z: 100
        radius: 6
        color: "transparent"
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
        opacity: 0
        SequentialAnimation {
            id: flashAnim
            NumberAnimation { target: flash; property: "opacity"; to: 1; duration: 120 }
            PauseAnimation { duration: 900 }
            NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 400 }
        }
    }

    component Page: QQC.ScrollView {
        id: pageView
        property string title
        default property alias content: column.data
        contentWidth: availableWidth
        ColumnLayout {
            id: column
            width: pageView.availableWidth
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Heading {
                Layout.topMargin: Kirigami.Units.largeSpacing * 2
                Layout.leftMargin: Kirigami.Units.largeSpacing * 3
                text: pageView.title
                level: 2
            }
        }
    }

    component SliderRow: RowLayout {
        id: row
        property int from
        property int to
        property int value
        property string suffix
        signal moved(int v)
        QQC.Slider {
            Layout.preferredWidth: 200
            from: row.from
            to: row.to
            stepSize: 1
            value: row.value
            onMoved: row.moved(Math.round(value))
        }
        QQC.Label {
            text: row.value + row.suffix
            Layout.minimumWidth: 60
        }
    }
}
