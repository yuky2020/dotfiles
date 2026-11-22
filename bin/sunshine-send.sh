#!/bin/bash
# Send windows to the Sunshine virtual display (HEADLESS-N), so a window
# that is not visible in the Moonlight stream (e.g. stuck on HDMI or a
# workspace that connect.sh didn't migrate) can be pulled into it.
#
# Usage:
#   sunshine-send.sh          active window -> HEADLESS active workspace
#   sunshine-send.sh pick     choose any window (wofi) -> HEADLESS
#   sunshine-send.sh back     active window -> physical monitor (XG27UCS)
#
# Windows are moved without following them (focus stays where it is),
# except in `pick` mode, where focus follows so the window is usable at once.

LOG="$HOME/.local/share/sunshine-headless.log"

# Physical main monitor, resolved by EDID description: connector names
# (DP-1, DP-3, ...) change across kernel/NVIDIA driver updates.
PHYS_DESC="XG27UCS"

monitor_json() { hyprctl monitors -j; }

HEADLESS=$(monitor_json | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")
PHYS=$(monitor_json | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if '$PHYS_DESC' in m['description']]; print(ms[0] if ms else 'DP-1')")

# Active (non-special) workspace id of a monitor.
active_ws() {
    monitor_json | python3 -c \
        "import sys,json; ms=[m for m in json.load(sys.stdin) if m['name']=='$1']; print(ms[0]['activeWorkspace']['id'] if ms else '')"
}

notify() { command -v notify-send >/dev/null && notify-send -a sunshine-send "$1"; }

# move_window <address> <workspace id> <follow true|false>
move_window() {
    hyprctl dispatch "hl.dsp.window.move({ workspace=\"$2\", window=\"address:$1\", follow=$3 })" >/dev/null
}

if [ -z "$HEADLESS" ]; then
    notify "No HEADLESS monitor: is sunshine-start.sh running?"
    exit 1
fi

case "${1:-active}" in
    active)
        ADDR=$(hyprctl activewindow -j | python3 -c "import sys,json; print(json.load(sys.stdin).get('address',''))")
        [ -z "$ADDR" ] && { notify "No active window"; exit 1; }
        WS=$(active_ws "$HEADLESS")
        move_window "$ADDR" "$WS" false
        echo "$(date -Iseconds) send: $ADDR -> $HEADLESS ws $WS" >> "$LOG"
        ;;
    pick)
        # One line per mapped window: "address<TAB>[ws] class — title"
        CHOICE=$(hyprctl clients -j | python3 -c "
import sys,json
for c in json.load(sys.stdin):
    if c['monitor'] < 0 or not c['mapped']:
        continue
    print(f\"{c['address']}\t[{c['workspace']['name']}] {c['class']} — {c['title'][:80]}\")
" | grep -v "^$" | wofi --dmenu --insensitive --prompt "Send to $HEADLESS")
        [ -z "$CHOICE" ] && exit 0
        ADDR=${CHOICE%%$'\t'*}
        WS=$(active_ws "$HEADLESS")
        move_window "$ADDR" "$WS" true
        echo "$(date -Iseconds) send(pick): $ADDR -> $HEADLESS ws $WS" >> "$LOG"
        ;;
    back)
        ADDR=$(hyprctl activewindow -j | python3 -c "import sys,json; print(json.load(sys.stdin).get('address',''))")
        [ -z "$ADDR" ] && { notify "No active window"; exit 1; }
        WS=$(active_ws "$PHYS")
        move_window "$ADDR" "$WS" false
        echo "$(date -Iseconds) send(back): $ADDR -> $PHYS ws $WS" >> "$LOG"
        ;;
    *)
        echo "usage: $(basename "$0") [active|pick|back]" >&2
        exit 2
        ;;
esac
