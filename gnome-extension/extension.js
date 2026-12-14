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
        this._controls();
        this._button.menu.connect('open-state-changed', (menu, open) => {
            if (open) {
                this._mark(this._configured());
                this._run(['fetch']);
            }
        });
        Main.panel.addToStatusArea('claudemeter', this._button);

        this._show(Meter.NONE);
        this._run(['fetch']);
        // fetch asks Anthropic only once the copy is older than the interval.
        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 60, () => {
            this._run(['fetch']);
            return GLib.SOURCE_CONTINUE;
        });
    }

    disable() {
        GLib.source_remove(this._timer);
        this._button.destroy();
        this._button = this._ring = this._label = this._values = this._meter = this._every = this._choices = null;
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
        const file = Gio.File.new_for_path(GLib.build_filenamev([GLib.get_user_cache_dir(), Meter.FILE]));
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

    // Run `claudemeter <args>`, then read the copy again.
    _run(args) {
        try {
            const bin = GLib.build_filenamev([GLib.get_home_dir(), '.local', 'bin', 'claudemeter']);
            Gio.Subprocess.new([bin, ...args], Gio.SubprocessFlags.STDERR_SILENCE)
                .wait_async(null, () => {
                    if (this._button)
                        this._refresh();
                });
        } catch (e) {
            this._refresh();
        }
    }

    _configured() {
        try {
            const path = GLib.build_filenamev([GLib.get_user_config_dir(), 'claudemeter', 'config']);
            return Meter.interval(new TextDecoder().decode(GLib.file_get_contents(path)[1]));
        } catch (e) {
            return Meter.INTERVAL;
        }
    }

    _mark(n) {
        this._every.label.text = `Update every ${Meter.minutes(n)}`;
        this._choices.forEach(([m, item]) =>
            item.setOrnament(m === n ? PopupMenu.Ornament.DOT : PopupMenu.Ornament.NONE));
    }

    _controls() {
        this._button.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        const now = new PopupMenu.PopupMenuItem('Update now');
        now.connect('activate', () => this._run(['fetch', '--force']));
        this._button.menu.addMenuItem(now);
        this._every = new PopupMenu.PopupSubMenuMenuItem('');
        this._choices = Meter.INTERVALS.map(n => {
            const item = new PopupMenu.PopupMenuItem(Meter.minutes(n));
            item.connect('activate', () => {
                this._mark(n);
                this._run(['interval', `${n}`]);
            });
            this._every.menu.addMenuItem(item);
            return [n, item];
        });
        this._button.menu.addMenuItem(this._every);
        this._mark(this._configured());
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
