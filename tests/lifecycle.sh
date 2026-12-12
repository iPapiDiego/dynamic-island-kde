#!/usr/bin/env bash
# End to end, away from the real session: a private bus with no service activation, a throwaway
# HOME and no screen. Covers single instance, restoring Plasma on quit, and popups without a monitor.
set -u
bin=$(realpath "$1")
tmp=$(mktemp -d)
pids=()
cleanup() {
    for pid in "${pids[@]}"; do kill -KILL "$pid" 2>/dev/null; done
    rm -rf "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1
rc=$XDG_CONFIG_HOME/plasmanotifyrc
osd=$XDG_CONFIG_HOME/plasmarc
failed=0

fail() { echo "FAIL: $1"; failed=1; }

# $1: extra policy rules.
start_bus() {
    cat > "$tmp/bus.conf" <<XML
<busconfig>
  <type>session</type>
  <listen>unix:dir=$tmp</listen>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
    $1
  </policy>
</busconfig>
XML
    local out
    out=$(dbus-daemon --config-file="$tmp/bus.conf" --fork --print-address=1 --print-pid=1) || exit 1
    export DBUS_SESSION_BUS_ADDRESS=$(sed -n 1p <<<"$out")
    pids+=("$(sed -n 2p <<<"$out")")
}

reset_config() {
    mkdir -p "$XDG_CONFIG_HOME"
    rm -rf "${XDG_CONFIG_HOME:?}"/*
    printf '[Applications][discord]\nSeen=true\n\n[Applications][vlc]\nShowPopups=false\n' > "$rc"
}

popups_off() { grep -A3 "^\[Applications\]\[$1\]" "$rc" | sed '/^$/q' | grep -q '^ShowPopups=false'; }
osd_off() { grep -q '^Enabled=false' "$osd" 2>/dev/null; }

# Starts the island and waits until it has switched Plasma's box off.
start_island() {
    "$bin" > "$tmp/island.log" 2>&1 &
    island=$!
    pids+=("$island")
    for _ in $(seq 100); do
        if osd_off; then
            sleep 1
            return 0
        fi
        sleep 0.1
    done
    fail "the island did not switch Plasma's box off"
    cat "$tmp/island.log"
    return 1
}

stop_island() {
    kill "-$1" "$island"
    for _ in $(seq 50); do
        kill -0 "$island" 2>/dev/null || break
        sleep 0.1
    done
    kill -KILL "$island" 2>/dev/null
    wait "$island"
    local status=$?
    [ "$status" -eq 0 ] || fail "SIG$1: exit status $status, expected a clean quit (0)"
}

start_bus ""
for signal in TERM INT; do
    reset_config
    # Plasma only rereads its settings when told: collect the announcements.
    dbus-monitor --session "type='signal',interface='org.kde.kconfig.notify'" > "$tmp/notify.log" &
    monitor=$!
    pids+=("$monitor")
    sleep 0.3
    start_island || continue
    popups_off discord || fail "popups were not silenced"

    if [ "$signal" = TERM ]; then
        timeout 10 "$bin" > "$tmp/second.log" 2>&1
        status=$?
        [ "$status" -eq 0 ] || fail "second instance: exit status $status, expected it to leave at once (0)"
    fi

    stop_island "$signal"
    sleep 0.3
    kill "$monitor"
    # Once switching the box off, once giving it back.
    for name in plasmarc plasmanotifyrc; do
        [ "$(grep -c "path=/$name;" "$tmp/notify.log")" -ge 2 ] || fail "SIG$signal: Plasma was not told about $name"
    done
    osd_off && fail "SIG$signal: Plasma's box stayed off"
    popups_off discord && fail "SIG$signal: popups stayed silenced"
    popups_off vlc || fail "SIG$signal: the user's own popup choice was lost"
done

# A bus that refuses monitors: the island cannot see notifications, so Plasma must keep showing them.
start_bus '<deny send_interface="org.freedesktop.DBus.Monitoring"/>'
reset_config
if start_island; then
    grep -q NotificationWatcher "$tmp/island.log" || fail "the bus did not refuse the monitor, so nothing was tested"
    popups_off discord && fail "popups silenced although the island cannot see notifications"
    stop_island TERM
fi

exit $failed
