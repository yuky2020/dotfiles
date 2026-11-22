#!/bin/bash
# Launch an application (Steam Big Picture, Heroic, or Steam game) for Sunshine streaming
# on the virtual display (HEADLESS-N) pinned to workspace 11.
#
# Usage:
#   sunshine-app.sh steam              launch Steam Big Picture mode on workspace 11
#   sunshine-app.sh heroic             launch Heroic in fullscreen on workspace 11
#   sunshine-app.sh steam-game <appid> launch a Steam game on workspace 11
#
# Polls for the window, moves it to workspace 11 with follow=true, ensures
# fullscreen mode, and focuses it so Moonlight captures the application.

LOG="$HOME/.local/share/sunshine-headless.log"
WS="11"

usage() {
    echo "usage: $(basename "$0") steam|heroic|steam-game <appid>" >&2
    exit 2
}

APP="${1:-}"
APPID=""

case "$APP" in
    steam|heroic)
        if [ "$#" -ne 1 ]; then
            usage
        fi
        ;;
    steam-game)
        if [ "$#" -ne 2 ]; then
            usage
        fi
        APPID="$2"
        if [[ ! "$APPID" =~ ^[0-9]+$ ]]; then
            usage
        fi
        ;;
    *)
        usage
        ;;
esac

# 1. Find HEADLESS virtual display; if missing log and exit 1.
HEADLESS=$(hyprctl monitors -j | python3 -c \
    "import sys,json; ms=[m['name'] for m in json.load(sys.stdin) if 'HEADLESS' in m['name']]; print(ms[0] if ms else '')")

if [ -z "$HEADLESS" ]; then
    echo "$(date -Iseconds) No HEADLESS monitor found" >> "$LOG"
    exit 1
fi
echo "$(date -Iseconds) Found HEADLESS monitor: $HEADLESS" >> "$LOG"

# 2. Focus workspace 11.
hyprctl dispatch 'hl.dsp.focus({ workspace="11" })' >/dev/null
echo "$(date -Iseconds) Focused workspace $WS" >> "$LOG"

# 3. Record addresses of windows that already match the target.
record_existing() {
    hyprctl clients -j | python3 -c '
import sys, json
app = sys.argv[1]
appid = sys.argv[2] if len(sys.argv) > 2 else ""
try:
    clients = json.load(sys.stdin)
except Exception:
    clients = []

if app == "steam":
    matches = [c.get("address", "") for c in clients if c.get("class") == "steam" and "Big Picture" in (c.get("title") or "")]
elif app == "heroic":
    matches = [c.get("address", "") for c in clients if (c.get("class") or "").lower() == "heroic"]
elif app == "steam-game":
    matches = [c.get("address", "") for c in clients if c.get("class") == f"steam_app_{appid}"]
else:
    matches = []

print(" ".join(filter(None, matches)))
' "$1" "$2"
}

EXISTING_ADDRS=$(record_existing "$APP" "$APPID")
echo "$(date -Iseconds) Recorded existing $APP windows: ${EXISTING_ADDRS:-none}" >> "$LOG"

# 4. Launch detached.
case "$APP" in
    steam)
        setsid steam steam://open/bigpicture >/dev/null 2>&1 &
        ;;
    heroic)
        setsid heroic --fullscreen >/dev/null 2>&1 &
        ;;
    steam-game)
        setsid steam steam://rungameid/$APPID >/dev/null 2>&1 &
        ;;
esac
echo "$(date -Iseconds) Launched $APP detached" >> "$LOG"

# 5. Poll every 0.5 s, up to 40 s (steam/heroic) or 180 s (steam-game), for a matching window.
find_match() {
    hyprctl clients -j | python3 -c '
import sys, json
app = sys.argv[1]
existing = set(sys.argv[2].split())
appid = sys.argv[3] if len(sys.argv) > 3 else ""

try:
    clients = json.load(sys.stdin)
except Exception:
    clients = []

if app == "steam":
    matches = [c for c in clients if c.get("class") == "steam" and "Big Picture" in (c.get("title") or "")]
elif app == "heroic":
    matches = [c for c in clients if (c.get("class") or "").lower() == "heroic" and c.get("address") not in existing]
elif app == "steam-game":
    matches = [c for c in clients if c.get("class") == f"steam_app_{appid}"]
else:
    matches = []

if matches:
    newest = matches[-1]
    addr = newest.get("address", "")
    fs = newest.get("fullscreen", 0)
    print(f"{addr} {int(fs or 0)}")
' "$1" "$2" "$3"
}

ITERS=80
if [ "$APP" = "steam-game" ]; then
    ITERS=360
fi

MATCH=""
for ((i = 0; i < ITERS; i++)); do
    MATCH=$(find_match "$APP" "$EXISTING_ADDRS" "$APPID")
    if [ -n "$MATCH" ]; then
        break
    fi
    sleep 0.5
done

if [ -z "$MATCH" ]; then
    echo "$(date -Iseconds) Timeout waiting for $APP window" >> "$LOG"
    exit 0
fi

# 6. Move window to workspace 11, toggle fullscreen if needed, and focus.
read -r ADDR FS <<< "$MATCH"
echo "$(date -Iseconds) Matched $APP window: $ADDR (fullscreen=$FS)" >> "$LOG"

hyprctl dispatch "hl.dsp.window.move({ workspace=\"$WS\", window=\"address:$ADDR\", follow=true })" >/dev/null
echo "$(date -Iseconds) Moved $ADDR to workspace $WS" >> "$LOG"

if [ "$FS" -eq 0 ]; then
    hyprctl dispatch "hl.dsp.window.fullscreen({ mode=\"fullscreen\", action=\"toggle\", window=\"address:$ADDR\" })" >/dev/null
    echo "$(date -Iseconds) Toggled fullscreen for $ADDR" >> "$LOG"
fi

hyprctl dispatch "hl.dsp.focus({ window=\"address:$ADDR\" })" >/dev/null
echo "$(date -Iseconds) Focused $ADDR" >> "$LOG"
