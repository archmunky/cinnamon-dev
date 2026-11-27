#!/usr/bin/env bash
# Install the Qogir-Netscape-Dark and Qogir-Netscape-Light GTK/Cinnamon themes, their
# icon themes and the Bibata-Modern-Classic cursors for the current user, then copy the
# titlebar override gtk.css (dark teal titlebars, used by both variants) for theme-mode-sync,
# which applies it only while a Qogir-Netscape theme is selected. Existing installs are replaced.
# The cursors are skipped if the system already provides them (e.g. Linux Mint).
# Also installs the YaruClassic icon themes (every icons/YaruClassic* folder, including
# the full-color weather icons in YaruClassic/scalable/status), and
# installs theme-mode-sync to ~/.local/bin, starts it, and adds it to autostart.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAMES=(Qogir-Netscape-Dark Qogir-Netscape-Light)

CSS_SRC="$SRC_DIR/themes/gtk.css"
SYNC_SRC="$SRC_DIR/themes/theme-mode-sync.sh"

CURSOR="Bibata-Modern-Classic"
CURSOR_SRC="$SRC_DIR/icons/$CURSOR"

CURSOR_DEST="$HOME/.icons/$CURSOR"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

required=("$CURSOR_SRC/index.theme" "$CSS_SRC" "$SYNC_SRC")
for name in "${NAMES[@]}"; do
    required+=("$SRC_DIR/themes/$name/index.theme" "$SRC_DIR/icons/$name/index.theme")
done

# Every YaruClassic color variant in the repo (base, -dark, -<color>, -<color>-dark).
shopt -s nullglob
YARU_SRCS=("$SRC_DIR"/icons/YaruClassic*/)
shopt -u nullglob
if (( ${#YARU_SRCS[@]} == 0 )); then
    echo "No icons/YaruClassic* folders found; run this from the cinnamon-dev repo." >&2
    exit 1
fi
for src in "${YARU_SRCS[@]}"; do
    required+=("${src%/}/index.theme")
done

for path in "${required[@]}"; do
    if [[ ! -f "$path" ]]; then
        echo "Missing $path; run this from the cinnamon-dev repo." >&2
        exit 1
    fi
done

# Replace whole folders so files removed from the repo don't linger.
install_dir() {
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")"
    rm -rf "$dest"
    cp -a "$src" "$dest"
    echo "Installed $(basename "$src") to $dest"
}

# Install an icon theme to ~/.icons and refresh its cache so the new icons show
# up without a re-login.
install_icon_theme() {
    local src="$1" dest="$HOME/.icons/$(basename "$1")"
    install_dir "$src" "$dest"
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f -q "$dest" || true
    fi
}

for name in "${NAMES[@]}"; do
    install_dir "$SRC_DIR/themes/$name" "$HOME/.themes/$name"
    install_icon_theme "$SRC_DIR/icons/$name"
done

# YaruClassic inherits from Humanity for icons it doesn't ship, so warn if that
# theme is missing. Its full-color weather icons (used by the weather@mockturtl
# applet with symbolic icons off) are vendored in YaruClassic/scalable/status,
# so they don't depend on Humanity.
for src in "${YARU_SRCS[@]}"; do
    install_icon_theme "${src%/}"
done
if [[ ! -f /usr/share/icons/Humanity/index.theme ]]; then
    echo "Warning: Humanity icon theme not found in /usr/share/icons; YaruClassic will be missing some icons (install humanity-icon-theme)." >&2
fi

# Skip the cursors if the distro already ships them (e.g. Linux Mint puts
# Bibata in /usr/share/icons).
system_cursor_dir() {
    local dir
    IFS=: read -ra dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    for dir in "${dirs[@]}"; do
        if [[ -f "$dir/icons/$CURSOR/index.theme" ]]; then
            echo "$dir/icons/$CURSOR"
            return 0
        fi
    done
    return 1
}

if existing="$(system_cursor_dir)"; then
    echo "$CURSOR already installed at $existing; skipping"
else
    install_dir "$CURSOR_SRC" "$CURSOR_DEST"
fi

# theme-mode-sync keeps dark mode and the titlebar override in line with the chosen
# theme: it adds gtk.css to ~/.config/gtk-{3,4}.0 for Qogir-Netscape-* themes and
# removes it for others. It reads the override from a fixed location.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
OVERRIDE_DEST="$DATA_DIR/theme-mode-sync/gtk.css"
mkdir -p "$(dirname "$OVERRIDE_DEST")"
cp -f "$CSS_SRC" "$OVERRIDE_DEST"
echo "Installed titlebar override to $OVERRIDE_DEST"

SYNC_DEST="$HOME/.local/bin/theme-mode-sync"
mkdir -p "$(dirname "$SYNC_DEST")"
install -m 755 "$SYNC_SRC" "$SYNC_DEST"
echo "Installed theme-mode-sync to $SYNC_DEST"

# Start it at every login so theme switches are followed automatically.
AUTOSTART="$CONFIG_DIR/autostart/theme-mode-sync.desktop"
mkdir -p "$(dirname "$AUTOSTART")"
cat > "$AUTOSTART" <<EOF
[Desktop Entry]
Type=Application
Name=Theme mode sync
Comment=Match dark mode and Qogir-Netscape titlebars to the chosen theme
Exec=$SYNC_DEST
X-GNOME-Autostart-enabled=true
NoDisplay=true
EOF
echo "Added $AUTOSTART (starts theme-mode-sync at login)"

# Apply the current theme now, and start the watcher for this session. If one is
# already running, the new copy sees its lock and exits. (An already-running copy
# keeps the old script until next login.)
"$SYNC_DEST" --once
nohup "$SYNC_DEST" >/dev/null 2>&1 &
echo "Started theme-mode-sync for this session"

# Let VS Code open folders: make sure a user copy of its desktop file exists
# and that its MimeType line includes inode/directory.
VSCODE_DESKTOP="com.microsoft.VSCode.desktop"
VSCODE_SYS="/usr/share/applications/$VSCODE_DESKTOP"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
VSCODE_LOCAL="$APPS_DIR/$VSCODE_DESKTOP"

if [[ ! -f "$VSCODE_LOCAL" ]]; then
    if [[ -f "$VSCODE_SYS" ]]; then
        mkdir -p "$APPS_DIR"
        cp "$VSCODE_SYS" "$VSCODE_LOCAL"
        echo "Copied $VSCODE_SYS to $VSCODE_LOCAL"
    else
        echo "$VSCODE_DESKTOP not found in $APPS_DIR or /usr/share/applications; skipping VS Code setup"
    fi
fi

if [[ -f "$VSCODE_LOCAL" ]]; then
    if grep -Eq '^MimeType=(.*;)?inode/directory(;|$)' "$VSCODE_LOCAL"; then
        echo "$VSCODE_LOCAL already handles inode/directory"
    else
        # Append to the first MimeType= line (adding a ';' separator if the line
        # lacks a trailing one), or add the line to [Desktop Entry] if it's missing.
        tmp="$(mktemp)"
        awk '
            !done && /^MimeType=/ {
                if ($0 !~ /;$/ && $0 != "MimeType=") $0 = $0 ";"
                print $0 "inode/directory;"; done = 1; next
            }
            { print }
            END { if (!done) exit 1 }
        ' "$VSCODE_LOCAL" > "$tmp" \
            || awk '{ print } /^\[Desktop Entry\]$/ { print "MimeType=inode/directory;" }' "$VSCODE_LOCAL" > "$tmp"
        cat "$tmp" > "$VSCODE_LOCAL"
        rm -f "$tmp"
        echo "Added inode/directory to MimeType in $VSCODE_LOCAL"
    fi
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database -q "$APPS_DIR" || true
    fi
fi

echo "Done. Select Qogir-Netscape-Dark or Qogir-Netscape-Light in Themes (and restart running apps) if it isn't already active."
echo "The YaruClassic icon themes are available under Themes > Icons."
