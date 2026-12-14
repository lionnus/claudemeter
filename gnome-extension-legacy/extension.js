const { Clutter, Gio, GLib, St } = imports.gi;
const ByteArray = imports.byteArray;
const Main = imports.ui.main;
const PanelMenu = imports.ui.panelMenu;
const PopupMenu = imports.ui.popupMenu;
const Meter = imports.misc.extensionUtils.getCurrentExtension().imports.meter;

let button, ring, label, values, timer, meter, every, choices;

// Run `claudemeter <args>`, then read the copy again.
function run(args) {
    try {
        let bin = GLib.build_filenamev([GLib.get_home_dir(), '.local', 'bin', 'claudemeter']);
        Gio.Subprocess.new([bin, ...args], Gio.SubprocessFlags.STDERR_SILENCE)
            .wait_async(null, () => { if (button) refresh(); });
    } catch (e) {
        refresh();
    }
}

function configured() {
    try {
        let path = GLib.build_filenamev([GLib.get_user_config_dir(), 'claudemeter', 'config']);
        return Meter.interval(ByteArray.toString(GLib.file_get_contents(path)[1]));
    } catch (e) {
        return Meter.INTERVAL;
    }
}

function mark(n) {
    every.label.text = `Update every ${Meter.minutes(n)}`;
    choices.forEach(([m, item]) => item.setOrnament(m === n ? PopupMenu.Ornament.DOT : PopupMenu.Ornament.NONE));
}

function controls() {
    button.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
    let now = new PopupMenu.PopupMenuItem('Update now');
    now.connect('activate', () => run(['fetch', '--force']));
    button.menu.addMenuItem(now);
    every = new PopupMenu.PopupSubMenuMenuItem('');
    choices = Meter.INTERVALS.map(n => {
        let item = new PopupMenu.PopupMenuItem(Meter.minutes(n));
        item.connect('activate', () => {
            mark(n);
            run(['interval', `${n}`]);
        });
        every.menu.addMenuItem(item);
        return [n, item];
    });
    button.menu.addMenuItem(every);
    mark(configured());
}

function paint(area) {
    let cr = area.get_context();
    let [w, h] = area.get_surface_size();
    let s = St.ThemeContext.get_for_stage(global.stage).scale_factor;
    let r = Math.min(w, h) / 2 - 1.5 * s, top = -Math.PI / 2;
    cr.setLineWidth(2.5 * s);
    cr.setLineCap(1);  // round
    cr.setSourceRGBA(1, 1, 1, 0.25);
    cr.arc(w / 2, h / 2, r, 0, 2 * Math.PI);
    cr.stroke();
    if (meter.used > 0) {
        cr.setSourceRGBA(...Meter.rgb(Meter.COLORS[meter.level]), 1);
        cr.arc(w / 2, h / 2, r, top, top + 2 * Math.PI * Math.min(meter.used, 100) / 100);
        cr.stroke();
    }
    if (meter.pace !== null) {
        let a = top + 2 * Math.PI * meter.pace / 100;
        cr.setSourceRGBA(1, 1, 1, 1);
        cr.arc(w / 2 + r * Math.cos(a), h / 2 + r * Math.sin(a), 1.5 * s, 0, 2 * Math.PI);
        cr.fill();
    }
    cr.$dispose();
}

function show(m) {
    meter = m;
    label.clutter_text.set_markup(m.label);
    m.values.forEach((v, i) => { values[i].text = v; });
    values[0].style = `color: ${Meter.COLORS[m.level]}`;
    ring.queue_repaint();
}

function refresh() {
    let file = Gio.File.new_for_path(GLib.build_filenamev([GLib.get_user_cache_dir(), Meter.FILE]));
    file.load_contents_async(null, (f, res) => {
        if (!button)
            return;
        try {
            show(Meter.read(ByteArray.toString(f.load_contents_finish(res)[1]), Date.now() / 1000));
        } catch (e) {
            show(Meter.NONE);
        }
    });
}

function row(name) {
    let item = new PopupMenu.PopupBaseMenuItem({ reactive: false, can_focus: false });
    let box = item.actor || item;
    let value = new St.Label({ x_expand: true, x_align: Clutter.ActorAlign.END });
    box.remove_style_class_name('popup-inactive-menu-item');
    box.add_child(new St.Label({ text: name, opacity: 150 }));
    box.add_child(value);
    button.menu.addMenuItem(item);
    return value;
}

function init() {}

function enable() {
    button = new PanelMenu.Button(0.0, 'claudemeter');
    let box = new St.BoxLayout({ style_class: 'panel-status-menu-box' });
    ring = new St.DrawingArea({ style: 'width: 16px; height: 16px;', y_align: Clutter.ActorAlign.CENTER });
    label = new St.Label({ y_align: Clutter.ActorAlign.CENTER });
    ring.connect('repaint', paint);
    box.add_child(ring);
    box.add_child(label);
    button.add_child(box);
    values = Meter.ROWS.map(row);
    controls();
    button.menu.connect('open-state-changed', (menu, open) => {
        if (open) {
            mark(configured());
            run(['fetch']);
        }
    });
    Main.panel.addToStatusArea('claudemeter', button);

    show(Meter.NONE);
    run(['fetch']);
    // fetch asks Anthropic only once the copy is older than the interval.
    timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 60, () => {
        run(['fetch']);
        return GLib.SOURCE_CONTINUE;
    });
}

function disable() {
    GLib.source_remove(timer);
    button.destroy();
    button = ring = label = values = meter = every = choices = null;
}
