#!/usr/bin/env bash
# theme-mode-sync: keep the desktop's dark-mode preference in line with the GTK theme.
#
# Cinnamon doesn't set color-scheme for custom themes, so GTK 4/libadwaita apps (and
# anything using the portal) stay dark or light regardless of the chosen theme. This
# watches org.cinnamon.desktop.interface gtk-theme and, on every change, sets:
#   - org.gnome.desktop.interface color-scheme: prefer-dark / default
#   - org.x.apps.portal color-scheme (Linux Mint only): prefer-dark / default
#   - gtk-application-prefer-dark-theme in ~/.config/gtk-3.0/settings.ini: 1 / 0
#   - the Qogir-Netscape titlebar override in ~/.config/gtk-{3,4}.0/gtk.css: added for
#     Qogir-Netscape-* themes, removed for any other theme (GTK applies these files on
#     top of every theme). Other rules in those files are kept.
# A theme counts as dark when its name contains "-Dark" or "-dark".
#
# Started at login by ~/.config/autostart/theme-mode-sync.desktop (see install.sh).
# Run with --once to apply the current theme and exit.
set -uo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
SETTINGS_INI="$CONFIG_DIR/gtk-3.0/settings.ini"
# Installed by install.sh from themes/gtk.css.
OVERRIDE_CSS="${XDG_DATA_HOME:-$HOME/.local/share}/theme-mode-sync/gtk.css"
OVERRIDE_THEMES="Qogir-Netscape-*"     # glob of themes that get the override

# sync_gtk_css add|remove: put the override text in (appended) or take it out
# (verbatim), leaving anything else in each gtk.css alone. A file left empty is deleted.
sync_gtk_css() {
    local mode=$1 gtk
    [[ -f $OVERRIDE_CSS ]] || { echo "theme-mode-sync: $OVERRIDE_CSS missing; titlebars not synced" >&2; return 1; }
    for gtk in gtk-3.0 gtk-4.0; do
        python3 - "$mode" "$CONFIG_DIR/$gtk/gtk.css" "$OVERRIDE_CSS" <<'EOF'
import os, sys
mode, css_path, src_path = sys.argv[1:4]
block = open(src_path, encoding="utf-8").read().strip()
css = open(css_path, encoding="utf-8").read() if os.path.exists(css_path) else ""
has = block in css
if mode == "add" and not has:
    os.makedirs(os.path.dirname(css_path), exist_ok=True)
    rest = css.strip()
    open(css_path, "w", encoding="utf-8").write((rest + "\n\n" if rest else "") + block + "\n")
elif mode == "remove" and has:
    rest = css.replace(block, "", 1).strip()
    if rest:
        open(css_path, "w", encoding="utf-8").write(rest + "\n")
    else:
        os.remove(css_path)
EOF
    done
}

apply() {
    local theme scheme dark
    theme=$(gsettings get org.cinnamon.desktop.interface gtk-theme | tr -d "'")
    if [[ $theme == *-Dark* || $theme == *-dark* ]]; then
        scheme=prefer-dark dark=1
    else
        scheme=default dark=0
    fi

    if [[ $(gsettings get org.gnome.desktop.interface color-scheme) != "'$scheme'" ]]; then
        gsettings set org.gnome.desktop.interface color-scheme "$scheme"
    fi

    # Linux Mint's XDG portal setting (what Flatpak/Electron/browser apps are told).
    if gsettings list-keys org.x.apps.portal 2>/dev/null | grep -qx color-scheme \
        && [[ $(gsettings get org.x.apps.portal color-scheme) != "'$scheme'" ]]; then
        gsettings set org.x.apps.portal color-scheme "$scheme"
    fi

    if [[ -f $SETTINGS_INI ]] && grep -q '^gtk-application-prefer-dark-theme=' "$SETTINGS_INI"; then
        sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$dark/" "$SETTINGS_INI"
    fi

    local titlebars
    # shellcheck disable=SC2053  # OVERRIDE_THEMES is a glob on purpose
    if [[ $theme == $OVERRIDE_THEMES ]]; then
        titlebars=teal; sync_gtk_css add || titlebars=unchanged
    else
        titlebars=theme; sync_gtk_css remove || titlebars=unchanged
    fi
    echo "theme-mode-sync: $theme -> color-scheme=$scheme, gtk3 prefer-dark=$dark, titlebars=$titlebars"
}

if [[ ${1:-} == --once ]]; then
    apply
    exit 0
fi

# One instance per session.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/theme-mode-sync.lock"
flock -n 9 || { echo "theme-mode-sync: already running" >&2; exit 0; }

apply
# 9>&- so the monitor doesn't inherit (and outlive us holding) the lock.
gsettings monitor org.cinnamon.desktop.interface gtk-theme 9>&- | while read -r _; do
    apply
done
