# Settings Menu (settings@archmunky)

Cinnamon panel applet that opens a single wide menu with shortcuts to
individual settings pages, so you don't have to go through System Settings.

The menu has four columns:

| Column | Opens |
|---|---|
| **Appearance** | Backgrounds, Effects, Fonts, Themes |
| **Preferences** | Accessibility, Account details, Applets, Date and Time, Desklets, Desktop, Extensions, General, Hot Corners, Languages, Notifications, Online Accounts, Panel, Preferred Applications, Privacy, Screensaver, Startup Applications, Windows, Window Tiling, Workspaces |
| **Hardware** | Blueman, Bluetooth, Color, Disks, Display, Graphics Tablet, Keyboard, Mouse and Touchpad, Network, Power Management, Printers, Sound, System Info |
| **Administration** | Firewall, Login Window, Package Management, Users and Groups |

Most entries run `cinnamon-settings <module>`. A few launch separate programs,
and do nothing if that program isn't installed:

| Entry | Program |
|---|---|
| Blueman | `blueman-manager` |
| Bluetooth | `blueberry` |
| Disks | `gnome-disks` |
| Printers | `system-config-printer` |
| Firewall | `firewall-config` |
| Login Window | `pkexec lightdm-settings` |
| Package Management | `dnfdragora` (Fedora) |
| Users and Groups | `cinnamon-settings-users` |

The menu is fixed in `applet.js`; to add or remove an entry, edit the
`add_menu_item(...)` calls there.

## Settings

- **Panel text**: the label next to the icon (default `Settings`). Leave it
  empty for icon only. The label is hidden on vertical panels.

## Install

```bash
./install.sh
```

Then right-click the panel → **Applets** → find **Settings Menu** → **+** to add it.
