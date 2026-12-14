#!/usr/bin/env bash
# Check the claudemeter script, and meter.js with gjs 1.56 or later if there is one.
set -euo pipefail  # `|| false` below: bash 3.2 ignores a failing [[ ]] under set -e
trap 'echo "FAIL line $LINENO" >&2' ERR
cd "$(dirname "$0")"

diff <(sed -e 's/^var /export const /' -e 's/^function /export function /' gnome-extension-legacy/meter.js) \
  gnome-extension/meter.js

cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT
end=1797346800  # Tue 15 Dec 2026 16:00 in Zurich
status='{"rate_limits":{"seven_day":{"used_percentage":38.6,"resets_at":'$end'},"five_hour":{"used_percentage":12,"resets_at":'$((end - 518400 + 7200))'}}}'
[[ $(XDG_CACHE_HOME=$cache ./claudemeter <<<"$status") == "$status" ]] || false
[[ $(XDG_CACHE_HOME=$cache ./claudemeter <<<'{"model":{}}') == '{"model":{}}' ]] || false
XDG_CACHE_HOME=$cache ./claudemeter <<<'{"context_window":{"used_percentage":null}}' >/dev/null
copy=$(<"$cache/claudemeter.json")

# fetch, with a reply from a file instead of Anthropic.
export XDG_CONFIG_HOME=$cache CLAUDEMETER_TOKEN=test CLAUDEMETER_URL=file://$cache/usage.json
fails() { if "$@" 2>/dev/null; then return 1; fi; }  # set -e skips ! commands
fetched() { XDG_CACHE_HOME=$cache/f ./claudemeter fetch "$@" && jq -c .status "$cache/f/claudemeter.json"; }
echo '{"five_hour":{"utilization":12.0,"resets_at":"2026-12-14T18:00:00.413+00:00"},
  "seven_day":{"utilization":38.6,"resets_at":"2026-12-15T15:00:00+00:00"},"seven_day_opus":null}' > "$cache/usage.json"
[[ $(fetched) == '{"rate_limits":{"seven_day":{"used_percentage":38.6,"resets_at":'$end'},"five_hour":{"used_percentage":12.0,"resets_at":'$((end - 75600))'}}}' ]] || false
echo '{"seven_day":{"utilization":50,"resets_at":"2026-12-15T15:00:00Z"},"five_hour":{"utilization":0,"resets_at":null}}' > "$cache/usage.json"
[[ $(fetched) == *'"used_percentage":38.6'* ]] || false  # younger than the interval
[[ $(fetched --force) == '{"rate_limits":{"seven_day":{"used_percentage":50,"resets_at":'$end'}}}' ]] || false
echo '{"seven_day":{"utilization":null,"resets_at":null}}' > "$cache/usage.json"
fails fetched --force
[[ $(fetched) == *'"used_percentage":50'* ]] || false  # the old copy stays
[[ $(./claudemeter interval) == 30 ]] || false
./claudemeter interval 15 && [[ $(./claudemeter interval) == 15 ]] || false
fails ./claudemeter interval 0
fails ./claudemeter interval 5m

command -v gjs >/dev/null || { echo "ok (no gjs, meter.js not checked)"; exit; }

TZ=Europe/Zurich gjs -c "
imports.searchPath.unshift('gnome-extension-legacy');
const M = imports.meter;
function check(got, want) {
    if (JSON.stringify(got) !== JSON.stringify(want))
        throw new Error('got ' + JSON.stringify(got) + ', want ' + JSON.stringify(want));
}
const end = $end, wed = end - 6 * 86400, status = $status, copy = JSON.parse('$copy');
check(copy.status, status);
check(Math.abs(copy.time - Date.now() / 1000) < 60, true);
// Reference values from a separate Python version of the pace.
check(Math.abs(M.pace(end, wed) - 17.857142857142858) < 1e-9, true);
check(Math.abs(M.pace(end, wed + 1800) - 18.229166666666666) < 1e-9, true);
check(Math.abs(M.pace(end, 1797000000) - 53.3234126984127) < 1e-9, true);
check([M.pace(end, end - M.WEEK), M.pace(end, end)], [0, 100]);

let read = (now, age = 0) => M.read(JSON.stringify({ time: now - age, status }), now);
let m = read(wed);
check([m.level, m.label.replace(/<[^>]*>/g, ''), ...m.values], ['high', '38% / 17%', '38% used', '62%', '17%',
    '216%, out Fri 07:00', 'Tue 16:00, in 6 d 0 h', '12%', 'just now']);
check(M.project(38.6, end, wed + 1800).out, wed + 1800 + 39 * 3600);
check([Math.floor(M.project(28, end, wed + 14 * 3600).atEnd), M.project(28, end, wed + 14 * 3600).out], [99, null]);
check(read(wed + 3 * 86400).values[3], '61% at reset');
check(read(wed + 14 * 3600).level, 'warn');
check([read(wed + 86400).level, read(wed + 3 * 86400).level], ['warn', 'ok']);
check(read(wed, 3 * 3600 + 120).values[6], '3 h 2 min ago');
check(read(wed + 3 * 3600).values[5], '0%');

m = read(end + 3600);
check([m.used, m.values[3], m.values[4]], [0, '–', 'Tue 16:00, in 6 d 23 h']);
check(M.rgb('#ff8000'), [1, 128 / 255, 0]);
check([M.interval(''), M.interval('interval=15\\n'), M.interval('interval=0')], [30, 15, 30]);
check(M.INTERVALS.map(M.minutes), ['5 min', '15 min', '30 min', '1 h', '2 h']);
"
echo ok
