.pragma library

// Strings kept in the arrays below are marked with QT_TR_NOOP and translated through this: qsTr
// finds them only when it runs from this file.
function tr(text) {
    return qsTr(text)
}

// The language of names asked from outside services: the island itself speaks Spanish or English.
function uiLanguage(localeName) {
    return String(localeName || Qt.locale().name).startsWith("es") ? "es" : "en"
}

// A number with `digits` decimals and the locale's decimal mark.
function decimal(value, digits) {
    return value.toFixed(digits).replace(".", Qt.locale().decimalPoint)
}

// Same values as PlaybackStatus.Status in org.kde.plasma.private.mpris.
var Status = { Unknown: 0, Stopped: 1, Playing: 2, Paused: 3 }

// Quick links are kept as JSON text in the config; a bad value means no links.
function parseLinks(json) {
    try {
        const list = JSON.parse(json || "[]")
        return Array.isArray(list) ? list.filter(l => l && l.url) : []
    } catch (e) {
        return []
    }
}

// What the user typed into an address: a folder path, ~/path, or a site with or without https://.
function linkUrl(input, homeUrl) {
    const s = String(input).trim()
    if (s.startsWith("~/"))
        return homeUrl.replace(/\/$/, "") + s.substring(1)
    if (s.startsWith("/"))
        return "file://" + s
    return /^[a-z][a-z0-9+.-]*:/i.test(s) ? s : "https://" + s
}

// A short name for a link nobody named: the folder's name or the site without www.
function linkName(url) {
    if (url.startsWith("file://"))
        return decodeURIComponent(url.replace(/\/$/, "").split("/").pop()) || "/"
    const host = url.replace(/^[a-z][a-z0-9+.-]*:\/\//i, "").split(/[/?#]/)[0]
    return host.replace(/^www\./, "")
}

// Newest first, no repeats.
function pushColor(list, hex, max) {
    return [hex].concat(list.filter(c => c !== hex)).slice(0, max || 12)
}

function colorFormats(hex) {
    const n = parseInt(hex.substring(1), 16)
    const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255
    const max = Math.max(r, g, b) / 255, min = Math.min(r, g, b) / 255
    const l = (max + min) / 2
    const d = max - min
    let h = 0
    if (d > 0) {
        const rr = r / 255, gg = g / 255, bb = b / 255
        h = max === rr ? ((gg - bb) / d) % 6 : max === gg ? (bb - rr) / d + 2 : (rr - gg) / d + 4
        h = Math.round(h * 60 + 360) % 360
    }
    const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1))
    return {
        hex: hex.toUpperCase(),
        rgb: "rgb(" + r + ", " + g + ", " + b + ")",
        hsl: "hsl(" + h + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)"
    }
}

// MPRIS LoopStatus / ShuffleStatus as Plasma's model numbers them.
var Loop = { Unknown: 0, None: 1, Playlist: 2, Track: 3 }
var Shuffle = { Unknown: 0, Off: 1, On: 2 }

// Repeat button cycles off → all → one, like most players.
function nextLoop(status) {
    return status === Loop.None ? Loop.Playlist : status === Loop.Playlist ? Loop.Track : Loop.None
}

var PAUSE_TIMEOUT_MS = 300000

// The players to choose between in the Music tab. Plasma's list repeats the active player (its
// "multiplexer" row comes first, with the same name) and may hold playerctld, which mirrors
// another player; each real player is kept once, as its own (last) row.
function distinctPlayers(players) {
    const byName = new Map()
    for (const p of players || []) {
        const name = p.objectName || p.identity || ""
        if (!name || name === "playerctld" || name.indexOf("playerctld.") === 0)
            continue
        byName.set(name, p)
    }
    return Array.from(byName.values())
}

// The cover to show for the current song. Browsers (Plasma's browser integration) often send a
// skipped-to song with no cover, and can take a cover away again moments after sending it, so a
// cover is kept until the song changes. A new song never inherits the previous song's cover.
// held: { key, url } from the last call; now: { key, url } as the player reports it.
function heldArt(held, now) {
    if (now.url)
        return { key: now.key, url: now.url }
    if (held && held.key === now.key)
        return held
    return { key: now.key, url: "" }
}

// Words without punctuation, so "Dancin’" and "Dancin'" compare equal. Letters of any script stay;
// QML's JavaScript has no \p{L}, so punctuation is named by range: ASCII, Latin-1, General and CJK punctuation.
function coverWords(s) {
    return String(s || "").toLowerCase()
        .replace(/['\u2018\u2019\u02bc]/g, "")
        .replace(/[\u0000-\u002f\u003a-\u0040\u005b-\u0060\u007b-\u00bf\u2000-\u206f\u3000-\u303f]+/g, " ")
        .replace(/\s+/g, " ").trim()
}

// A title without a browser tab's "| YouTube Music" suffix, as shown on screen.
function displayTitle(title) {
    return String(title || "").replace(/\s*[|-]\s*(YouTube Music|YouTube)\s*$/i, "")
}

// The title to search for: also without "(Official Video)", "[Radio Edit]" and the like.
function searchTitle(title) {
    return displayTitle(title).replace(/\s*[(\[][^)\]]*[)\]]/g, "").trim()
}

function coverBaseTitle(title) {
    return coverWords(searchTitle(title))
}

// iTunes search for a song that came without a cover. Only the artist and title are sent.
function coverSearchUrl(artist, title) {
    const term = (String(artist || "") + " " + searchTitle(title)).trim()
    return "https://itunes.apple.com/search?media=music&entity=song&limit=10&term=" + encodeURIComponent(term)
}

// The cover of the first result with the same artist and title, at 600 px; "" if none matches.
// A wrong cover is worse than none, so a result from the right artist but another song is skipped.
function pickCover(results, artist, title) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    if (!a || !t)
        return ""
    for (const r of results || []) {
        const ra = coverWords(r.artistName)
        if (!ra || !(ra.includes(a) || a.includes(ra)))
            continue
        if (coverBaseTitle(r.trackName) !== t || !r.artworkUrl100)
            continue
        return String(r.artworkUrl100).replace(/\/\d+x\d+bb\./, "/600x600bb.")
    }
    return ""
}

function pickPlayer(entries, nowMs, timeoutMs) {
    if (timeoutMs === undefined)
        timeoutMs = PAUSE_TIMEOUT_MS
    var best = -1
    var bestPaused = -1
    for (var i = 0; i < entries.length; ++i) {
        var e = entries[i]
        if (!e.title)
            continue
        if (e.status === Status.Playing) {
            if (best < 0 || e.playingSinceMs > entries[best].playingSinceMs)
                best = i
        } else if (e.status === Status.Paused && nowMs - e.pausedSinceMs < timeoutMs) {
            if (bestPaused < 0 || e.pausedSinceMs > entries[bestPaused].pausedSinceMs)
                bestPaused = i
        }
    }
    return best >= 0 ? best : bestPaused
}

function islandState(hasPlayer, hovered, open, hasAlert, menu, tour) {
    if (open)
        return "open"
    if (tour)
        return "tour"
    if (menu)
        return "menu"
    if (hasAlert)
        return "alert"
    if (!hasPlayer)
        return "idle"
    return hovered ? "peek" : "compact"
}

function formatTime(us) {
    var total = Math.floor(us / 1000000)
    if (!(total > 0))
        return "0:00"
    var h = Math.floor(total / 3600)
    var m = Math.floor(total / 60) % 60
    var s = String(total % 60).padStart(2, "0")
    return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + s : m + ":" + s
}

// Whole weeks from the week's first day (the locale's) on or before the 1st, only as many as the
// month needs.
function monthGrid(year, month0, firstDay) {
    const first = new Date(year, month0, 1)
    const lead = (first.getDay() - (firstDay === undefined ? Qt.locale().firstDayOfWeek : firstDay) + 7) % 7
    const start = new Date(year, month0, 1 - lead)
    const cells = []
    const days = new Date(year, month0 + 1, 0).getDate()
    const count = Math.ceil((lead + days) / 7) * 7
    for (let i = 0; i < count; ++i) {
        const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
        cells.push({ y: d.getFullYear(), m: d.getMonth(), d: d.getDate(), inMonth: d.getMonth() === month0 })
    }
    return cells
}

// A time of day: "15:45", or "3:45 PM" on the 12-hour clock.
function clockTime(date, hour12) {
    const h = date.getHours()
    const m = String(date.getMinutes()).padStart(2, "0")
    return hour12 ? (h % 12 || 12) + ":" + m + (h < 12 ? " AM" : " PM") : String(h).padStart(2, "0") + ":" + m
}

// The left column of Up next: start time, or "All day".
function eventWhen(ev, hour12) {
    if (ev.allDay)
        return qsTr("All day")
    const start = new Date(ev.start)
    return clockTime(start, hour12)
}

// The battery ring's tooltip: "82% · Charging · 1 h 20 min until full", "45% · 2 h 5 min left",
// "100% · Fully charged". state is the battery's sysfs status; minutes -1 when unknown.
function batteryTooltip(percent, state, minutes) {
    const time = minutes >= 0 ? (minutes >= 60 ? Math.floor(minutes / 60) + " h" + (minutes % 60 ? " " + (minutes % 60) + " min" : "") : minutes + " min") : ""
    const parts = [percent + "%"]
    if (state === "Full" || (state !== "Discharging" && percent >= 100))
        parts.push(qsTr("Fully charged"))
    else if (state === "Charging")
        parts.push(time ? qsTr("Charging · %1 until full").arg(time) : qsTr("Charging"))
    else if (state === "Not charging")
        parts.push(qsTr("Plugged in, not charging"))
    else if (state === "Discharging")
        parts.push(time ? qsTr("%1 left").arg(time) : qsTr("On battery"))
    return parts.join(" · ")
}

// Countries with a public holiday calendar from Google, and the region code that picks each
// one automatically from the system's language setting (en_IN -> India).
var HOLIDAY_COUNTRIES = [
    { key: "indian", label: QT_TR_NOOP("India"), region: "IN" }, { key: "usa", label: QT_TR_NOOP("United States"), region: "US" },
    { key: "uk", label: QT_TR_NOOP("United Kingdom"), region: "GB" }, { key: "canadian", label: QT_TR_NOOP("Canada"), region: "CA" },
    { key: "australian", label: QT_TR_NOOP("Australia"), region: "AU" }, { key: "new_zealand", label: QT_TR_NOOP("New Zealand"), region: "NZ" },
    { key: "irish", label: QT_TR_NOOP("Ireland"), region: "IE" }, { key: "german", label: QT_TR_NOOP("Germany"), region: "DE" },
    { key: "french", label: QT_TR_NOOP("France"), region: "FR" }, { key: "japanese", label: QT_TR_NOOP("Japan"), region: "JP" },
    { key: "china", label: QT_TR_NOOP("China"), region: "CN" }, { key: "singapore", label: QT_TR_NOOP("Singapore"), region: "SG" },
    { key: "malaysia", label: QT_TR_NOOP("Malaysia"), region: "MY" }, { key: "indonesian", label: QT_TR_NOOP("Indonesia"), region: "ID" },
    { key: "philippines", label: QT_TR_NOOP("Philippines"), region: "PH" }, { key: "ae", label: QT_TR_NOOP("United Arab Emirates"), region: "AE" },
    { key: "pk", label: QT_TR_NOOP("Pakistan"), region: "PK" }, { key: "bd", label: QT_TR_NOOP("Bangladesh"), region: "BD" },
    { key: "lk", label: QT_TR_NOOP("Sri Lanka"), region: "LK" }, { key: "np", label: QT_TR_NOOP("Nepal"), region: "NP" },
    { key: "sa", label: QT_TR_NOOP("South Africa"), region: "ZA" },
    { key: "spain", label: QT_TR_NOOP("Spain"), region: "ES" }, { key: "mexican", label: QT_TR_NOOP("Mexico"), region: "MX" },
    { key: "ar", label: QT_TR_NOOP("Argentina"), region: "AR" }, { key: "co", label: QT_TR_NOOP("Colombia"), region: "CO" },
    { key: "cl", label: QT_TR_NOOP("Chile"), region: "CL" }, { key: "pe", label: QT_TR_NOOP("Peru"), region: "PE" },
    { key: "ve", label: QT_TR_NOOP("Venezuela"), region: "VE" }, { key: "ec", label: QT_TR_NOOP("Ecuador"), region: "EC" },
    { key: "uy", label: QT_TR_NOOP("Uruguay"), region: "UY" }, { key: "cr", label: QT_TR_NOOP("Costa Rica"), region: "CR" },
    { key: "do", label: QT_TR_NOOP("Dominican Republic"), region: "DO" }, { key: "gt", label: QT_TR_NOOP("Guatemala"), region: "GT" },
    { key: "pa", label: QT_TR_NOOP("Panama"), region: "PA" }, { key: "bo", label: QT_TR_NOOP("Bolivia"), region: "BO" },
    { key: "py", label: QT_TR_NOOP("Paraguay"), region: "PY" }, { key: "hn", label: QT_TR_NOOP("Honduras"), region: "HN" },
    { key: "sv", label: QT_TR_NOOP("El Salvador"), region: "SV" }, { key: "ni", label: QT_TR_NOOP("Nicaragua"), region: "NI" },
    { key: "cu", label: QT_TR_NOOP("Cuba"), region: "CU" }, { key: "pr", label: QT_TR_NOOP("Puerto Rico"), region: "PR" }
]

// The holiday calendar to show: pref is a country key, "" for none, or "auto" to go by the
// locale name (like "en_IN").
// "auto" goes by where you are (countryCode, from the weather's place), then by the system language's country.
function holidayCountry(pref, localeName, countryCode) {
    if (pref !== "auto")
        return pref || ""
    const byPlace = HOLIDAY_COUNTRIES.find(x => x.region === String(countryCode || "").toUpperCase())
    if (byPlace)
        return byPlace.key
    const region = String(localeName || "").split(/[_.@-]/)[1] || ""
    const c = HOLIDAY_COUNTRIES.find(x => x.region === region.toUpperCase())
    return c ? c.key : ""
}

function holidayLabel(key) {
    const c = HOLIDAY_COUNTRIES.find(x => x.key === key)
    return c ? qsTr(c.label) : ""
}

// Google's public iCal feed of a country's holidays and observances, named in the island's language.
function holidayUrl(key, localeName) {
    return key ? "https://calendar.google.com/calendar/ical/" + uiLanguage(localeName) + "." + key + "%23holiday%40group.v.calendar.google.com/public/basic.ics" : ""
}

// Holiday-calendar events tagged as such; observances (festivals, religious days) only when wanted.
function holidayEvents(events, observances) {
    const out = []
    for (const e of events || []) {
        // What Google writes on a day off, in each of the two languages asked for.
        const isPublic = e.note === "Public holiday" || e.note === "Día festivo"
        if (!isPublic && !observances)
            continue
        out.push(Object.assign({}, e, { holiday: true, publicHoliday: isPublic, link: "" }))
    }
    return out
}

// Two event lists as one, in start order.
function mergeEvents(a, b) {
    return (a || []).concat(b || []).sort((x, y) => new Date(x.start) - new Date(y.start))
}

// "Today", "Tomorrow", "Yesterday", or "Thu 12 Nov" for any other day.
function dayName(date, now) {
    const d = new Date(date)
    const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000)
    if (days === 0)
        return qsTr("Today")
    if (days === 1)
        return qsTr("Tomorrow")
    if (days === -1)
        return qsTr("Yesterday")
    // 1 is Locale.ShortFormat.
    return Qt.locale().dayName(d.getDay(), 1) + " " + shortDate(d.getTime())
}

// "Today · 45 min"; without the day (a picked day's list has it in its heading) just "45 min".
function eventDetail(ev, now, withoutDay) {
    const start = new Date(ev.start)
    const day = dayName(start, now)
    if (ev.allDay)
        return withoutDay ? qsTr("All day") : day
    const mins = Math.round((new Date(ev.end) - start) / 60000)
    const h = Math.floor(mins / 60)
    const m = mins % 60
    const length = h > 0 ? h + " h" + (m > 0 ? " " + m + " min" : "") : m + " min"
    return withoutDay ? length : day + " · " + length
}

// Countdowns round up, so 4:59.9 still reads 5:00 and 0:00 only shows at the end.
function countdownText(ms) {
    return formatTime(Math.ceil(ms / 1000) * 1000000)
}

// Touchpads send many small wheel deltas; step once per 120 units (one mouse notch).
// Speaker volume after scrolling over the pill: 5% per step, between silent and 100%
// (or the current volume, if Plasma's raised maximum already put it above 100%).
// normal is the device's 100% (PulseAudio's PA_VOLUME_NORM, 65536).
function volumeAfterSteps(volume, steps, normal) {
    return Math.round(Math.max(0, Math.min(Math.max(normal, volume), volume + steps * normal * 0.05)))
}

// Minutes to add when scrolling over the timer; taking time off never leaves less than a minute.
function timerStepMinutes(remainingMs, steps) {
    if (steps >= 0)
        return steps
    const most = Math.floor((remainingMs - 60000) / 60000)
    return -Math.min(-steps, Math.max(0, most))
}

// A vertical scroll as "up is more", whatever the touchpad's setting: with natural scrolling
// (inverted) Qt reports the content's direction, so moving fingers down reads as up.
function scrollAmount(angleDeltaY, inverted) {
    return inverted ? -angleDeltaY : angleDeltaY
}

// Whether a device is muted after its volume is set: reaching 0 mutes (so the keyboard's mute
// light comes on, like Plasma's own volume control), turning it up from muted unmutes.
function mutedAfter(volume, wasMuted, raised) {
    if (volume <= 0)
        return true
    return raised ? false : wasMuted
}

function wheelSteps(accum, delta) {
    const total = accum + delta
    const steps = total > 0 ? Math.floor(total / 120) : Math.ceil(total / 120)
    return { steps: steps, accum: total - steps * 120 }
}

// Things currently going on, in the order the closed pill cycles through them.
function activities(hasPlayer, timerActive, hasJobs) {
    const list = []
    if (hasPlayer)
        list.push("music")
    if (timerActive)
        list.push("timer")
    if (hasJobs)
        list.push("jobs")
    return list
}

// A name for a calendar link that leaves out its secret part.
function calendarLabel(url) {
    const m = /^https?:\/\/([^/]+)(\/.*)?$/.exec(url)
    if (!m)
        return qsTr("Calendar")
    const google = /\/ical\/([^/]+)\//.exec(m[2] || "")
    return google ? decodeURIComponent(google[1]) : m[1]
}

// QSettings reads a one-item list back as a plain string, and a longer one as a QStringList.
function toList(value) {
    if (!value)
        return []
    return typeof value === "string" ? [value] : Array.from(value)
}

// What the idle pill shows, most urgent first: an event starting within 30 minutes,
// low battery, then the time and weather the user chose, plus the pending update count when there is one.
function idleGlance(o) {
    const ev = o.event
    if (o.show.events && ev && !ev.allDay) {
        const start = new Date(ev.start)
        const mins = Math.ceil((start - o.now) / 60000)
        if (new Date(ev.end) > o.now && mins <= 30)
            return { kind: "event", title: ev.title, detail: mins <= 0 ? qsTr("now") : qsTr("in %1 min").arg(mins), link: ev.link || "" }
    }
    if (o.show.battery && o.battery >= 0 && o.battery <= 15 && !o.charging)
        return { kind: "batteryLow", title: o.battery + "%", detail: qsTr("plug in") }
    const low = lowDevice(o.devices)
    if (o.show.battery && low)
        return { kind: "deviceLow", title: low.name, detail: low.battery + "%", icon: low.icon || "bluetooth" }
    if (o.show.todo !== false && o.todo && o.todo.text)
        return { kind: "todo", id: o.todo.id, title: o.todo.text, detail: "" }
    const showTime = !!o.show.time
    const showWeather = !!o.show.weather && !isNaN(o.temperature)
    const showBattery = !!o.show.battery && o.battery >= 0
    if (!showTime && !showWeather && !showBattery)
        return { kind: "none" }
    const time = clockTime(o.now, o.hour12)
    const updates = o.show.updates && o.updates > 0 ? o.updates : 0
    return { kind: "clock", time: time, showTime: showTime, showWeather: showWeather, showBattery: showBattery, updates: updates }
}

// "Ryzen HD Audio Controller Speaker" → "Speaker": the port name when the device name ends with it.
function deviceLabel(description, portDescription) {
    return portDescription && description.endsWith(portDescription) ? portDescription : description
}

function dayStart(ms) {
    const d = new Date(ms)
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
}

function shortDate(ms) {
    const d = new Date(ms)
    return d.getDate() + " " + Qt.locale().standaloneMonthName(d.getMonth(), 1)
}

// Clipboard row times: "now", "9 min", "2 h", then "Yesterday" or "20 Oct".
function ago(ms, nowMs) {
    const mins = Math.floor((nowMs - ms) / 60000)
    if (mins < 1)
        return qsTr("now")
    if (mins < 60)
        return mins + " min"
    if (ms >= dayStart(nowMs))
        return Math.floor(mins / 60) + " h"
    if (ms >= dayStart(nowMs) - 86400000)
        return qsTr("Yesterday")
    return shortDate(ms)
}

function noteWhen(ms, nowMs, hour12) {
    if (ms >= dayStart(nowMs)) {
        const d = new Date(ms)
        return qsTr("Today %1").arg(clockTime(d, hour12))
    }
    return ms >= dayStart(nowMs) - 86400000 ? qsTr("Yesterday") : shortDate(ms)
}

function clipMeta(item, nowMs) {
    const age = nowMs - item.time
    // Minutes and hours count back ("9 min ago"); older days are named.
    const when = age < 60000 ? qsTr("just now")
        : age < 3600000 || item.time >= dayStart(nowMs) ? qsTr("%1 ago").arg(ago(item.time, nowMs))
        : ago(item.time, nowMs)
    if (item.kind === "image")
        return qsTr("Image · %1 × %2 · %3").arg(item.width).arg(item.height).arg(when)
    if (item.kind === "link")
        return qsTr("Link · %1").arg(when)
    return item.text.length === 1 ? qsTr("Text · 1 character · %1").arg(when)
        : qsTr("Text · %1 characters · %2").arg(item.text.length).arg(when)
}

// The clipboard list: pinned first, then recent, each under a header; kind is "all", "text", "link" or "image".
function clipRows(items, query, kind) {
    const q = query.toLowerCase()
    const match = items.filter(it => (kind === "all" || it.kind === kind)
        && (q === "" || (it.text || "").toLowerCase().includes(q)))
    const rows = []
    const pinned = match.filter(it => it.pinned)
    const recent = match.filter(it => !it.pinned)
    if (pinned.length)
        rows.push({ header: qsTr("Pinned") }, ...pinned)
    if (recent.length)
        rows.push({ header: qsTr("Recent") }, ...recent)
    return rows
}

// The pill's size while it shows an alert.
// The first-run tour, one card per step.
var TOUR = [
    { icon: "input-keyboard", title: QT_TR_NOOP("Open the panel"), body: QT_TR_NOOP("Click the island, or press Meta+N from anywhere. Esc or Meta+N closes it.") },
    { icon: "input-touchpad", title: QT_TR_NOOP("Gestures on the pill"), body: QT_TR_NOOP("Swipe sideways to switch turns; scroll for volume. Middle-click plays or pauses.") },
    { icon: "configure", title: QT_TR_NOOP("Quick menu and settings"), body: QT_TR_NOOP("Right-click for timers, do not disturb or hiding. The gear in the panel opens Settings.") }
]

// What a Pomodoro phase change says: { title, body } for the notification.
function pomodoroMessage(ended, next, minutes) {
    if (next === "work")
        return { title: qsTr("Back to focus"), body: qsTr("%1 minutes of focus").arg(minutes) }
    return { title: ended === "work" ? qsTr("Time for a break") : qsTr("Break"),
             body: next === "longBreak" ? qsTr("A long break: %1 minutes").arg(minutes) : qsTr("%1 minutes").arg(minutes) }
}

// A connected Bluetooth device at 15% or less (the emptiest), or null.
function lowDevice(devices) {
    let low = null
    for (const d of devices || [])
        if (d.battery >= 0 && d.battery <= 15 && (!low || d.battery < low.battery))
            low = d
    return low
}

// The Bluetooth quick button's badge and tooltip: { badge: "80" or "", label }.
function bluetoothSummary(devices) {
    const list = devices || []
    const withBattery = list.filter(d => d.battery >= 0)
    const shown = withBattery.length ? withBattery.reduce((a, b) => (b.battery < a.battery ? b : a)) : null
    const names = list.map(d => d.name + (d.battery >= 0 ? " " + d.battery + "%" : ""))
    return { badge: shown ? String(shown.battery) : "", label: names.length ? "Bluetooth · " + names.join(", ") : "Bluetooth" }
}

// The island's colours for each theme, as Qt palette roles.
// The island's opacity in percent. opacity < 0 means never set: islands that had the old
// see-through switch on keep its 78%, others are solid.
// How much the open panel is scaled (its layout is 860 x ~420 at 1.0). percent > 0 is the user's own
// choice; 0 fits the panel to the screen (logical pixels): at most about 40% of its width and half
// its height, never above 1 and never below 0.55.
function panelScale(percent, screenWidth, screenHeight) {
    if (percent > 0)
        return Math.max(0.5, Math.min(1.5, percent / 100))
    if (!(screenWidth > 0) || !(screenHeight > 0))
        return 1
    return Math.max(0.55, Math.min(1, screenWidth * 0.40 / 860, screenHeight * 0.50 / 460))
}

function islandOpacity(opacity, translucent) {
    return opacity >= 0 ? Math.max(20, Math.min(100, opacity)) : translucent ? 78 : 100
}

// Relative luminance (WCAG) of a colour, 0 (black) to 1 (white).
function luminance(c) {
    const q = Qt.color(c)
    const ch = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    return 0.2126 * ch(q.r) + 0.7152 * ch(q.g) + 0.0722 * ch(q.b)
}

function contrastRatio(a, b) {
    const x = luminance(a), y = luminance(b)
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}

// Whether text on this background reads better dark than light.
function wantsDarkText(background) {
    return contrastRatio(background, "#000000") > contrastRatio(background, "#ffffff")
}

// The island's colours for a theme, or built around a custom background colour: its surfaces are
// shades of it, and its text is dark or light, whichever reads better on it.
// glass: the island is see-through, so raised surfaces (chips, tabs, buttons) are light washes
// over the blur instead of solid greys that would show as black or white blocks on it.
function themeColors(light, custom, glass) {
    const t = solidThemeColors(light, custom)
    if (!glass)
        return t
    // Shade from the text colour: white on dark looks, black on light ones.
    const ink = Qt.color(t.windowText)
    const wash = ink.hslLightness > 0.5 ? a => Qt.rgba(1, 1, 1, a) : a => Qt.rgba(0, 0, 0, a * 0.7)
    t.base = wash(0.08)
    t.alternateBase = wash(0.11)
    t.button = wash(0.16)
    t.dark = wash(0.22)
    return t
}

function solidThemeColors(light, custom) {
    if (custom) {
        const bg = Qt.color(custom)
        const dark = wantsDarkText(bg)
        // A softened black, unless the background is a mid-tone that needs the full contrast.
        const ink = !dark ? "#ffffff" : contrastRatio("#111113", bg) >= 4.5 ? "#111113" : "#000000"
        const toward = (c, a) => Qt.tint(bg, Qt.rgba(c, c, c, a))
        const mix = a => toward(dark ? 0 : 1, a)
        // Raised surfaces normally shade toward the text; on mid-tones, with little contrast to
        // spare, they shade away from it instead so the text on them stays readable.
        const roomy = contrastRatio(ink, bg) >= 7
        const surface = a => roomy ? mix(a) : toward(dark ? 1 : 0, a * 1.6)
        return {
            window: Qt.rgba(bg.r, bg.g, bg.b, 1), windowText: ink, text: mix(0.86), placeholderText: mix(0.68),
            mid: mix(0.55), base: surface(0.07), alternateBase: surface(0.11), button: surface(0.16), dark: surface(0.24),
            brightText: dark ? "#3d2c05" : "#f1ebd9", light: dark
        }
    }
    return light ? {
        window: "#f2f2f7", windowText: "#1c1c1e", text: "#2c2c2e", placeholderText: "#6e6e73", mid: "#8e8e93",
        base: "#ffffff", alternateBase: "#e9e9ee", button: "#dedee3", dark: "#c7c7cc", brightText: "#7a5c12"
    } : {
        window: "#000000", windowText: "#ffffff", text: "#e5e9f0", placeholderText: "#9aa3ad", mid: "#8a929c",
        base: "#141414", alternateBase: "#1c1c1c", button: "#262626", dark: "#333333", brightText: "#e8e2d0"
    }
}

// Rows of the right-click menu on the pill. s: { dnd, hidden }.
function pillMenu(s) {
    return [
        s.dnd ? { key: "dnd-off", label: qsTr("Resume notifications"), icon: "notifications" }
              : { key: "dnd-hour", label: qsTr("Pause notifications for 1 hour"), icon: "notifications-disabled" },
        { key: "timers", label: qsTr("Timer"), icon: "chronometer", minutes: [5, 10, 25] },
        s.hidden ? { key: "show", label: qsTr("Show the island"), icon: "view-visible" }
                 : { key: "hide-hour", label: qsTr("Hide for 1 hour"), icon: "view-hidden" },
        { key: "settings", label: qsTr("Settings"), icon: "configure" }
    ]
}

// Height (3..18 px) of one of the pill's seven equaliser bars for a sound level of 0..1: tallest in the
// middle, each swayed by phase so they don't move as one. Peaks are lifted (square root) since music
// rarely sits near full scale.
function waveHeight(level, index, phase) {
    const reach = [0.36, 0.6, 0.84, 1, 0.84, 0.6, 0.36][index % 7]
    const sway = 0.8 + 0.2 * Math.sin(phase + index * 1.7)
    const v = Math.sqrt(Math.max(0, Math.min(1, level))) * reach * sway
    return 3 + Math.round(v * 15 * 10) / 10
}

// The music player's own sound stream among the apps playing, so the bars follow the music and not
// a call or a game. By process id, else by name (a browser plays from a child process). null if none.
function musicStream(streams, player) {
    if (!player)
        return null
    const prop = (s, key) => String(s.properties ? s.properties[key] || "" : "")
    const playing = list => list.find(s => !s.corked) || list[0] || null
    const pid = Number(player.instancePid)
    if (pid > 0) {
        const same = streams.filter(s => Number(prop(s, "application.process.id")) === pid)
        if (same.length)
            return playing(same)
    }
    const names = [player.identity, player.desktopEntry].map(n => String(n || "").toLowerCase()).filter(n => n.length > 2)
    return playing(streams.filter(s => [prop(s, "application.name"), prop(s, "application.process.binary")]
        .map(n => n.toLowerCase()).filter(n => n.length > 2)
        .some(n => names.some(want => want.includes(n) || n.includes(want)))))
}

// --- Lyrics (LRCLIB, the last choice) ---

// The exact lookup: LRCLIB matches title, artist and length (within a couple of seconds).
function lyricsGetUrl(artist, title, album, lengthUs) {
    let url = "https://lrclib.net/api/get?artist_name=" + encodeURIComponent(artist || "") + "&track_name=" + encodeURIComponent(title || "")
    if (album)
        url += "&album_name=" + encodeURIComponent(album)
    if (lengthUs > 0)
        url += "&duration=" + Math.round(lengthUs / 1e6)
    return url
}

// The fallback when the exact lookup finds nothing: a looser search.
function lyricsSearchUrl(artist, title) {
    return "https://lrclib.net/api/search?artist_name=" + encodeURIComponent(artist || "") + "&track_name=" + encodeURIComponent(searchTitle(title))
}

// The best search result: same artist and title, length within 10 s when known, timed lyrics first.
function pickLyrics(results, artist, title, lengthUs) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    const len = lengthUs > 0 ? lengthUs / 1e6 : 0
    let best = null
    let bestScore = -1
    for (const r of results || []) {
        const ra = coverWords(r.artistName)
        if (!a || !ra || !(ra.includes(a) || a.includes(ra)) || coverBaseTitle(r.trackName) !== t)
            continue
        if (!r.syncedLyrics && !r.plainLyrics && !r.instrumental)
            continue
        const off = len > 0 && r.duration > 0 ? Math.abs(r.duration - len) : 0
        if (off > 10)
            continue
        const score = (r.syncedLyrics ? 100 : 0) + (r.plainLyrics ? 10 : 0) - off
        if (score > bestScore) {
            best = r
            bestScore = score
        }
    }
    return best
}

// "[01:02.50]Words" lines -> [{ ms, text }] by time. A line may carry several time tags;
// tags like [ar:...] and lines without a time are skipped.
function parseLrc(text) {
    const out = []
    const tag = /\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]/g
    for (const raw of String(text || "").split(/\r?\n/)) {
        const times = []
        let m
        let last = 0
        tag.lastIndex = 0
        while ((m = tag.exec(raw)) !== null) {
            const frac = m[3] ? Number((m[3] + "00").slice(0, 3)) : 0
            times.push(Number(m[1]) * 60000 + Number(m[2]) * 1000 + frac)
            last = tag.lastIndex
        }
        if (!times.length)
            continue
        const words = raw.slice(last).trim()
        for (const ms of times)
            out.push({ ms: ms, text: words })
    }
    return out.sort((x, y) => x.ms - y.ms)
}

// --- Word-timed lyrics (BetterLyrics, lrc.red, QQ Music), the same sources Spotifry asks ---
// Their lines are { ms, text, words: [{ ms, end, text }] }; each word keeps the space after it.

// Every lyrics source, best first, as listed in Settings; the first three are asked together.
var lyricSources = [
    { key: "betterlyrics", label: "BetterLyrics", note: QT_TR_NOOP("word by word") },
    { key: "lrcred", label: "lrc.red", note: QT_TR_NOOP("word by word") },
    { key: "qq", label: "QQ Music", note: QT_TR_NOOP("word by word, a big catalogue") },
    { key: "lrclib", label: "LRCLIB", note: QT_TR_NOOP("line by line, the last choice") }
]

function wordLyricsQuery(artist, title, lengthUs) {
    return "?s=" + encodeURIComponent(searchTitle(title)) + "&a=" + encodeURIComponent(artist || "")
        + (lengthUs > 0 ? "&d=" + Math.round(lengthUs / 1e6) : "")
}
function betterLyricsUrl(artist, title, lengthUs) {
    return "https://lyrics-api.boidu.dev/getLyrics" + wordLyricsQuery(artist, title, lengthUs)
}
function qqLyricsUrl(artist, title, lengthUs) {
    return "https://lyrics-api.boidu.dev/qq/getLyrics" + wordLyricsQuery(artist, title, lengthUs)
}
function lrcRedSearchUrl(artist, title) {
    return "https://lrc.red/search.json?q=" + encodeURIComponent(searchTitle(title) + " " + (artist || ""))
}
function lrcRedTtmlUrl(isrc) {
    return "https://lrc.red/s/" + encodeURIComponent(isrc) + ".ttml"
}

// lrc.red's search is free text: a hit counts only with the same title and artist, a real
// recording code and a length within 3 s; the nearest in length wins.
// ponytail: no check for version words (live, remix) in the title; the length check covers most.
function pickLrcRed(hits, artist, title, lengthUs) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    const len = lengthUs > 0 ? lengthUs / 1e6 : 0
    let best = ""
    let bestOff = Infinity
    for (const h of hits || []) {
        const ha = coverWords(h.artist)
        if (!/^[A-Z]{2}[A-Z0-9]{3}\d{7}$/.test(h.isrc || "") || coverBaseTitle(h.title) !== t)
            continue
        if (!a || !ha || !(ha.includes(a) || a.includes(ha)))
            continue
        const off = len > 0 && h.duration > 0 ? Math.abs(h.duration - len) : 0
        if (off <= 3 && off < bestOff) {
            best = h.isrc
            bestOff = off
        }
    }
    return best
}

function unescapeXml(s) {
    return String(s).replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&apos;/g, "'").replace(/&#39;/g, "'").replace(/&amp;/g, "&")
}

// "1:02.345", "62.345" or "1:01:02.3" to ms; null when it isn't a time.
function ttmlTime(attrs, name) {
    const m = new RegExp("\\b" + name + "=\"([^\"]*)\"").exec(attrs)
    if (!m)
        return null
    let s = 0
    for (const part of m[1].split(":")) {
        const n = Number(part)
        if (isNaN(n))
            return null
        s = s * 60 + n
    }
    return Math.round(s * 1000)
}

// Apple Music's TTML (BetterLyrics, lrc.red): a <p> per line, a <span> per word or syllable
// (spans with no space between are one word). Background singing and translations are left out.
function parseTtml(ttml) {
    let body = String(ttml || "").split("<body")[1]
    if (!body)
        return []
    body = body.replace(/<span[^>]*ttm:role="x-(bg|translation|roman)[^"]*"[^>]*>(?:\s*<span[^>]*>[^<]*<\/span>)*[^<]*<\/span>/g, "")
    const out = []
    const pRe = /<p\b([^>]*)>([\s\S]*?)<\/p>/g
    let p
    while ((p = pRe.exec(body)) !== null) {
        const at = ttmlTime(p[1], "begin")
        if (at === null)
            continue
        const words = []
        const sRe = /<span\b([^>]*)>([^<]*)<\/span>(\s*)/g
        let s
        while ((s = sRe.exec(p[2])) !== null) {
            const start = ttmlTime(s[1], "begin")
            if (start === null)
                continue
            const end = ttmlTime(s[1], "end")
            words.push({ ms: start, end: end === null ? start : end, text: unescapeXml(s[2]) + (s[3] ? " " : "") })
        }
        const text = (words.length ? words.map(w => w.text).join("") : unescapeXml(p[2].replace(/<[^>]+>/g, ""))).trim()
        if (text)
            out.push(words.length ? { ms: at, text: text, words: words } : { ms: at, text: text })
    }
    return out.sort((x, y) => x.ms - y.ms)
}

// QQ Music's karaoke format inside an XML wrapper: "[lineMs,lengthMs]word(ms,length) word(...)".
// Credit lines ("Lyrics by：…") and the title line are dropped. Plain "[mm:ss.xx]" lines are
// used as they are, timed by line.
function parseQrc(raw) {
    const m = /LyricContent="([^"]*)"/.exec(String(raw || ""))
    const body = m ? unescapeXml(m[1]) : String(raw || "")
    const out = []
    for (const src of body.split(/\r?\n/)) {
        const lm = /^\[(\d+),(\d+)\](.*)$/.exec(src.trim())
        if (!lm)
            continue
        const words = []
        const re = /([\s\S]*?)\((\d+),(\d+)\)/g
        let w
        while ((w = re.exec(lm[3])) !== null)
            if (w[1])
                words.push({ ms: Number(w[2]), end: Number(w[2]) + Number(w[3]), text: w[1] })
        const text = words.map(x => x.text).join("").trim()
        // Credits ("Lyrics by：…") come before the first sung line.
        if (!text || (!out.length && text.indexOf("：") >= 0) || (lm[1] === "0" && text.indexOf(" - ") >= 0))
            continue
        out.push({ ms: Math.min(Number(lm[1]), words[0].ms), text: text, words: words })
    }
    return out.length ? out.sort((x, y) => x.ms - y.ms) : parseLrc(body)
}

// --- Lyrics motion, the numbers from Spotifry's lyrics page (LyricsMotion.kt) ---

// A line starts growing FOCUS_LEAD_MS before it's sung and takes FOCUS_MS to get there.
var LYRIC_FOCUS_LEAD_MS = 240
var LYRIC_FOCUS_MS = 500
// The page waits this long after a line starts, then moves in a chain: each lower line
// LYRIC_STAGGER_MS after the one above, at most LYRIC_CHAIN_LINES deep, over LYRIC_TRAVEL_MS.
var LYRIC_SCROLL_DELAY_MS = 100
var LYRIC_TRAVEL_MS = 860
var LYRIC_STAGGER_MS = 95
var LYRIC_CHAIN_LINES = 6

function smooth01(x) {
    const t = Math.max(0, Math.min(1, x))
    return t * t * (3 - 2 * t)
}

// Where the focus is, in lines: -1 before the first, then easing to 0, 1, 2… as each line's turn
// comes, so it never jumps and the next line has grown a little by the time it's sung.
function lyricFocus(lines, ms) {
    let c = -1
    for (const l of lines || []) {
        if (l.ms - LYRIC_FOCUS_LEAD_MS >= ms)
            break
        c += smooth01((ms - (l.ms - LYRIC_FOCUS_LEAD_MS)) / LYRIC_FOCUS_MS)
    }
    return c
}

// How far through a word the song is: 0 before it, 1 at its end.
function wordSweep(ms, w) {
    if (ms < w.ms)
        return 0
    return w.end <= w.ms ? 1 : Math.min(1, (ms - w.ms) / (w.end - w.ms))
}

// 0..1: a word lifts as it's sung, stays up and settles 500 ms after it ends.
function wordRise(ms, w) {
    if (ms < w.ms)
        return 0
    return smooth01((ms - w.ms) / 250) * (1 - smooth01((ms - Math.max(w.end, w.ms)) / 500))
}

// A line without word times lights as a whole over 300 ms.
function lineLight(ms, line) {
    return smooth01((ms - line.ms) / 300)
}

function lyricTable(d, xs, ys) {
    if (d <= xs[0])
        return ys[0]
    for (let k = 1; k < xs.length; ++k)
        if (d <= xs[k])
            return ys[k - 1] + (ys[k] - ys[k - 1]) * (d - xs[k - 1]) / (xs[k] - xs[k - 1])
    return ys[ys.length - 1]
}

// Opacity of words not yet sung, d lines from the focus (negative: behind it). Lower than
// Spotifry's, which sits on a coloured page: on the island's dark panel its values hid the sweep.
function unlitAlpha(d) {
    return d >= 0 ? lyricTable(d, [0, 1, 2, 3, 4], [0.45, 0.40, 0.34, 0.28, 0.24])
                  : lyricTable(d, [-3, -2, -1, 0], [0.24, 0.28, 0.34, 0.45])
}
// Opacity of sung words: full on the focus line, dimming as it falls behind.
function litAlpha(d) {
    return d >= 0 ? 1 : lyricTable(d, [-3, -2, -1, 0], [0.24, 0.28, 0.40, 1])
}
// The focus line is 10% bigger, easing back as the focus moves on.
function focusScale(d) {
    return 1 + 0.1 * (1 - Math.min(1, Math.abs(d)))
}

// How long line i waits before moving when the page goes from line prev to now.
function chainDelayMs(i, prev, now) {
    const behind = now >= prev ? i - prev : prev - i
    return Math.max(0, Math.min(LYRIC_CHAIN_LINES, behind)) * LYRIC_STAGGER_MS
}
// A move of one to three lines chains; the first one, a seek or a skip just jumps.
function lyricChains(prev, now) {
    const n = Math.abs(now - prev)
    return prev >= 0 && n >= 1 && n <= 3
}

// Index of the line being sung at ms: the last one that has started, or -1 before the first.
function lyricLine(lines, ms) {
    let lo = 0, hi = lines.length - 1, found = -1
    while (lo <= hi) {
        const mid = (lo + hi) >> 1
        if (lines[mid].ms <= ms) {
            found = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }
    return found
}

// The words to show on the pill at ms: the line being sung, or the last one that had words
// (an instrumental gap keeps the line before it), or "" before the first words.
function lyricTextAt(lines, ms) {
    if (!lines || !lines.length)
        return ""
    for (let i = lyricLine(lines, ms); i >= 0; --i) {
        const words = String(lines[i].text || "").trim()
        if (words)
            return words
    }
    return ""
}

// a: the alert itself, for kinds whose size depends on it (a notification with buttons is taller).
function alertSize(kind, barHeight, radius, a) {
    if (kind === "notification" && a && a.buttons && a.buttons.length > 0)
        return { w: 400, h: 100, r: 24 }
    if (kind === "notification" || kind === "job")
        return { w: 400, h: 64, r: 22 }
    if (kind === "device")
        return { w: 330, h: 72, r: 24 }
    if (["privacy", "internet", "disk", "event", "vpn", "memory", "heat"].includes(kind))
        return { w: 330, h: barHeight, r: radius }
    return { w: 300, h: barHeight, r: radius }
}

// The open panel's corner radius, and how far below the screen edge the pill look floats. Shared with
// the start menu (menu/), which takes the island's shape.
var panelRadius = 30
var pillGap = 6

// Whether an alert may come in front of a full-screen app.
// f: { levels, jobs, privacy, devices, power, allNotifications, urgent: [keys], hideNotifications }
function fullScreenAllowed(a, f) {
    // Do not disturb: only what a key press or a click asks for.
    if (f.hideNotifications && !["volume", "brightness", "capslock", "numlock", "color"].includes(a.kind))
        return false
    switch (a.kind) {
    case "volume":
    case "brightness":
    case "capslock":
    case "numlock": return !!f.levels
    case "job": return !!f.jobs
    case "privacy": return !!f.privacy
    case "device": return !!f.devices
    case "power": return !!f.power
    case "notification": return !!f.allNotifications || a.urgency === 2 || toList(f.urgent).includes(notifKey(a))
    default: return true
    }
}

// One internet check came back: ok when the test page loaded. fails counts misses in a row; two
// before "down", so one lost request right after waking from sleep stays quiet. alert: "down", "up" or "".
function netCheck(fails, ok) {
    if (ok)
        return { fails: 0, alert: fails >= 2 ? "up" : "" }
    return { fails: fails + 1, alert: fails + 1 === 2 ? "down" : "" }
}

// Warns once when value reaches high, and again only after it went back under low.
function levelCheck(value, warned, high, low) {
    if (value >= high)
        return { warned: true, alert: !warned }
    return { warned: warned && value >= low, alert: false }
}

// Drive: at 90% used, again after it went under 85%.
function diskCheck(used, warned) {
    return levelCheck(used, warned, 90, 85)
}

// Sound that only you hear: Bluetooth audio, or headphones and headsets by sink, port or form factor.
function privateOutput(name, port, formFactor) {
    return /^bluez_output/.test(name || "") || /headphone|headset/i.test((name || "") + " " + (port || ""))
        || formFactor === "headphone" || formFactor === "headset"
}

// The first timed event starting within 5 minutes that hasn't had its reminder yet.
// events: CalendarSource.upNext() maps; fired: ids already shown. Returns { id, title, link, minutes } or null.
function eventReminder(events, now, fired) {
    for (const e of events || []) {
        if (e.allDay)
            continue
        const start = new Date(e.start).getTime()
        const id = (e.title || "") + "@" + start
        const left = start - now
        if (left > 0 && left <= 5 * 60000 && !fired.includes(id))
            return { id: id, title: e.title || "Event", link: e.link || "", minutes: Math.max(1, Math.round(left / 60000)) }
    }
    return null
}

// Apps in after that weren't in before, e.g. ones that just started recording.
function newApps(before, after) {
    return after.filter(name => !before.includes(name))
}

// Discord and other WebRTC apps name their audio "WEBRTC VoiceEngine", so those fall back to the program's own name.
function streamAppName(s) {
    const props = (s && s.properties) || {}
    const clientProps = (s && s.client && s.client.properties) || {}
    const name = (s && s.client && s.client.name) || props["application.name"] || ""
    if (/webrtc/i.test(name))
        return props["application.process.binary"] || clientProps["application.process.binary"] || name
    return name
}

// Apps recording from a microphone, leaving out the island's own level meter and Plasma's.
function recordingApps(streams) {
    const names = []
    for (const s of streams) {
        if (s.virtualStream)
            continue
        const name = streamAppName(s)
        if (name && name !== "dynamic-island" && name !== "plasmashell" && !names.includes(name))
            names.push(name)
    }
    return names
}

function privacyText(mic, camera) {
    const parts = []
    if (mic.length)
        parts.push(qsTr("Microphone: %1").arg(mic.join(", ")))
    if (camera.length)
        parts.push(qsTr("Camera: %1").arg(camera.join(", ")))
    return parts.join(" · ")
}

// Jobs are the progress reports apps send to Plasma's job tracker; each update carries only what changed.
function jobMerge(job, props, nowMs) {
    const next = Object.assign({ startMs: nowMs }, job, props)
    if (next.percent !== undefined)
        next.percent = Math.max(0, Math.min(100, Number(next.percent) || 0))
    return next
}

// Local paths come in raw, so only URLs drop their query and get decoded.
function lastSegment(s) {
    let path = String(s || "")
    const url = /^[a-z]+:\/\//i.test(path)
    if (url)
        path = path.split(/[?#]/)[0]
    const last = path.replace(/\/+$/, "").split("/").pop() || ""
    try {
        return url ? decodeURIComponent(last) : last
    } catch (e) {
        return last
    }
}

// Jobs name themselves in the desktop's language, so KDE's Spanish titles are listed too.
var JOB_KINDS = {
    "Downloading": "download", "Descargando": "download", "Copying": "copy", "Copiando": "copy",
    "Moving": "move", "Moviendo": "move", "Extracting Files": "extract", "Extrayendo archivos": "extract"
}

function jobKind(title) {
    return JOB_KINDS.hasOwnProperty(title) ? JOB_KINDS[title] : ""
}

// An extraction's destination is a folder, so it is named after its archive instead.
function jobName(job) {
    const first = jobKind(job.title) === "extract" ? [job.descriptionValue1, job.descriptionValue2] : [job.descriptionValue2, job.descriptionValue1]
    return lastSegment(first[0]) || lastSegment(first[1]) || job.title || qsTr("File")
}

function jobVerb(job) {
    const folder = lastSegment(job.destUrl)
    return jobKind(job.title) === "copy" && folder ? qsTr("Copying to %1").arg(folder) : job.title || ""
}

function jobTimeLeft(job) {
    if (!(job.speed > 0) || !(job.totalBytes > 0) || job.processedBytes === undefined)
        return ""
    const secs = Math.ceil((job.totalBytes - job.processedBytes) / job.speed)
    if (secs < 60)
        return Math.max(1, secs) + " s"
    const mins = Math.ceil(secs / 60)
    return mins < 60 ? mins + " min" : Math.floor(mins / 60) + " h " + (mins % 60) + " min"
}

// Jobs younger than 2 s are left out: a rename or a small copy would only flicker.
function jobsSummary(jobs, nowMs) {
    const shown = Object.values(jobs).filter(j => nowMs - j.startMs >= 2000).sort((a, b) => a.startMs - b.startMs)
    if (!shown.length)
        return { shown: [], count: 0, percent: 0 }
    const bytes = shown.every(j => j.totalBytes > 0)
    const percent = bytes ? shown.reduce((a, j) => a + (j.processedBytes || 0), 0) / shown.reduce((a, j) => a + j.totalBytes, 0) * 100
                          : shown.reduce((a, j) => a + (j.percent || 0), 0) / shown.length
    return { shown: shown, count: shown.length, percent: Math.round(percent) }
}

function jobDoneTitle(job) {
    switch (jobKind(job.title)) {
    case "download":
        return qsTr("Downloaded")
    case "copy":
        return qsTr("Copied")
    case "move":
        return qsTr("Moved")
    case "extract":
        return qsTr("Extracted")
    }
    return job.title || ""
}

function jobFailTitle(job) {
    switch (jobKind(job.title)) {
    case "download":
        return qsTr("Download failed")
    case "copy":
        return qsTr("Copy failed")
    case "move":
        return qsTr("Move failed")
    case "extract":
        return qsTr("Extraction failed")
    }
    return qsTr("%1 failed").arg(job.title || qsTr("Job"))
}

function formatSize(bytes) {
    if (bytes >= 1e9)
        return decimal(bytes / 1e9, 1) + " GB"
    return bytes >= 1e6 ? Math.round(bytes / 1e6) + " MB" : Math.round(bytes / 1e3) + " KB"
}

// "On for 25 min", "On for 5 h", "On for 1 day"
function uptimeText(seconds) {
    const days = Math.floor(seconds / 86400)
    if (days >= 1)
        return days === 1 ? qsTr("On for 1 day") : qsTr("On for %1 days").arg(days)
    const hours = Math.floor(seconds / 3600)
    return hours >= 1 ? qsTr("On for %1 h").arg(hours) : qsTr("On for %1 min").arg(Math.floor(seconds / 60))
}

// Transfer speed, "—" when unknown (negative).
function rateText(bytesPerSecond) {
    if (bytesPerSecond < 0)
        return "—"
    return bytesPerSecond >= 1e6 ? decimal(bytesPerSecond / 1e6, 1) + " MB/s"
        : Math.round(bytesPerSecond / 1e3) + " KB/s"
}

// "4 h 10" or "40 min": a minute count as a short duration, without the word after it.
function durationText(minutes) {
    if (minutes < 60)
        return minutes + " min"
    const rest = minutes % 60
    return Math.floor(minutes / 60) + " h" + (rest ? " " + rest : "")
}

// Battery summary joined with " · ": percent, watts (hidden when 0 or less), time left or to full.
function batteryLine(percent, charging, watts, minutes) {
    const parts = [percent + "%"]
    if (watts > 0)
        parts.push(decimal(watts, 1) + " W")
    if (minutes >= 0)
        parts.push(charging ? qsTr("full in %1").arg(durationText(minutes)) : qsTr("%1 left").arg(durationText(minutes)))
    else if (charging)
        parts.push(qsTr("plugged in"))
    return parts.join(" · ")
}

// Gigabytes as a number: whole when within 0.05 of a whole number or from 100, else one decimal.
function gb(bytes) {
    const g = bytes / 1e9
    return g < 99.95 && Math.abs(g - Math.round(g)) >= 0.05 ? decimal(g, 1) : String(Math.round(g))
}

// Notification history. Plasma's own parts count as System; anything without a desktop entry
// (notify-send, scripts) is Others and is told apart by its app name.
var SYSTEM_ENTRIES = ["org.kde.plasmashell", "org.kde.kdeconnect.daemon", "org.kde.kdeconnect.app", "org.kde.discover",
    "org.kde.discover.notifier", "org.kde.powerdevil", "org.kde.kded6", "org.kde.kwin", "org.kde.kscreen",
    "org.kde.bluedevil", "org.kde.plasma.networkmanagement", "org.freedesktop.network-manager-applet"]
var HISTORY_MAX = 200

function notifKind(n) {
    if (!n.desktopEntry)
        return "others"
    return SYSTEM_ENTRIES.includes(n.desktopEntry) ? "system" : "apps"
}

function notifKey(n) {
    return n.desktopEntry || "app:" + n.app
}

// h: { save, system, apps, others, off: [keys] }
function historyAllowed(n, h) {
    return !!h.save && !!h[notifKind(n)] && !toList(h.off).includes(notifKey(n))
}

// Plasma's ids aren't tracked, so an update replaces the newest row from the same app.
function historyAdd(items, n, nowMs, days) {
    const key = notifKey(n)
    const at = n.replaces > 0 ? items.findIndex(r => r.key === key) : -1
    const row = at >= 0
        ? Object.assign({}, items[at], { title: n.title, body: n.body, icon: n.icon, time: nowMs, seen: false })
        : { id: nowMs + "-" + Math.random().toString(36).slice(2, 8), key: key, app: n.app, desktopEntry: n.desktopEntry, icon: n.icon,
            origin: n.origin || "", title: n.title, body: n.body, time: nowMs, seen: false }
    return historyPrune([row].concat(items.filter((r, i) => i !== at)), nowMs, days)
}

function historyPrune(items, nowMs, days) {
    return items.filter(r => nowMs - r.time <= days * 86400000).slice(0, HISTORY_MAX)
}

function isNewItem(item, lastSeen) {
    return !item.seen && item.time > lastSeen
}

function newCount(items, lastSeen) {
    return items.filter(r => isNewItem(r, lastSeen)).length
}

// Items are newest first, so groups come out ordered by their newest row.
function historyGroups(items) {
    const groups = []
    const byKey = {}
    for (const r of items) {
        if (!byKey[r.key]) {
            byKey[r.key] = { key: r.key, app: r.app, icon: r.icon, rows: [] }
            groups.push(byKey[r.key])
        }
        byKey[r.key].rows.push(r)
    }
    return groups
}

// The apps seen so far are kept as JSON text in the config, like quick links.
function parseKnownApps(json) {
    try {
        const list = JSON.parse(json || "[]")
        return Array.isArray(list) ? list.filter(a => a && a.key) : []
    } catch (e) {
        return []
    }
}

// The apps listed in Settings; Others have no desktop entry, so they get only the kind switch.
function rememberApp(apps, n) {
    const kind = notifKind(n)
    const key = notifKey(n)
    if (kind === "others" || apps.some(a => a.key === key))
        return apps
    return apps.concat([{ key: key, name: n.app, icon: n.icon, kind: kind }])
}

// Caches that live as long as the session keep only the entries used most recently.
const CACHE_LIMIT = 50
function recall(map, key) {
    if (!map.has(key))
        return undefined
    const value = map.get(key)
    map.delete(key)
    map.set(key, value)
    return value
}
function remember(map, key, value, limit) {
    map.delete(key)
    map.set(key, value)
    if (map.size > (limit || CACHE_LIMIT))
        map.delete(map.keys().next().value)
}
