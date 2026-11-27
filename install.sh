#!/usr/bin/env bash
# Install the Qogir-Netscape-Dark and Qogir-Netscape-Light GTK/Cinnamon themes, their
# icon themes and the Bibata-Modern-Classic cursors for the current user. Existing installs
# are replaced.
# The cursors are skipped if the system already provides them (e.g. Linux Mint).
# Also installs the YaruClassic icon themes (every icons/YaruClassic* folder, including
# the full-color weather icons in YaruClassic/scalable/status), and installs show_colors
# (accent-colored panel/titlebars on demand) to ~/.local/bin. An older theme-mode-sync
# install (watcher, autostart entry, titlebar override) is removed.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAMES=(Qogir-Netscape-Dark Qogir-Netscape-Light)

COLORS_SRC="$SRC_DIR/themes/show_colors.sh"

CURSOR="Bibata-Modern-Classic"
CURSOR_SRC="$SRC_DIR/icons/$CURSOR"

CURSOR_DEST="$HOME/.icons/$CURSOR"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

required=("$CURSOR_SRC/index.theme" "$COLORS_SRC")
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
# The new copy is built beside the old one and swapped in with two renames, so the
# folder is never missing or half-copied while it's in use (e.g. an applet looking up
# icons mid-install would otherwise fall back to its "missing" icon until it refreshes).
# An optional command is run on the staged copy before the swap.
install_dir() {
    local src="$1" dest="$2" prepare="${3:-}"
    local parent base new old
    parent="$(dirname "$dest")"
    base="$(basename "$dest")"
    new="$parent/.$base.new"
    old="$parent/.$base.old"
    mkdir -p "$parent"
    rm -rf "$new" "$old"   # leftovers from an interrupted run
    cp -a "$src" "$new"
    if [[ -n $prepare ]]; then "$prepare" "$new"; fi
    if [[ -e $dest ]]; then mv -T "$dest" "$old"; fi
    mv -T "$new" "$dest"
    rm -rf "$old"
    echo "Installed $(basename "$src") to $dest"
}

# Install an icon theme to ~/.icons and refresh its cache so the new icons show
# up without a re-login.
update_icon_cache() {
    if command -v gtk-update-icon-cache >/dev/null 2>&1; then
        gtk-update-icon-cache -f -q "$1" || true
    fi
}

install_icon_theme() {
    install_dir "$1" "$HOME/.icons/$(basename "$1")" update_icon_cache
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

# show_colors replaces theme-mode-sync: remove the old watcher, its autostart entry and
# the teal titlebar override it put in ~/.config/gtk-{3,4}.0/gtk.css.
OLD_SYNC_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/theme-mode-sync"
pkill -f "$HOME/.local/bin/theme-mode-sync" 2>/dev/null || true
rm -f "$HOME/.local/bin/theme-mode-sync" "$CONFIG_DIR/autostart/theme-mode-sync.desktop"
if [[ -f $OLD_SYNC_DIR/gtk.css ]]; then
    for gtk in gtk-3.0 gtk-4.0; do
        python3 - "$CONFIG_DIR/$gtk/gtk.css" "$OLD_SYNC_DIR/gtk.css" <<'EOF'
import os, sys
css_path, src_path = sys.argv[1:3]
block = open(src_path, encoding="utf-8").read().strip()
css = open(css_path, encoding="utf-8").read() if os.path.exists(css_path) else ""
if block in css:
    rest = css.replace(block, "", 1).strip()
    if rest:
        open(css_path, "w", encoding="utf-8").write(rest + "\n")
    else:
        os.remove(css_path)
EOF
    done
    rm -f "$OLD_SYNC_DIR/gtk.css"
    rmdir "$OLD_SYNC_DIR" 2>/dev/null || true
    echo "Removed the old theme-mode-sync watcher and titlebar override"
fi

COLORS_DEST="$HOME/.local/bin/show_colors.sh"
mkdir -p "$(dirname "$COLORS_DEST")"
install -m 755 "$COLORS_SRC" "$COLORS_DEST"
echo "Installed show_colors to $COLORS_DEST (run it with -h for options)"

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

echo "The YaruClassic icon themes are available under Themes > Icons."
