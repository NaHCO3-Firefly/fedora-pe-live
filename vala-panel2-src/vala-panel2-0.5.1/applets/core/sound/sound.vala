/*
 * vala-panel
 * Copyright (C) 2015 Konstantin Pugin <ria.freelander@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

using ValaPanel;
using Gtk;

class Sound: Applet
{
    public Sound(ValaPanel.Toplevel toplevel,
                                    GLib.Settings? settings,
                                    string number)
    {
        base(toplevel,settings,number);
    }

    private Gtk.Menu create_menu()
    {
        var menu = new Gtk.Menu();
        menu.append(create_command_item("Network Connections(_W)", "nm-connection-editor"));
        menu.append(create_command_item("Network Setup (TUI)(_P)", "mate-terminal -e nmtui"));
        menu.append(create_command_item("Network Refresh(_R)", "sh -c 'nmcli networking off && sleep 1 && nmcli networking on'"));
        menu.append(new SeparatorMenuItem());
        menu.append(create_description_item("Battery Remain:"));
        battery_item = create_description_item("  - Not detected");
        menu.append(battery_item);
        menu.append(new SeparatorMenuItem());
        menu.append(create_command_item("Input Method Preference(_I)", "fcitx-configtool"));
        menu.append(new SeparatorMenuItem());
        menu.append(create_description_item("Volume Down => Alt + 9"));
        menu.append(create_description_item("Volume Up => Alt + 0"));
        menu.append(new SeparatorMenuItem());
        menu.append(create_command_item("Sound Preference(_S)", "pavucontrol -t 3"));
        menu.show_all();
        return menu;
    }
    private Gtk.MenuItem create_description_item(string name)
    {
        var item = new Gtk.MenuItem.with_mnemonic(_(name));
        item.set_sensitive(false);
        return item;
    }
    private Gtk.MenuItem create_command_item(string name, string command)
    {
        var item = new Gtk.MenuItem.with_mnemonic(_(name) );
        item.activate.connect(()=>{
            run_subprocess_async(command);
        });
        return item;
    }
    private Icon set_icon(string icon_name){
        return new ThemedIcon.with_default_fallbacks(icon_name);
    }

    public override void constructed()
    {
        var button = new MenuButton();
        setup_button(button as Button, img, "");

        button.set_popup(create_menu());
        button.show_all();

        this.add(button);
        this.show_all();

        run_subprocess_async("volctl :");
        timer_set(3000);
        // update_display();
    }

    private bool update_display()
    {
        if (first_launch) {
            first_launch = false;
            /* theme reload handled by apply-system-theme autostart */
        }

        var power = 0;
        if (with_battery) {
            power = int.parse(get_command_output("sh -c \"upower-manager -i | grep 电量剩余 | awk '{print $NF}'\""));
            if (power > 0) {
                battery_percent = power;
                battery_item.set_label("  - " + battery_percent.to_string() + "%");
            } else
                with_battery = false;
        }

        if (with_battery && power <= 15 && last_notification) {
            setup_icon(img, set_icon("unity-battery_empty"), toplevel);
        } else {
            var scale = int.parse(get_command_output("sh -c \"volctl | awk '{print $NF}'\""));
            if (scale >= 70) setup_icon(img, set_icon("audio-volume-high-panel"), toplevel);
            else if (scale >= 30) setup_icon(img, set_icon("audio-volume-medium-panel"), toplevel);
            else if (scale > 0) setup_icon(img, set_icon("audio-volume-low-panel"), toplevel);
            else setup_icon(img, set_icon("audio-volume-low-zero-panel"), toplevel);
        }
        last_notification = !last_notification;
        return true;
    }

    // Utils
    private void run_subprocess_async(string command)
    {
        try {
            GLib.Process.spawn_command_line_async(command);
        } catch (GLib.Error e) {stderr.printf("%s",e.message);}
    }

    private string get_command_output(string command)
    {
        string standard_output;
        GLib.Process.spawn_command_line_sync(command, out standard_output);
        return standard_output;
    }

    private void show_message_box(string message)
    {
        var messagedialog = new Gtk.MessageDialog(null,
                            Gtk.DialogFlags.MODAL,
                            Gtk.MessageType.INFO,
                            Gtk.ButtonsType.OK,
                            message);
        messagedialog.response.connect((dialog, responseid)=>{
            dialog.destroy();
        });
        messagedialog.show();
    }

    private void timer_set(uint microsec)
    {
        if (timer != 0) Source.remove(timer);
        timer = Timeout.add(microsec, update_display);
    }

    Gtk.MenuItem battery_item = null;
    int battery_percent = -1;
    bool with_battery = true;

    uint timer = 0;
    bool first_launch = true;
    bool last_notification = false;
    Image img = new Image();
} // End class

[ModuleInit]
public void g_io_sound_load(GLib.TypeModule module)
{
    // boilerplate - all modules need this
    GLib.IOExtensionPoint.implement(ValaPanel.Applet.EXTENSION_POINT,typeof(Sound),"org.valapanel.sound",10);
}

public void g_io_sound_unload(GLib.IOModule module)
{
    // boilerplate - all modules need this
}
