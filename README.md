# d3v-keepalive

Keeps **ADAM Audio D3V** desktop monitors awake for a configurable time
(default **2 hours**) after the last playback on macOS, then lets them go to
standby as usual.

> Not affiliated with or endorsed by ADAM Audio. "ADAM Audio" and "D3V" are
> used only to describe what this tool works with.

## Why

Since firmware 1.7 the D3V switch to standby after about **5 minutes** without
an input signal. The only alternative the firmware offers is turning
auto-standby off completely. There is no setting in between – annoying if you
pause for a few minutes and the monitors are off again.

## How it works

A small background service (LaunchAgent, zsh, no dependencies):

1. Every 30 s it checks whether any app is playing audio **to the D3V**
   (Music, browser, DAW …). It reads the CoreAudio power assertions from
   `pmset -g assertions`, which name the playing process and the output device.
2. After playback stops, it plays an **inaudible tone** (30 Hz sine at
   −50 dBFS) for the configured time. The D3V treat this as an input signal and
   stay awake. Its own tone is not counted as playback.
3. After that time it stops. 5 minutes later the D3V go to standby by
   themselves.

Starting the service (i.e. logging in) counts as playback. The tone always
plays on the D3V, even if another device (e.g. headphones) is the default
output. So the D3V are still on when you switch back within the configured
time. Playback on other devices does not extend the time. If the D3V are not
connected, nothing is played.

## Requirements

- macOS (tested on 15.6 with D3V firmware 1.7, connected via USB-C)
- D3V auto-standby **on** (see below)

## Install

```zsh
git clone https://github.com/dharmafrequencies/d3v-keepalive.git
cd d3v-keepalive
./install.sh                 # 2 hours
./install.sh --hours 3       # other time
```

Options:

| Option | Default | Meaning |
|---|---|---|
| `--hours N` | `2` | stay awake N hours after the last playback |
| `--device NAME` | `ADAM Audio D3V` | output device name (part of it), as shown in Audio MIDI Setup |
| `--level DBFS` | `-50` | level of the keep-alive tone, must be negative |
| `--ignore APPS` | `Windows App` | apps that do not count as playback, comma-separated |

Run `install.sh` again to change settings. Log:
`~/Library/Logs/d3v-keepalive.log` (one line per state change).

Uninstall: `./uninstall.sh`

## Turning D3V auto-standby on/off

1. Hold the volume knob for 2 s → standby (LED off).
2. With the LED off, hold the knob for 8 s.
3. LED flashes **5× green** = auto-standby on, **5× red** = off.

## Notes

- Some apps keep the output open without sending any sound. "Windows App"
  (Remote Desktop) does this for as long as it is connected, so it does not
  count as playback: the tone plays alongside it, and its sound does not extend
  the time. If the monitors go to standby too early, look for the app name in
  the last `audio on … detected (APP)` line of the log and add it, e.g.
  `--ignore "Windows App,Other App"`.
- The service does not keep the Mac awake on purpose. If the Mac goes to sleep,
  the tone stops and the monitors may go to standby before the time is over.
- Level: −50 dBFS keeps the D3V awake (tested 19 min); −70 dBFS is too quiet.
  At 30 Hz the tone stays inaudible on the D3V. If your monitors still go to
  standby, try `--level -40`.
- Other monitors with a signal-based auto-standby may work too: use
  `--device` with their name. Feedback welcome.
- A firmware update may change the behaviour of the monitors.

---

## Deutsch (Kurzfassung)

Hält ADAM Audio D3V nach der letzten Wiedergabe **2 Stunden** wach (einstellbar),
statt nach 5 Minuten in Standby zu gehen (seit Firmware 1.7). Dazu spielt ein
Hintergrunddienst einen unhörbaren Ton (30 Hz, −50 dBFS), solange die letzte
Wiedergabe weniger als die eingestellte Zeit zurückliegt. Der Ton
läuft immer auf den D3V, auch wenn du zwischendurch auf Kopfhörer umschaltest.
Die „Windows App“ (Remote Desktop) hält den Ausgang auch ohne Ton
offen und zählt deshalb nicht als Wiedergabe (weitere Apps: `--ignore`).

```zsh
./install.sh --hours 2       # installieren / Einstellungen ändern
./uninstall.sh               # entfernen
```

Auto-Standby der D3V muss eingeschaltet sein (Knopf 2 s → Standby, dann 8 s
halten: 5× grün = an). Protokoll: `~/Library/Logs/d3v-keepalive.log`.

## License

MIT
