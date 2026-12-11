// The numbers and the text of the meter, from the copy that `claudemeter` keeps.
// The two copies of meter.js differ only in `export`.

export const FILE = 'claudemeter.json';
export const WEEK = 7 * 24 * 3600;
export const WEEKEND = 0.3;  // the weight of a weekend hour in the pace
export const COLORS = { ok: '#57e389', warn: '#ffbe6f', high: '#f66151', none: '#77767b' };
export const ROWS = ['Week', 'Left', 'Pace', 'Projected', 'Resets', '5 hours', 'Fable', 'Updated'];
export const NONE = { used: 0, pace: null, level: 'none', label: '–', values: ['no data', '–', '–', '–', '–', '–', '–', '–'] };

export function weight(t) {
    let day = new Date(t * 1000).getDay();
    return day === 0 || day === 6 ? WEEKEND : 1;
}

export function pace(end, now) {
    let done = 0, all = 0;
    for (let h = 0; h < 168; h++) {
        let t = end - WEEK + h * 3600;
        all += weight(t);
        done += weight(t) * Math.min(Math.max((now - t) / 3600, 0), 1);
    }
    return 100 * done / all;
}

export function span(seconds) {
    let m = Math.max(Math.round(seconds / 60), 0), h = Math.floor(m / 60), d = Math.floor(h / 24);
    return d ? `${d} d ${h % 24} h` : h ? `${h} h ${m % 60} min` : `${m} min`;
}

export function clock(t) {
    let date = new Date(t * 1000), two = n => `${n}`.padStart(2, '0');
    return `${['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][date.getDay()]} ${two(date.getHours())}:${two(date.getMinutes())}`;
}

export function project(used, end, now) {
    let p = pace(end, now), t = now;
    if (p < 1)
        return null;
    while (t < end && used * pace(end, t) / p < 100)
        t += 3600;
    return { atEnd: 100 * used / p, out: t < end ? t : null };
}

export function rgb(hex) {
    return [1, 3, 5].map(i => parseInt(hex.substr(i, 2), 16) / 255);
}

// Fable's share of the week and of its own weekly cap, from the reply of /usage.
export function fable(usage, reset) {
    try {
        let i = usage.limits.findIndex(l => l.scope && l.scope.model && l.scope.model.display_name === 'Fable');
        let share = usage.weekly_scoped_shares.find(s => s.limit_index === i);
        let [week, cap] = [share.used_percent_of_weekly, usage.limits[i].percent_precise];
        if (Number.isFinite(week) && Number.isFinite(cap))
            return reset ? '0% of week, 0% of cap' : `${Math.floor(week)}% of week, ${Math.floor(cap)}% of cap`;
    } catch (e) {}
    return '–';
}

// The meter at now (epoch seconds); throws on a copy without rate limits.
export function read(text, now) {
    let copy = JSON.parse(text), limits = copy.status.rate_limits;
    let used = limits.seven_day.used_percentage, end = limits.seven_day.resets_at;
    for (; end <= now; end += WEEK)
        used = 0;
    let five = limits.five_hour;
    let fiveUsed = !five ? null : five.resets_at <= now ? 0 : five.used_percentage;
    let p = pace(end, now), pct = x => `${Math.floor(x)}%`;
    let level = used >= 90 || fiveUsed >= 90 || used - p >= 15 ? 'high' : used > p ? 'warn' : 'ok';
    let pr = project(used, end, now);
    return {
        used, pace: p, level, label: `${pct(used)} <span alpha="55%">/ ${pct(p)}</span>`,
        values: [`${pct(used)} used`, pct(100 - Math.floor(used)), pct(p),
            !pr ? '–' : pr.out ? `${pct(pr.atEnd)}, out ${clock(pr.out)}` : `${pct(pr.atEnd)} at reset`,
            `${clock(end)}, in ${span(end - now)}`,
            fiveUsed === null ? '–' : pct(fiveUsed), fable(copy.usage, limits.seven_day.resets_at <= now),
            now - copy.time < 60 ? 'just now' : `${span(now - copy.time)} ago`],
    };
}
