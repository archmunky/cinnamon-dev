#!/usr/bin/env bash
# Install this applet into the current user's Cinnamon applets directory.
# Copies everything in this folder except development-only files.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UUID="$(basename "$SRC_DIR")"
DEST_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/cinnamon/applets/$UUID"

if [[ ! -f "$SRC_DIR/metadata.json" ]]; then
    echo "No metadata.json in $SRC_DIR; is this an applet folder?" >&2
    exit 1
fi

# Replace any previous install so removed files don't linger.
rm -rf "$DEST_DIR"
mkdir -p "$DEST_DIR"

shopt -s nullglob   # hidden files are skipped since dotglob is off
for entry in "$SRC_DIR"/*; do
    case "$(basename "$entry")" in
        install.sh|README.md|CLAUDE.md) continue ;;
    esac
    cp -r "$entry" "$DEST_DIR"/
done

echo "Installed $UUID to $DEST_DIR"

# Reload the applet if Cinnamon is running (harmless if it isn't on a panel yet).
if ! command -v dbus-send >/dev/null 2>&1 || ! pgrep -x cinnamon >/dev/null 2>&1; then
    exit 0
fi

# How many copies of this applet are on panels (entries in enabled-applets).
expected_instances() {
    { gsettings get org.cinnamon enabled-applets 2>/dev/null | grep -o ":$UUID:" || true; } | wc -l
}

# How many copies Cinnamon is actually running; empty if it can't be asked.
running_instances() {
    gdbus call --session --dest org.Cinnamon --object-path /org/Cinnamon \
        --method org.Cinnamon.Eval \
        "imports.ui.appletManager.getRunningInstancesForUuid('$UUID').length" 2>/dev/null \
        | sed -n "s/^(true, '\"\{0,1\}\([0-9]*\)\"\{0,1\}')$/\1/p"
}

# Loading is asynchronous: give it up to ~5 s to come back.
wait_for_running() {
    local want=$1 i got
    for i in $(seq 1 10); do
        sleep 0.5
        got=$(running_instances)
        [[ -z "$got" ]] && return 2          # can't check (Eval unavailable)
        (( got >= want )) && return 0
    done
    return 1
}

if ! dbus-send --session --dest=org.Cinnamon.LookingGlass --type=method_call \
        /org/Cinnamon/LookingGlass org.Cinnamon.LookingGlass.ReloadExtension \
        string:"$UUID" string:'APPLET' >/dev/null 2>&1; then
    echo "Could not reload automatically; restart Cinnamon (Ctrl+Alt+Esc)"
    exit 0
fi
echo "Reloaded $UUID in Cinnamon"

want=$(expected_instances)
(( want == 0 )) && exit 0                    # not on a panel; nothing to check

status=0
wait_for_running "$want" || status=$?
if (( status == 2 )); then
    echo "Could not check that the applet restarted; look at the panel"
    exit 0
elif (( status == 1 )); then
    # Seen once: the reload stopped the old copy but never started the new one.
    echo "Applet didn't come back after the reload; retrying with ReloadXlet..."
    dbus-send --session --dest=org.Cinnamon --type=method_call /org/Cinnamon \
        org.Cinnamon.ReloadXlet string:"$UUID" string:'APPLET' >/dev/null 2>&1 || true
    status=0
    wait_for_running "$want" || status=$?
    if (( status == 1 )); then
        echo "Still not running. Check Looking Glass (lg) for errors, or restart Cinnamon" \
             "(Ctrl+Alt+Esc). Don't remove and re-add it: that creates a new instance with default settings." >&2
        exit 1
    fi
fi
echo "Verified $UUID is running ($want instance(s))"
