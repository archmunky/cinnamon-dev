#!/usr/bin/env bash
# show_colors: color the Cinnamon panel and/or GTK titlebars with the current theme's
# accent color (or a color from the wallpaper), or put them back to the theme's own colors.
#
#   show_colors.sh -n               both back to normal (no accent color)
#   show_colors.sh -b               both set to the accent color
#   show_colors.sh -p yes|no        panel: accent color / normal
#   show_colors.sh -t yes|no        titlebars: accent color / normal
#   (-p and -t can be given together, e.g. -p yes -t no)
#   add -w [N] to use the wallpaper's Nth most common color instead (default 1),
#   e.g. -b -w or -b -w 2; the colors to choose from are listed when it runs
#   add -d [PCT] to darken the color by PCT percent (default 20), e.g. -b -w 2 -d 30
#
# The accent color is the active GTK theme's theme_selected_bg_color (falling back to
# selected_bg_color, accent_bg_color or accent_color), read from its gtk-3.0/gtk.css.
# With -w the wallpaper is reduced to 8 colors, near-black, near-white and greyish ones
# are dropped (unless nothing else is left), and the rest are ranked by how much of the
# image they cover: -w 1 is the most common, -w 2 the next, and so on.
# -d scales the color's red, green and blue toward black, so -d 20 keeps 80% of each.
# The text on the panel and titlebars is white or near-black, whichever has the higher
# contrast (WCAG) against the final color.
#
# Titlebars: a marked block in ~/.config/gtk-3.0/gtk.css and ~/.config/gtk-4.0/gtk.css.
#   Cinnamon's window manager draws most titlebars from these, but GTK reads them only
#   at startup, so when they change Cinnamon is restarted (X11 keeps all windows open).
#   Apps that draw their own titlebars (Calculator, libadwaita apps) need restarting too.
# Panel: a marked block appended to the active Cinnamon theme's cinnamon.css, then the
#   Cinnamon theme is reloaded. A theme from /usr/share/themes is first copied to
#   ~/.themes (and that copy is deleted again when the panel color is removed).
# Only the marked blocks are touched; any other rules in those files are kept. The
# colors are fixed when the script runs: run it again after changing theme.
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
THEME_DIRS=("$HOME/.themes" "$DATA_DIR/themes" /usr/local/share/themes /usr/share/themes)
COPY_MARKER=".show_colors-copy"   # marks a ~/.themes copy this script made

usage() {
    sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
    exit "${1:-0}"
}

die() { echo "show_colors: $*" >&2; exit 1; }

# find_theme NAME SUBPATH: print the first theme dir named NAME that has SUBPATH.
find_theme() {
    local dir
    for dir in "${THEME_DIRS[@]}"; do
        if [[ -f "$dir/$1/$2" ]]; then echo "$dir/$1"; return 0; fi
    done
    return 1
}

# accent_color: print the active GTK theme's accent color as #rrggbb.
accent_color() {
    local theme dir
    theme=$(gsettings get org.cinnamon.desktop.interface gtk-theme | tr -d "'")
    dir=$(find_theme "$theme" gtk-3.0/gtk.css) || die "can't find GTK theme '$theme'"
    python3 - "$dir/gtk-3.0/gtk.css" <<'EOF' || die "no accent color found in $dir/gtk-3.0/gtk.css"
import re, sys
css = open(sys.argv[1], encoding="utf-8").read()
defs = dict(re.findall(r"@define-color\s+([\w-]+)\s+([^;]+);", css))

def to_hex(value, depth=0):
    value = value.strip()
    if value.startswith("@") and depth < 10:
        ref = defs.get(value[1:])
        return to_hex(ref, depth + 1) if ref else None
    m = re.fullmatch(r"#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})", value)
    if m:
        h = m.group(1)
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        return "#" + h.lower()
    m = re.fullmatch(r"rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,[^)]*)?\)", value)
    if m:
        return "#" + "".join(f"{min(int(c), 255):02x}" for c in m.groups())
    return None

for name in ("theme_selected_bg_color", "selected_bg_color", "accent_bg_color", "accent_color"):
    if name in defs and (color := to_hex(defs[name])):
        print(color)
        sys.exit(0)
sys.exit(1)
EOF
}

# wallpaper_color N: print the Nth most common usable color in the current wallpaper as
# #rrggbb, and list all the choices on stderr.
wallpaper_color() {
    local uri path
    uri=$(gsettings get org.cinnamon.desktop.background picture-uri | tr -d "'")
    [[ -n $uri ]] || die "no wallpaper is set"
    path=$(python3 -c 'import sys, urllib.parse as u; p = u.urlparse(sys.argv[1]); print(u.unquote(p.path) if p.scheme in ("file", "") else "")' "$uri")
    [[ -n $path && -f $path ]] || die "can't find the wallpaper file ($uri)"
    python3 - "$path" "$1" <<'EOF' || exit 1
import colorsys, sys
from PIL import Image
path, n = sys.argv[1], int(sys.argv[2])
try:
    im = Image.open(path).convert("RGB")
except OSError as e:
    sys.exit(f"show_colors: couldn't read the wallpaper: {e}")
im.thumbnail((200, 200))
q = im.quantize(8, method=Image.Quantize.MEDIANCUT)
pal = q.getpalette()
total = q.width * q.height
colors = [(tuple(pal[i * 3:i * 3 + 3]), count / total)
          for count, i in sorted(q.getcolors(), reverse=True)]

def usable(rgb):
    _, light, sat = colorsys.rgb_to_hls(*(c / 255 for c in rgb))
    return 0.15 <= light <= 0.85 and sat >= 0.25

choices = [c for c in colors if usable(c[0])] or colors[:1]
hexes = ["#%02x%02x%02x" % rgb for rgb, _ in choices]
listing = "  ".join(f"{i}: {h} ({share:.0%})" for i, (h, (_, share)) in enumerate(zip(hexes, choices), 1))
print(f"Wallpaper colors  {listing}", file=sys.stderr)
if n > len(choices):
    sys.exit(f"show_colors: -w {n}: this wallpaper only has {len(choices)} usable color(s)")
print(hexes[n - 1])
EOF
}

# darken #rrggbb PCT: scale the color toward black by PCT percent.
darken() {
    local hex=${1#\#} keep=$((100 - $2))
    printf '#%02x%02x%02x\n' $((16#${hex:0:2} * keep / 100)) \
        $((16#${hex:2:2} * keep / 100)) $((16#${hex:4:2} * keep / 100))
}

# text_color #rrggbb: white or near-black (#1a1a1a), whichever has the higher WCAG
# contrast ratio against that background.
text_color() {
    python3 -c '
import sys
def lum(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    c = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
bg = lum(sys.argv[1])
white = (1.05) / (bg + 0.05)
dark = (bg + 0.05) / (lum("#1a1a1a") + 0.05)
print("#ffffff" if white >= dark else "#1a1a1a")
' "$1"
}

# set_block FILE ID [CONTENT]: replace the "show_colors:ID" block in FILE with CONTENT,
# or remove it when CONTENT is empty. Prints "changed" if the file was modified.
# delete_empty=1 removes a file left empty.
set_block() {
    python3 - "$1" "$2" "${3:-}" "${4:-0}" <<'EOF'
import os, re, sys
path, ident, content, delete_empty = sys.argv[1], sys.argv[2], sys.argv[3].strip(), sys.argv[4] == "1"
begin, end = f"/* show_colors:{ident} begin */", f"/* show_colors:{ident} end */"
old = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
rest = re.sub(r"\n*" + re.escape(begin) + r".*?" + re.escape(end) + r"\n?", "\n", old, flags=re.S).strip()
new = rest
if content:
    new = (rest + "\n\n" if rest else "") + f"{begin}\n{content}\n{end}"
new = new + "\n" if new else ""
if new == old:
    sys.exit(0)
if not new and delete_empty:
    os.remove(path)
else:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w", encoding="utf-8").write(new)
print("changed")
EOF
}

titlebars() {   # titlebars yes|no
    local css="" gtk bg fg changed=""
    if [[ $1 == yes ]]; then
        bg=$ACCENT fg=$(text_color "$ACCENT")
        css="headerbar, .titlebar,
headerbar:backdrop, .titlebar:backdrop {
  background-color: $bg;
  background-image: none;
  border-color: $bg;
  box-shadow: none;
  color: $fg;
}
headerbar:backdrop, .titlebar:backdrop { color: alpha($fg, 0.7); }"
    fi
    for gtk in gtk-3.0 gtk-4.0; do
        changed+=$(set_block "$CONFIG_DIR/$gtk/gtk.css" titlebar "$css" 1)
    done
    [[ -z $changed ]] || RESTART=1
    if [[ $1 == yes ]]; then echo "Titlebars: $ACCENT"; else echo "Titlebars: theme default"; fi
}

# restart_cinnamon: GTK reads ~/.config/gtk-3.0/gtk.css only at startup, and Cinnamon's
# window manager draws most titlebars from it, so Cinnamon has to restart to show a change.
# On X11 that keeps all windows open; on Wayland it would end the session, so just say so.
restart_cinnamon() {
    if [[ ${XDG_SESSION_TYPE:-} == x11 ]] \
        && gdbus call --session --dest org.Cinnamon --object-path /org/Cinnamon \
            --method org.Cinnamon.Eval 'global.reexec_self()' >/dev/null 2>&1; then
        echo "Restarted Cinnamon to apply the titlebar colors. Apps that draw their own titlebars need restarting too."
    else
        echo "Log out and back in (or restart Cinnamon with Ctrl+Alt+Esc) to apply the titlebar colors."
    fi
}

panel() {   # panel yes|no
    local theme dir css="" changed
    theme=$(gsettings get org.cinnamon.theme name | tr -d "'")
    if [[ -z $theme || $theme == cinnamon ]]; then
        [[ $1 == no ]] && { echo "Panel: theme default"; return 0; }
        die "the built-in Cinnamon theme can't be changed; pick a theme in Themes > Desktop first"
    fi
    dir=$(find_theme "$theme" cinnamon/cinnamon.css) || die "can't find Cinnamon theme '$theme'"

    if [[ $1 == yes ]]; then
        if [[ $dir != "$HOME/.themes/$theme" && ! -w $dir/cinnamon/cinnamon.css ]]; then
            # Shadow the system theme with a user copy we're allowed to edit.
            mkdir -p "$HOME/.themes/$theme"
            cp -a "$dir/cinnamon" "$HOME/.themes/$theme/"
            touch "$HOME/.themes/$theme/$COPY_MARKER"
            dir="$HOME/.themes/$theme"
            echo "Copied the '$theme' Cinnamon theme to $dir so it can be edited"
        fi
        css=".panel-top, .panel-bottom, .panel-left, .panel-right {
  background-color: $ACCENT;
  background-gradient-direction: none;
  background-image: none;
  color: $(text_color "$ACCENT");
}"
    fi

    changed=$(set_block "$dir/cinnamon/cinnamon.css" panel "$css" 0)

    if [[ $1 == no && -f $dir/$COPY_MARKER ]]; then
        rm -rf "$dir"
        changed=changed
        echo "Removed the copy of the '$theme' Cinnamon theme from $dir"
    fi

    if [[ -n $changed ]]; then
        gdbus call --session --dest org.Cinnamon --object-path /org/Cinnamon \
            --method org.Cinnamon.ReloadTheme >/dev/null 2>&1 \
            || echo "show_colors: couldn't reload the Cinnamon theme; restart Cinnamon to see the change" >&2
    fi
    if [[ $1 == yes ]]; then echo "Panel: $ACCENT"; else echo "Panel: theme default"; fi
}

PANEL="" TITLE="" NORMAL=0 BOTH=0 WALLPAPER=0 WALLPAPER_N=1 DARKEN=0 RESTART=0
yesno() {
    case ${1,,} in
        yes|y) echo yes ;;
        no|n) echo no ;;
        *) echo "show_colors: -$2 takes yes or no, not '$1'" >&2; usage 1 ;;
    esac
}
# opt_number: if the next argument is a number, print it and skip over it, so options
# like -w and -d can take an optional number (getopts can't do that itself).
# Called without $( ) so the OPTIND change sticks; the value is left in OPTNUM.
opt_number() {
    OPTNUM=""
    if [[ ${!OPTIND:-} =~ ^[0-9]+$ ]]; then
        OPTNUM=$((10#${!OPTIND})); OPTIND=$((OPTIND + 1))
    fi
}
while getopts ":nbwdp:t:h" opt; do
    case $opt in
        n) NORMAL=1 ;;
        b) BOTH=1 ;;
        w)  WALLPAPER=1; opt_number "$@"
            if [[ -n $OPTNUM ]]; then
                (( OPTNUM >= 1 )) || { echo "show_colors: -w takes a number from 1 up" >&2; usage 1; }
                WALLPAPER_N=$OPTNUM
            fi ;;
        d)  DARKEN=20; opt_number "$@"
            if [[ -n $OPTNUM ]]; then
                (( OPTNUM >= 1 && OPTNUM <= 90 )) || { echo "show_colors: -d takes a percentage from 1 to 90" >&2; usage 1; }
                DARKEN=$OPTNUM
            fi ;;
        p) PANEL=$(yesno "$OPTARG" p) ;;
        t) TITLE=$(yesno "$OPTARG" t) ;;
        h) usage 0 ;;
        :) echo "show_colors: -$OPTARG needs yes or no" >&2; usage 1 ;;
        *) echo "show_colors: unknown option -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))
(( $# == 0 )) || { echo "show_colors: unexpected argument '$1'" >&2; usage 1; }

if (( NORMAL + BOTH > 1 )) || { (( NORMAL || BOTH )) && [[ -n $PANEL$TITLE ]]; }; then
    echo "show_colors: use -n or -b on their own" >&2; usage 1
fi
if (( NORMAL )); then PANEL=no TITLE=no; fi
if (( BOTH )); then PANEL=yes TITLE=yes; fi
[[ -n $PANEL$TITLE ]] || usage 1

ACCENT=""
if [[ $PANEL == yes || $TITLE == yes ]]; then
    if (( WALLPAPER )); then ACCENT=$(wallpaper_color "$WALLPAPER_N"); else ACCENT=$(accent_color); fi
    if (( DARKEN )); then
        echo "Darkened $ACCENT by $DARKEN%"
        ACCENT=$(darken "$ACCENT" "$DARKEN")
    fi
elif (( WALLPAPER || DARKEN )); then
    echo "show_colors: -w and -d only apply when setting a color (-b, -p yes or -t yes)" >&2; usage 1
fi

[[ -z $TITLE ]] || titlebars "$TITLE"
[[ -z $PANEL ]] || panel "$PANEL"
(( ! RESTART )) || restart_cinnamon
