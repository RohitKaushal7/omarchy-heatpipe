# omarchy-heatpipe

[heatpipe](https://github.com/RohitKaushal7/heatpipe) on the [Omarchy](https://omarchy.org/) bar: whether a cloud machine is up, how hard it
works, and what runs on it.

![The panel with one machine at work, what the plugin does, and the five states of its icon: grey with nothing up, blue while a machine starts, in heat colours while it is busy, purple while it is idle, and red when something needs you](preview.png)

## On the bar

heatpipe's mark, always the same width. Its base is the laptop, and the six cores above it are the machine's.

| It is                    | when                                                    |
| ------------------------ | ------------------------------------------------------- |
| grey                     | nothing is up                                           |
| blue, filling up         | a machine is starting                                   |
| from dark purple to white | commands run: each core is a sixth of the machine's, by its load |
| purple                   | a machine is up and idle                                |
| red                      | something needs you, as a machine that can't be deleted |
| struck through           | heatpipe is off, and commands run on your laptop        |

With several machines the six cores stand for all of them, and the most pressing state counts. Hover for the command that has run longest. A left
click opens the panel, a right click the full `heatpipe status` in a terminal.

## In the panel

- A switch that turns heatpipe off and on, as `heatpipe off` and `heatpipe on` do. What is running on a machine finishes there
- Each machine with the account it is in, its cores, and the commands on it, with their time and cores
- Today in one row from midnight to midnight, coloured by the busiest moment of every five minutes. Hover for the time and the load
- The last three commands
- What each account has cost this month, and its limit

| Key       |                                              |
| --------- | -------------------------------------------- |
| `↑` `↓`   | choose a machine or a command                |
| `x`       | stop the command, as Ctrl-C where it started |
| `d`       | delete the machine                           |
| `t`       | turn heatpipe off, or on again               |
| `↵` or `o` | the full page                                |

`x` and `d` ask first.

## What it costs

Closed, nothing: no timer and no program. heatpipe keeps a small file in memory and writes it when something has changed, and the system says so. While a
machine is up that is at least every ten seconds. While none is, it is never written.

Open, it runs `heatpipe status --follow`, about 60 MB, which prints a line when something has changed and ends when the panel closes.

## Install

You need [heatpipe](https://github.com/RohitKaushal7/heatpipe) 0.2.0 or later, set up with `heatpipe init`:

```bash
npm install -g heatpipe     # or: bun add -g heatpipe
```

Then add the plugin:

```bash
omarchy plugin add https://github.com/RohitKaushal7/omarchy-heatpipe.git --enable
omarchy bar move dev.reuk.heatpipe --section right --after omarchy.agents
```

After `omarchy plugin update dev.reuk.heatpipe`, run `omarchy restart shell`: until then the shell goes on with the code it has loaded.

To remove it: `omarchy plugin remove dev.reuk.heatpipe`. heatpipe itself stays as it is.

## Settings

On the widget's entry in `~/.config/omarchy/shell.json`:

```json
{ "id": "dev.reuk.heatpipe", "colors": "Theme", "hideWhenIdle": true }
```

| Key            | Default  |                                                                                 |
| -------------- | -------- | ------------------------------------------------------------------------------- |
| `colors`       | `"Heat"` | `"Heat"` shows load as a thermal camera does, `"Theme"` in your theme's colours |
| `hideWhenIdle` | `false`  | Hide the icon while no machine is up and heatpipe is on                                          |

## Working on it

```bash
bun test                    # the words and colours in lib/words.js
tests/look.sh /tmp/look     # the panel in every state of tests/states.json, as pictures, without a window
tests/panel.sh /tmp/panel   # the real panel, opened and typed into on a desktop that nobody sees
omarchy agent look plugin . # the icon
bun tools/poster.ts         # draws preview.png anew, with the real panel in it
```

`Panel.qml` has the data and what can be done, `lib/Card.qml` what the panel shows, `lib/Mark.qml` the mark.

## License

MIT — see [LICENSE](LICENSE).
