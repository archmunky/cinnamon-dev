#!/usr/bin/env bash
# Undo the Qogir-Netscape titlebar override so other themes look normal again.
#
# install.sh copies themes/gtk.css (dark teal titlebars) into ~/.config/gtk-3.0 and
# ~/.config/gtk-4.0. GTK applies those files on top of *every* theme, so the teal
# titlebars stay after switching away from Qogir-Netscape. (The teal panel lives in
# the theme's own cinnamon.css and already changes with the Cinnamon theme.)
#
# For each user gtk.css:
#   - identical to themes/gtk.css            -> deleted
#   - contains the override plus other rules -> override removed, the rest kept
#                                               (original saved as gtk.css.bak)
#   - doesn't contain the override           -> left alone
#
# theme-mode-sync (installed and autostarted by the top-level install.sh) now does this
# automatically on every theme switch; this script is for when it isn't running.
# Re-run the top-level install.sh to put the override back.
# Running GTK apps keep the old titlebars until restarted.
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CSS_SRC="$SRC_DIR/gtk.css"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ ! -f "$CSS_SRC" ]]; then
    echo "Missing $CSS_SRC; run this from the cinnamon-dev repo." >&2
    exit 1
fi

for gtk in gtk-3.0 gtk-4.0; do
    css="$CONFIG_DIR/$gtk/gtk.css"
    if [[ ! -f "$css" ]]; then
        echo "$css: not present; nothing to do"
        continue
    fi

    if cmp -s "$css" "$CSS_SRC"; then
        rm -f "$css"
        echo "$css: removed (it only had the Qogir-Netscape titlebar override)"
        continue
    fi

    # Remove the override text verbatim, keeping anything else the user added.
    if python3 - "$css" "$CSS_SRC" <<'EOF'
import sys
css_path, src_path = sys.argv[1], sys.argv[2]
css = open(css_path, encoding="utf-8").read()
block = open(src_path, encoding="utf-8").read().strip()
if block not in css:
    sys.exit(1)
rest = css.replace(block, "", 1).strip()
open(css_path + ".bak", "w", encoding="utf-8").write(css)
open(css_path, "w", encoding="utf-8").write(rest + "\n" if rest else "")
EOF
    then
        if [[ -s "$css" ]]; then
            echo "$css: removed the override, kept your other rules (backup: $css.bak)"
        else
            rm -f "$css"
            echo "$css: removed (backup: $css.bak)"
        fi
    else
        echo "$css: doesn't contain the Qogir-Netscape override; left unchanged"
    fi
done

echo "Done. Restart running apps to see the theme's normal titlebars."
