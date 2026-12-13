#!/usr/bin/env bash
# The island must survive losing its screen (a monitor that drops while the computer sleeps): KWin
# then dismisses its layer surface. Runs the built island in a virtual KWin with its own bus, home and
# runtime dir, takes the island's output away and gives it back. $1: the island's binary.
if [ -z "${HOTPLUG_INSIDE:-}" ]; then
    for tool in kwin_wayland kscreen-doctor dbus-run-session dbus-monitor qdbus-qt6; do
        command -v "$tool" >/dev/null || { echo "SKIP: $tool is not installed"; exit 77; }
    done
    bin=$(realpath "$1") self=$(realpath "$0") tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/home" "$tmp/run"
    chmod 700 "$tmp/run"
    env -i PATH="$PATH" HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" XDG_CONFIG_HOME="$tmp/home/.config" \
        XDG_CACHE_HOME="$tmp/home/.cache" XDG_DATA_HOME="$tmp/home/.data" XDG_DATA_DIRS=/usr/local/share:/usr/share \
        LANG=C.UTF-8 HOTPLUG_INSIDE="$tmp" HOTPLUG_ISLAND="$bin" \
        timeout 90 dbus-run-session -- kwin_wayland --virtual --output-count 2 --socket wayland-hotplug --no-lockscreen \
        --no-global-shortcuts --no-kactivities --exit-with-session="$self" > "$tmp/kwin.log" 2>&1
    grep -E '^(---|ok|FAIL)' "$tmp/kwin.log"
    grep -q '^--- end' "$tmp/kwin.log" || { echo "FAIL: the session did not run to its end"; tail -20 "$tmp/kwin.log"; exit 1; }
    ! grep -q '^FAIL' "$tmp/kwin.log"
    exit
fi

# Inside the virtual KWin, as its session.
cd "$HOTPLUG_INSIDE" || exit 1
export KSCREEN_BACKEND_INPROCESS=1
doctor() { timeout 10 kscreen-doctor "$@" 2>&1 | sed 's/\x1b\[[0-9;]*m//g'; }
cat > list.js <<'JS'
const found = workspace.windowList().filter(w => w.resourceClass === "dynamic-island");
callDBus("org.islandtest", "/T", "org.islandtest.I", "log", "windows=" + found.length + " on=" + found.map(w => w.output ? w.output.name : "-").join(",") + " width=" + found.map(w => Math.round(w.frameGeometry.width)).join(","));
JS
# What KWin has of the island: "windows=N on=OUTPUT width=W".
island_windows() {
    timeout 3 dbus-monitor --session "interface='org.islandtest.I'" > list.mon & local monitor=$!
    sleep 0.5
    qdbus-qt6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$PWD/list.js" islandtest >/dev/null
    qdbus-qt6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
    wait $monitor
    qdbus-qt6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript islandtest >/dev/null
    grep -o 'windows=[^"]*' list.mon | tail -1
}
expect_one() {
    local seen
    seen=$(island_windows)
    case "$seen" in
        "windows=1 on=Virtual-"*) echo "ok: $1 ($seen)" ;;
        *) echo "FAIL: $1: expected one island window on a screen, KWin has: ${seen:-nothing}" ;;
    esac
}

"$HOTPLUG_ISLAND" > island.log 2>&1 &
island=$!
sleep 6
expect_one "at start"
first=$(grep -oE 'Virtual-[0-9]' list.mon | head -1)

# Twice over, as two nights of sleep would.
for round in 1 2; do
    doctor "output.$first.disable" >/dev/null
    sleep 3
    expect_one "round $round, its screen is gone"
    doctor "output.$first.enable" >/dev/null
    sleep 3
    expect_one "round $round, the screen is back"
    first=$(grep -oE 'Virtual-[0-9]' list.mon | head -1)
done
kill -0 $island 2>/dev/null || echo "FAIL: the island exited"
kill $island
wait $island 2>/dev/null
echo "--- end"
