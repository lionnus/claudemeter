# claudemeter

claudemeter puts your weekly Claude Code limit in the menu bar on macOS and in
the GNOME top bar on Linux, as a ring and `38% / 19%`: the share of the week you
have used, and the pace. The pace is the share of the week that has passed, where
a weekend hour counts 0.3 of a weekday hour. A white dot on the ring marks it.

- **Green**: you are at or behind the pace, so the week lasts until the reset.
- **Amber**: you are ahead of the pace.
- **Red**: you are 15 points ahead, or at 90% of the weekly or five-hour limit.

Click the ring for the numbers:

```
Week        38% used
Left        62%
Pace        19%
Projected   200%, out Fri 07:00
Resets      Tue 16:00, in 5 d 22 h
5 hours     12%
Updated     just now
```

Projected is the share you will have used at the reset if you go on at the rate
of the week so far, and the hour at which you reach the limit.

## Install

```sh
git clone https://github.com/lionnus/claudemeter
cd claudemeter
./install.sh
```

The script copies `claudemeter` to `~/.local/bin` and installs the meter for
your desktop. `claudemeter` needs `curl` and `jq`; macOS has both.

| | macOS 13 or later | Linux with GNOME 3.32 or later |
|---|---|---|
| Also needs | the Xcode command-line tools: `xcode-select --install` | |
| Installs | `~/Applications/Claudemeter.app` | a GNOME extension |
| Starts | at once | after you log out and back in (on X11, Alt+F2, `r`, Enter also works) |
| At login | opens by itself; turn this off with Open at Login in its menu | opens by itself; turn this off in the Extensions app |

To update, run `git pull` and `./install.sh` again. `./install.sh --uninstall`
removes the script, the meter, the copy of the limits and the setting.

## Update interval

The meter asks Anthropic for the limits every 30 minutes. Pick another interval
under Update every in the menu, or set it in minutes from a shell:

```sh
claudemeter interval 15
```

Update now asks at once. The setting is in `~/.config/claudemeter/config` and
holds for every meter that reads the same home directory.

On macOS, the menu also has Open Claude, which brings the Claude app to the front
or opens claude.ai if the app is not installed.

## How it works

`claudemeter fetch` reads the login of Claude Code (from
`~/.claude/.credentials.json` on Linux, from the keychain on macOS), asks
`api.anthropic.com/api/oauth/usage` for the five-hour and weekly limits, and
keeps them in `~/.cache/claudemeter.json` with the time. It does nothing while
the copy is younger than the interval, so the meters run it every minute and
when you open the menu, and only one request goes out per interval. The login
lasts some hours and only Claude Code renews it, so when it has expired,
`claudemeter fetch` runs `claude auth status`, which renews it and saves the new
one where Claude Code keeps it. If `claude` is not on the `PATH` or in
`~/.local/bin`, the numbers stay until Claude Code renews the login, and Updated
tells you how old they are. After the weekly reset the meter starts the new week
at 0%.

The numbers and the text come from `meter.js`; the macOS app runs the same file
in JavaScriptCore. The top-bar meter needs GNOME 3.32 or later. GNOME 45
changed the extension format, so there are two copies of it:
`gnome-extension-legacy` for GNOME 3.32 to 44 and `gnome-extension` for 45 and
later. `install.sh` picks the right one.

### From the status line

Claude Code also gives the limits to the status-line command, so you can feed
the copy without a request: put `~/.local/bin/claudemeter |` in front of the
`statusLine` command in `~/.claude/settings.json`. `claudemeter` passes the
JSON on unchanged and keeps the copy, which then counts as fresh.

```json
"statusLine": {
  "type": "command",
  "command": "~/.local/bin/claudemeter | your-status-line-command"
}
```

If you have no status line yet, this one prints the model and the week:

```json
"command": "~/.local/bin/claudemeter | jq -r '\"\\(.model.display_name) | 7d \\(.rate_limits.seven_day.used_percentage // 0 | floor)%\"'"
```

## Testing

`./test.sh` checks the `claudemeter` script, and the numbers and the text of the
meter with `gjs` 1.56 or later where there is one. GitHub runs it on Linux and
macOS on every push, and builds the macOS app.

The meters themselves are used on AlmaLinux 8 with GNOME 3.32 and on macOS 27.
The one for GNOME 45 and later is untested, so reports are welcome.

## License

MIT, see [LICENSE](LICENSE).
