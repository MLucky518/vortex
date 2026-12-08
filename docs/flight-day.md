# Flight day: steps and phone commands

Run everything from Termius on the phone (host `vortex-pi` over Tailscale, or the Pi's
hotspot IP from `hostname -I`), user `ml`. Save the commands below as Termius snippets.

## Rules learned the hard way (2026-12-08)

1. **Plug the Pixhawk USB into the Pi BEFORE any AI is running**, ideally before powering
   the Pi. Hot-plugging it while Dave was answering crashed the Pi (power dip), twice now.
   Best order: flight battery into the drone first (Pixhawk powers from it), then USB to
   the Pi, then power the Pi.
2. **One AI chip, take turns.** Detection (`vrec`, `vx-detect`) and Dave cannot run at the
   same time. Dave holds the chip for 5 minutes after his last answer. `vrec` prints a
   WARNING if he is holding it: then wait, or run `vx-ai-restart`.
3. **Never ask Dave while recording.** He errors and his server restarts itself (about 6 s).
4. Dave's first answer after a restart takes up to 35 s while the model loads. Fill the gap.

## Steps

| When | Do | Check |
|---|---|---|
| Before leaving | Charge flight battery, power bank, phone | flight battery was 25% on 2026-12-08 |
| At the field, drone powered | Flight battery in, Pixhawk USB to Pi, then power the Pi | green LED blinking |
| Pi up (about 1 min) | `vx-health` | power 0x0, hailo OK, camera OK, pixhawk OK |
| Before arming | `vrec 900` | "RECORDING", "telemetry: Pixhawk on USB", no WARNING |
| In flight | nothing; it records even if the phone loses the Pi | |
| After landing and disarming | `vstop` | video, detections and telemetry rows listed |
| Then | `vstat` | telem rows, armed True at some point |
| Then, Dave | Open WebUI: "How long was the last flight?", "What did the drone see?", "What was the maximum altitude?" | numbers come from the new log |
| Done | `vx-off`, wait for the green LED to stop, then unplug | |

`vrec` stops by itself after the seconds you give (900 = 15 min), so a forgotten `vstop` is fine.

## Phone snippets

| Snippet | Command | What it does |
|---|---|---|
| health | `vx-health` | one-screen status |
| chat | `vx-chat` | is Dave up? prints the Open WebUI address to open on the phone |
| rec | `vrec 900` | start video + detections + telemetry, auto-stop 15 min |
| stop | `vstop` | stop recording, files finalized |
| stat | `vstat` | recording? file sizes, detections, latest telemetry |
| logs | `vx-logs` | newest log files |
| ai-restart | `vx-ai-restart` | frees the AI chip now (asks for sudo password) |
| off | `vx-off` | safe shutdown |

## What Dave says about a flight, and where it comes from

| Question | Source |
|---|---|
| How long was the last flight? | newest `flight-*.jsonl`, armed time only |
| Maximum altitude, battery, modes | newest `flight-*.jsonl` |
| What did the drone see? | newest `detections-*.jsonl`, confidence 0.6 or higher |
| Top speed | not given to Dave yet: he says "I don't know" |

Until a real flight is recorded, the newest flight log is the FAKE one from 2026-11-29
(`flight-20261129-235222.jsonl`, made by `scripts/make_fake_flight.py`). Say so if you
demo Dave before flying. A bench recording (drone never armed) makes Dave say the drone
did not fly.

Telemetry logs hold GPS coordinates. Do not show raw `flight-*.jsonl` files on screen.
