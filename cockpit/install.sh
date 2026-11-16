#!/usr/bin/env bash
# Install the Cockpit Dracula theme and the live login background (needs sudo).
#   - /usr/share/cockpit/branding/<ID>/   login page: Dracula + wallpaper (branding.css)
#   - /usr/local/bin/cockpit-dracula-apply + pacman hook: Dracula tokens in every page
#   - /var/lib/cockpit-login-bg/          wallpaper copy, owned by $USER
#   - systemd user units cockpit-login-bg.{path,service}: follow Noctalia wallpaper changes
#
# Usage: cockpit/install.sh [--remove]
# Pick Style > Dark in Cockpit's session menu (or Auto with a dark browser).

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES="$(dirname "$HERE")"
ID="$(. /etc/os-release && echo "$ID")"
BRANDING="/usr/share/cockpit/branding/$ID"
BG_DIR=/var/lib/cockpit-login-bg
UNITS="$HOME/.config/systemd/user"

if [ "${1:-}" = "--remove" ]; then
    systemctl --user disable --now cockpit-login-bg.path cockpit-login-bg.service 2>/dev/null || true
    rm -f "$UNITS/cockpit-login-bg.path" "$UNITS/cockpit-login-bg.service" "$HOME/.local/bin/cockpit-login-bg"
    systemctl --user daemon-reload
    sudo /usr/local/bin/cockpit-dracula-apply --remove || true
    sudo rm -rf "$BRANDING" "$BG_DIR" /usr/local/share/cockpit-dracula \
        /usr/local/bin/cockpit-dracula-apply /etc/pacman.d/hooks/95-cockpit-dracula.hook
    echo "cockpit-dracula removed"
    exit 0
fi

# --- root part ---------------------------------------------------------------
# Branding dir for this distro ID: not owned by any package, survives upgrades.
# If a package ever ships $BRANDING, this overwrites its branding.css.
sudo install -d -m 755 "$BRANDING" /usr/local/share/cockpit-dracula /etc/pacman.d/hooks
sudo install -m 644 "$HERE/branding/branding.css" "$BRANDING/branding.css"
logo=/usr/share/icons/cachyos.svg
[ -f "$logo" ] || logo=/usr/share/pixmaps/archlinux-logo.svg
sudo ln -sfn "$logo" "$BRANDING/logo.svg"
sudo ln -sfn "$BG_DIR/login-bg.jpg" "$BRANDING/login-bg.jpg"

sudo install -d -m 755 -o "$USER" -g "$(id -gn)" "$BG_DIR"

sudo install -m 644 "$HERE/dracula-theme.css" /usr/local/share/cockpit-dracula/dracula-theme.css
sudo install -m 755 "$HERE/cockpit-dracula-apply" /usr/local/bin/cockpit-dracula-apply
sudo install -m 644 "$HERE/95-cockpit-dracula.hook" /etc/pacman.d/hooks/95-cockpit-dracula.hook
sudo /usr/local/bin/cockpit-dracula-apply

# --- user part ---------------------------------------------------------------
mkdir -p "$UNITS" "$HOME/.local/bin"
ln -sfn "$DOTFILES/bin/cockpit-login-bg" "$HOME/.local/bin/cockpit-login-bg"
for u in cockpit-login-bg.path cockpit-login-bg.service; do
    ln -sfn "$DOTFILES/config/systemd-user/$u" "$UNITS/$u"
done
systemctl --user daemon-reload
systemctl --user enable --now cockpit-login-bg.path
systemctl --user enable cockpit-login-bg.service
systemctl --user start cockpit-login-bg.service

# cockpit-ws looks up branding dirs only at startup; the patched terminal also needs it.
sudo systemctl try-restart cockpit.service
echo "cockpit-dracula installed, cockpit.service restarted. Reload Cockpit with Ctrl+Shift+R, then pick Style > Dark."
