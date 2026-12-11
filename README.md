# claudemeter

claudemeter puts your weekly Claude Code limit in the GNOME top bar as a ring
and `38% / 19%`: the share of the week you have used, out of the pace. The pace
is the share of the week that has passed, where a weekend hour counts 0.3 of a
weekday hour, and a white dot on the ring marks it. The ring is green while you
are at or behind the pace, so the week lasts until the reset. It is amber when
you are ahead of the pace, and red at 15 points ahead or at 90% of the weekly or
the five-hour limit. Click the ring for the numbers:

```
Week        38% used
Left        62%
Pace        19%
Projected   200%, out Fri 07:00
Resets      Tue 16:00, in 5 d 22 h
5 hours     12%
Fable       4% of week, 8% of cap
Updated     just now
```

Projected is the share you will have used at the reset if you go on at the rate
of the week so far, and the hour at which you reach the limit. Fable is the part
of the week that Fable used, and how much of its own weekly cap it used.

## Install

```sh
git clone https://github.com/lionnus/claudemeter
cd claudemeter
./install.sh
```

The script copies `claudemeter` to `~/.local/bin`, installs the top-bar meter
and turns it on. GNOME loads a new extension only after you log out and back in
(on X11, Alt+F2, `r`, Enter also works).

Claude Code gives the rate limits only to the status-line command, so the meter
reads them from there: put `~/.local/bin/claudemeter |` in front of the
`statusLine` command in `~/.claude/settings.json`.

```json
"statusLine": {
  "type": "command",
  "command": "~/.local/bin/claudemeter | your-status-line-command"
}
```

`claudemeter` passes the JSON on unchanged and keeps a copy in
`~/.cache/claudemeter.json`. If you have no status line yet, this one prints the
model and the week:

```json
"command": "~/.local/bin/claudemeter | jq -r '\"\\(.model.display_name) | 7d \\(.rate_limits.seven_day.used_percentage // 0 | floor)%\"'"
```

`./install.sh --uninstall` removes the script, the meter and the copy.

## How it works

Claude Code sends the status-line command a JSON object with
`rate_limits.seven_day` and `rate_limits.five_hour`, each with `used_percentage`
and `resets_at`. When the JSON has no rate limits, `claudemeter` keeps the old
copy. The meter reads the copy every 30 seconds and each time you open the menu.
While no session runs the numbers stay as they are, the pace moves on, and
Updated tells you how old the numbers are; after the weekly reset the meter
starts the new week at 0%. Sessions on every host that mounts the same home
directory feed the same copy. The copy is always in `~/.cache`, even when
`XDG_CACHE_HOME` is set, because GNOME Shell does not see a variable that a
shell startup file sets.

The status line has no limits per model, so while a session runs `claudemeter`
also asks the endpoint behind `/usage` for them, at most every 5 minutes. It
sends the login token in `~/.claude/.credentials.json`, needs `curl` and `jq`,
and adds the reply to the copy. The endpoint is not a public API, so the Fable
row shows – when the reply changes form or the fetch fails.

The top-bar meter needs GNOME 3.32 or later. GNOME 45 changed the extension
format, so there are two copies of it: `gnome-extension-legacy` for GNOME 3.32
to 44 and `gnome-extension` for 45 and later. `install.sh` picks the right one.

## Testing

claudemeter is tested on AlmaLinux 8 with GNOME 3.32. `./test.sh` checks the
numbers and the text of the meter with `gjs` 1.56 or later, and the
`claudemeter` script. The meter for GNOME 45 and later is untested, so reports
are welcome.

## License

MIT, see [LICENSE](LICENSE).
