# Vortex handoff

For whoever gets the drone after the CIS 116 presentation (Fall 2026, SUNY Ulster).
Written by Michael (software lead). Everything here was tested on the real hardware
unless it says otherwise.

## What it is
| Part | What | Notes |
|---|---|---|
| Frame | Holybro X500 V2 quadcopter | Quad X. Motors: M1 front-right CCW, M2 rear-left CCW, M3 front-left CW, M4 rear-right CW |
| Flight controller | Pixhawk 6C, PX4 1.16.0 | Calibrated: accel, gyro, level, compass (Mag1 auto-rotation Roll180/Yaw90) |
| Flight battery | 4S LiPo | `BAT1_N_CELLS=4`, full 4.05 V/cell, empty 3.60 V/cell |
| Motor outputs | AUX 1-4 (FMU PWM OUT), 400 Hz | AUX1-4 = Motor1-4. Motor 4's plug was once reversed on the breakout: signal wire matches the others |
| RC receiver | RadioLink R6DSM on the PPM/SBUS port | Works with RadioLink AT9/AT9S/AT10/AT10II. Bind with the ID SET button. PX4 will not arm until radio calibration is done |
| Telemetry | SiK 915 MHz radio pair | Ground unit plugs into the laptop for wireless QGroundControl |
| Onboard computer | Raspberry Pi 5 (`vortex-pi`), user `ml` | Powered by its own USB-C power bank (INIU SnapGo) mounted under it. Never powered from the flight battery |
| AI chip | Raspberry Pi AI HAT+ 2 (Hailo-10H) | HailoRT 5.1.1. **Do not upgrade** (see "Never do") |
| Camera | IMX708 board on CAM/DISP 0, ribbon extension | `dtoverlay=imx708,cam0,rotation=0` in `/boot/firmware/config.txt`. Landing legs show at both frame edges; harmless |

Failsafes set in PX4: low battery → Return at critical, Land at emergency; RC loss → Return;
return altitude 30 m; geofence → Return at 150 m distance / 60 m height.

## What the software does
- **Dave**, an AI assistant that runs entirely on the drone (no internet): a 1.5B model
  (qwen2.5-instruct:1.5b) on the Hailo chip through `hailo-ollama`, with an Open WebUI
  chat page on port 8080. A filter (`openwebui/functions/flight_log_filter.py`) reads the
  newest flight and detection logs and hands Dave pre-written facts, so he answers
  "how long was the last flight?" and "what did the camera see?" without inventing numbers.
- **Object detection** on the Hailo chip (YOLOv8 through `rpicam-vid`), writing a video
  and a JSONL log of every detection to `/srv/vortex/logs`.
- **Shortcuts**: `source /srv/vortex/vortex/shell/vortex.sh`, then `vx-help` lists them.
  `vx-health` is the one-screen status check. `vx-off` shuts down safely.

Details: `docs/ai-demos.md` (what to show), `docs/feature-plan.md` (what's next),
`docs/troubleshooting.md` (every problem we hit and the fix), `CLAUDE.md` (full system
description, written for an AI coding agent but readable by people).

## Getting into the Pi after handoff
Michael's logins and all wifi profiles were removed before handoff
(`scripts/handoff-cleanup.sh`), so the Pi has **no network** when you get it.
1. Connect a monitor (micro-HDMI) and USB keyboard, power it from the bank or a
   5 V / 5 A USB-C supply. Log in as `ml` with the password Michael handed over.
   - Or: Ethernet cable from a laptop to the Pi, then `ssh ml@vortex-pi.local` (usually works).
2. Join wifi: `sudo nmcli device wifi connect "YOUR-SSID" --ask`
3. Change the password: `passwd`
4. Check everything: `source /srv/vortex/vortex/shell/vortex.sh && vx-health`
5. Dave: on the same network, `ssh -L 8080:localhost:8080 ml@vortex-pi.local`, then open
   http://localhost:8080 (the tunnel matters: the browser microphone only works on
   localhost/https). Create your own Open WebUI admin account if Michael removed his.

## Before flying
- Charge the 4S packs with a proper LiPo balance charger. Storage voltage ~3.8 V/cell.
  Never leave charging packs unattended; use a LiPo safety bag; retire swollen packs.
- Bind and calibrate a RadioLink transmitter (multirotor mode), set flight modes and a
  kill switch, test RC loss on the bench with **props off**.
- Props: CCW on M1/M2, CW on M3/M4. Bench work = props off, always.
- Check the QGroundControl horizon and heading match reality before the first hover.
- **FAA:** over 250 g, so outdoors needs TRUST, registration, Remote ID and an airspace
  check (B4UFLY/LAANC). Indoor flight isn't FAA-regulated.

## Never do
- **Don't upgrade the Hailo software** off 5.1.1 (`hailo-h10-all`) or run
  `apt full-upgrade` / `dist-upgrade` / `rpi-update`: driver, firmware and models are a
  matched set, and an upgrade can break the AI chip.
- **Only one program can use the Hailo chip at a time.** The LLM server holds it, so
  stop it (`sudo systemctl stop hailo-ollama`) before camera AI work if you see
  `HAILO_OUT_OF_PHYSICAL_DEVICES`, and start it again after.
- Don't plug or unplug the camera ribbon with the Pi powered.
- Don't power the Pi through its USB-A ports. Don't pull power from a running Pi:
  `vx-off`, wait for the green LED to stop, then unplug.
- Don't put passwords, wifi keys or tokens in the repo or in screenshots.

## Known open issues
- One unexplained Pi crash on 2026-11-29 during the first detection test; never
  repeated, including at full load on the power bank. The journal is now persistent
  (`/etc/systemd/journald.conf.d/50-vortex-persistent.conf`), so if it happens again,
  `sudo journalctl -b -1` shows what came before.
- Dave is a 1.5B model: fine for grounded answers from the logs, weak at anything else.
  llama3.2:3b was tested and rejected (2.7 tokens/s and repetition loops).
- The Pi is not connected to the Pixhawk yet (`vx-telemetry` needs a USB cable); live
  telemetry logging is the next planned feature.
- The mount is tape, foam pads, standoffs and zip ties: fine for a semester, worth a
  printed mount next time.

## Repo
https://github.com/MLucky518/vortex. On the Pi: `/srv/vortex/vortex` (group `vortexdev`).
