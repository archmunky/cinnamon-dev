// Settings Menu by Archmunky
// version: 1.0 (2022-07-28)
// License: GPLv3

const UUID = "settings@archmunky";

const Applet = imports.ui.applet;
const Lang = imports.lang;
const St = imports.gi.St;
const PopupMenu = imports.ui.popupMenu;
const Util = imports.misc.util;

const GLib = imports.gi.GLib;
const Gio = imports.gi.Gio;
const Gtk = imports.gi.Gtk;

const Settings = imports.ui.settings;

class CinnamonSettingsApplet extends Applet.TextIconApplet {
    constructor(metadata, orientation, panel_height, instance_id) {

        super(orientation, panel_height, instance_id);
        this.metadata = metadata;
        this.instanceId = instance_id;
        this.setAllowedLayout(Applet.AllowedLayout.BOTH);
        this.on_orientation_changed(orientation);

        // Set panel fields
        this.bindSettings();
        this.setPanelIcon();
        this.setPanelText();

        // Create the menu
        this.menuManager = new PopupMenu.PopupMenuManager(this);
        this.menu = new Applet.AppletPopupMenu(this, orientation);
        this.menuManager.addMenu(this.menu);
        this.section = new PopupMenu.PopupMenuSection();
        this.menu.addMenuItem(this.section);

        // Create the layout
        let boxMain = new St.BoxLayout({ vertical: false });
        this.section.actor.add_actor(boxMain);

        // ----------------------------------------------------------------------------------------------------

        // Appearance Menu
        let appearBox = new St.BoxLayout({  });
        let appearPane = new PopupMenu.PopupMenuSection();
        appearBox.add_actor(appearPane.actor)
        let appearTitle = new PopupMenu.PopupBaseMenuItem({ reactive: false });
        appearPane.addMenuItem(appearTitle);
        appearTitle.addActor(new St.Label({ text: "APPEARANCE" }));
        this.appearSection = new PopupMenu.PopupMenuSection();
        appearPane.actor.add_actor(this.appearSection.actor);
        boxMain.add_actor(appearBox);
        
        this.add_menu_item(this.appearSection, "Backgrounds","cs-backgrounds","cinnamon-settings backgrounds");
        this.add_menu_item(this.appearSection, "Effects","cs-desktop-effects","cinnamon-settings effects");
        this.add_menu_item(this.appearSection, "Fonts","cs-fonts","cinnamon-settings fonts");
        this.add_menu_item(this.appearSection, "Themes","cs-themes","cinnamon-settings themes");

        // ----------------------------------------------------------------------------------------------------

        // Preferences Menu
        let preferBox = new St.BoxLayout({  });
        let preferPane = new PopupMenu.PopupMenuSection();
        preferBox.add_actor(preferPane.actor)
        let preferTitle = new PopupMenu.PopupBaseMenuItem({ reactive: false });
        preferPane.addMenuItem(preferTitle);
        preferTitle.addActor(new St.Label({ text: "PREFERENCES" }));
        this.preferSection = new PopupMenu.PopupMenuSection();
        preferPane.actor.add_actor(this.preferSection.actor);
        boxMain.add_actor(preferBox);
        
        this.add_menu_item(this.preferSection,"Accessibility","cs-universal-access","cinnamon-settings universal-access");
        this.add_menu_item(this.preferSection,"Account details","cs-user","cinnamon-settings user");
        this.add_menu_item(this.preferSection,"Applets","cs-applets","cinnamon-settings applets");
        this.add_menu_item(this.preferSection,"Date and Time","cs-date-time","cinnamon-settings calendar");
        this.add_menu_item(this.preferSection,"Desklets","cs-desklets","cinnamon-settings desklets");
        this.add_menu_item(this.preferSection,"Desktop","cs-desktop","cinnamon-settings desktop");
        this.add_menu_item(this.preferSection,"Extensions","cs-extensions","cinnamon-settings extensions");
        this.add_menu_item(this.preferSection,"General","cs-general","cinnamon-settings general");
        this.add_menu_item(this.preferSection,"Hot Corners","cs-overview","cinnamon-settings hotcorner");
        this.add_menu_item(this.preferSection,"Languages","cs-language","cinnamon-settings mintlocale");
        this.add_menu_item(this.preferSection,"Notifications","cs-notifications","cinnamon-settings notifications");
        this.add_menu_item(this.preferSection,"Online Accounts","cs-online-accounts","cinnamon-settings online-accounts");
        this.add_menu_item(this.preferSection,"Panel","cs-panel","cinnamon-settings panel");
        this.add_menu_item(this.preferSection,"Preferred Applications","cs-default-applications","cinnamon-settings default");
        this.add_menu_item(this.preferSection,"Privacy","cs-privacy","cinnamon-settings privacy");
        this.add_menu_item(this.preferSection,"Screensaver","cs-screensaver","cinnamon-settings screensaver");
        this.add_menu_item(this.preferSection,"Startup Applications","cs-startup-programs","cinnamon-settings startup");
        this.add_menu_item(this.preferSection,"Windows","cs-windows","cinnamon-settings windows");
        this.add_menu_item(this.preferSection,"Window Tiling","cs-tiling","cinnamon-settings tiling");
        this.add_menu_item(this.preferSection,"Workspaces","cs-workspaces","cinnamon-settings workspaces");

        // ----------------------------------------------------------------------------------------------------

        // Hardware Menu
        let hwBox = new St.BoxLayout({  });
        let hwPane = new PopupMenu.PopupMenuSection();
        hwBox.add_actor(hwPane.actor)
        let hwTitle = new PopupMenu.PopupBaseMenuItem({ reactive: false });
        hwPane.addMenuItem(hwTitle);
        hwTitle.addActor(new St.Label({ text: "HARDWARE" }));
        this.hwSection = new PopupMenu.PopupMenuSection();
        hwPane.actor.add_actor(this.hwSection.actor);
        boxMain.add_actor(hwBox);
        
        this.add_menu_item(this.hwSection,"Blueman","cs-bluetooth","blueman-manager");
        this.add_menu_item(this.hwSection,"Bluetooth","cs-bluetooth","blueberry");
        this.add_menu_item(this.hwSection,"Color","cs-color","cinnamon-settings color");
        this.add_menu_item(this.hwSection,"Disks","org.gnome.DiskUtility","gnome-disks ");
        this.add_menu_item(this.hwSection,"Display","cs-display","cinnamon-settings display");
        this.add_menu_item(this.hwSection,"Graphics Tablet","cs-tablet","cinnamon-settings wacom");
        this.add_menu_item(this.hwSection,"Keyboard","cs-keyboard","cinnamon-settings keyboard");
        this.add_menu_item(this.hwSection,"Mouse and Touchpad","cs-mouse","cinnamon-settings mouse");
        this.add_menu_item(this.hwSection,"Network","cs-network","cinnamon-settings network");
        this.add_menu_item(this.hwSection,"Power Management","cs-power","cinnamon-settings power");
        this.add_menu_item(this.hwSection,"Printers","cs-printer","system-config-printer");
        this.add_menu_item(this.hwSection,"Sound","cs-sound","cinnamon-settings sound");
        this.add_menu_item(this.hwSection,"System Info","cs-details","cinnamon-settings info");

        // ----------------------------------------------------------------------------------------------------

        // Administration Menu
        let admBox = new St.BoxLayout({  });
        let admPane = new PopupMenu.PopupMenuSection();
        admBox.add_actor(admPane.actor)
        let admTitle = new PopupMenu.PopupBaseMenuItem({ reactive: false });
        admPane.addMenuItem(admTitle);
        admTitle.addActor(new St.Label({ text: "ADMINISTRATION" }));
        this.admSection = new PopupMenu.PopupMenuSection();
        admPane.actor.add_actor(this.admSection.actor);
        boxMain.add_actor(admBox);
        
        this.add_menu_item(this.admSection,"Firewall","cs-firewall","firewall-config");
        this.add_menu_item(this.admSection,"Login Window","cs-login","pkexec lightdm-settings");
        this.add_menu_item(this.admSection,"Package Management","cs-sources","dnfdragora");
        this.add_menu_item(this.admSection,"Users and Groups","cs-user-accounts","cinnamon-settings-users");

    }

    // ********************************************************************************************************

    add_menu_item(menu, name,icon,command) {
        let item = new PopupMenu.PopupIconMenuItem(_(name), icon, St.IconType.FULLCOLOR);
        item.connect('activate', Lang.bind(this, function() {
            Util.spawnCommandLine(command);
            this.menu.toggle();
        }));
        menu.addMenuItem(item);
    }
    
    bindSettings() {
        this.settings = new Settings.AppletSettings(this, this.metadata.uuid, this.instanceId);
        //this.settings.bindProperty(Settings.BindingDirection.IN, "panelIcon", "panelIcon", this.setPanelIcon);
        this.settings.bindProperty(Settings.BindingDirection.IN, "panelText", "panelText", this.setPanelText);
        //this.settings.bindProperty(Settings.BindingDirection.IN, "iconSize", "iconSize", this.buildMenu);
    }

    setPanelIcon() {
        // if ( this.panelIcon == "" ||
        //    ( GLib.path_is_absolute(this.panelIcon) &&
        //      GLib.file_test(this.panelIcon, GLib.FileTest.EXISTS) ) ) {
        //     if ( this.panelIcon.search("-symbolic.svg") == -1 ) this.set_applet_icon_path(this.panelIcon);
        //     else this.set_applet_icon_symbolic_path(this.panelIcon);
        // }
        // else if ( icon_exists(this.panelIcon) ) {
        //     if ( this.panelIcon.search("-symbolic") != -1 ) this.set_applet_icon_symbolic_name(this.panelIcon);
        //     else this.set_applet_icon_name(this.panelIcon);
        // }
        // else this.set_applet_icon_name("folder");
        this.set_applet_icon_symbolic_name("applications-system-symbolic");
    }

    setPanelText() {
        if ( this.panelText ) this.set_applet_label(this.panelText);
        else this.set_applet_label("");
    }

    on_orientation_changed(orientation) {
        this.orientation = orientation;
        if (orientation == St.Side.LEFT || orientation == St.Side.RIGHT) {
            this.hide_applet_label(true);
        }
        else {
            this.hide_applet_label(false);
        }
    }

    on_applet_clicked(event) {
        this.menu.toggle();
    }

    on_applet_removed_from_panel() {
        this.settings.finalize();
    }
}

function main(metadata, orientation, panel_height, instance_id) {
    return new CinnamonSettingsApplet(metadata, orientation, panel_height, instance_id);
}
