import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

import * as Meter from './meter.js';

export default class ClaudemeterExtension extends Extension {
    enable() {
        this._button = new PanelMenu.Button(0.0, 'claudemeter');
        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._ring = new St.DrawingArea({style: 'width: 16px; height: 16px;', y_align: Clutter.ActorAlign.CENTER});
        this._label = new St.Label({y_align: Clutter.ActorAlign.CENTER});
        this._ring.connect('repaint', area => this._paint(area));
        box.add_child(this._ring);
        box.add_child(this._label);
        this._button.add_child(box);
        this._values = Meter.ROWS.map(name => this._row(name));
        this._button.menu.connect('open-state-changed', (menu, open) => {
            if (open)
                this._refresh();
        });
        Main.panel.addToStatusArea('claudemeter', this._button);

        this._show(Meter.NONE);
        this._refresh();
        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 30, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
    }

    disable() {
        GLib.source_remove(this._timer);
        this._button.destroy();
        this._button = this._ring = this._label = this._values = this._meter = null;
    }

    _paint(area) {
        const cr = area.get_context();
        const [w, h] = area.get_surface_size();
        const s = St.ThemeContext.get_for_stage(global.stage).scale_factor;
        const r = Math.min(w, h) / 2 - 1.5 * s, top = -Math.PI / 2, m = this._meter;
        cr.setLineWidth(2.5 * s);
        cr.setLineCap(1);  // round
        cr.setSourceRGBA(1, 1, 1, 0.25);
        cr.arc(w / 2, h / 2, r, 0, 2 * Math.PI);
        cr.stroke();
        if (m.used > 0) {
            cr.setSourceRGBA(...Meter.rgb(Meter.COLORS[m.level]), 1);
            cr.arc(w / 2, h / 2, r, top, top + 2 * Math.PI * Math.min(m.used, 100) / 100);
            cr.stroke();
        }
        if (m.pace !== null) {
            const a = top + 2 * Math.PI * m.pace / 100;
            cr.setSourceRGBA(1, 1, 1, 1);
            cr.arc(w / 2 + r * Math.cos(a), h / 2 + r * Math.sin(a), 1.5 * s, 0, 2 * Math.PI);
            cr.fill();
        }
        cr.$dispose();
    }

    _show(m) {
        this._meter = m;
        this._label.clutter_text.set_markup(m.label);
        m.values.forEach((v, i) => {
            this._values[i].text = v;
        });
        this._values[0].style = `color: ${Meter.COLORS[m.level]}`;
        this._ring.queue_repaint();
    }

    _refresh() {
        const file = Gio.File.new_for_path(GLib.build_filenamev([GLib.get_home_dir(), '.cache', Meter.FILE]));
        file.load_contents_async(null, (f, res) => {
            if (!this._button)
                return;
            try {
                this._show(Meter.read(new TextDecoder().decode(f.load_contents_finish(res)[1]), Date.now() / 1000));
            } catch (e) {
                this._show(Meter.NONE);
            }
        });
    }

    _row(name) {
        const item = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false});
        const value = new St.Label({x_expand: true, x_align: Clutter.ActorAlign.END});
        item.remove_style_class_name('popup-inactive-menu-item');
        item.add_child(new St.Label({text: name, opacity: 150}));
        item.add_child(value);
        this._button.menu.addMenuItem(item);
        return value;
    }
}
