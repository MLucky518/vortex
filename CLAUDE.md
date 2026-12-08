# Vortex Pi: agent briefing

You are working on **vortex-pi**, the Raspberry Pi 5 companion computer on a school
drone project (CIS 116, SUNY Ulster). You run as user `ml` (Michael, the software
lead). Your job: get the AI demos working and documented before the final
presentation.

**Dates:** final presentation **Tuesday 2026-12-08, 11 a.m.** (bad-weather alternate
Thursday 2026-12-10, to be confirmed). Michael arrives about 2 hours early. Everything must
be built and tested at home by the evening of **Monday 2026-12-07**. Priority is anything
that demos reliably on that day. The day's plan is `docs/presentation-day.md`.

Michael is learning as he goes. When you do something non-obvious, say what it is and
why in one or two plain sentences. Explain acronyms the first time.

---

## 1. Hard rules (read before running anything)

1. **Never print, cat, grep, or copy `/boot/firmware/network-config`** or any file holding
   wifi credentials, SSH keys, Tailscale keys, or passwords. Never echo a secret into the
   terminal, a log, a commit, or a doc. This session may be screen-recorded for the
   presentation.
2. **No `apt full-upgrade`, `apt dist-upgrade`, `rpi-update`, or kernel changes.** A kernel
   bump on 2026-11-16 broke the Hailo driver once already. `apt install <specific package>`
   is fine. If a package pulls in a new kernel, stop and ask.
3. **Do not change accounts, groups, SSH config, sudoers, Tailscale, or firewall** unless
   Michael asks in this session.
4. **The Pixhawk (flight controller) is read-only to you.** Read telemetry only. Never send
   arm, takeoff, mission, mode-change, motor-test, or parameter-write commands. Never run
   anything that could spin motors.
5. **Never expose a port to the internet.** Open WebUI uses host networking; access is
   Tailscale or home LAN only. No port forwarding, no tunnels, no `0.0.0.0` services
   beyond what already exists.
6. **You will never be given a password, and none may be written into any file.** Not
   Michael's login, not sudo, not wifi, not GitHub, not API keys. You already run as `ml`,
   so you need no login. When a step needs root, print the exact command(s) in a code block
   and ask Michael to run them in his second terminal pane; batch them so he runs them once.
   If you ever see a credential in a file, a command or a log, stop and tell Michael.
7. **Ask before:** rebooting, deleting anything outside the repo, stopping a running
   service, or installing more than a few hundred MB.
8. **Git:** commit freely with clear messages. **Never push** unless Michael says so.
9. Keep `/srv/vortex/logs` mounted **read-only** inside Open WebUI (`:ro`).

---

## 2. The machine

| Item | Value |
|---|---|
| Hostname | `vortex-pi` (Tailscale MagicDNS name, same) |
| Board | Raspberry Pi 5 |
| OS | Raspberry Pi OS, Debian 13 (Trixie), arm64 |
| AI accelerator | Raspberry Pi AI HAT+ 2, **Hailo-10H**, firmware/HailoRT 5.1.1 |
| PCIe | `dtparam=pciex1_gen=3` set in `/boot/firmware/config.txt` |
| Hailo packages | `hailo-h10-all` (NOT `hailo-all`, which is for Hailo-8 and conflicts) |
| GenAI model zoo | `hailo_gen_ai_model_zoo_5.1.1_arm64.deb` installed |
| Camera | Third-party **IMX708** board (same sensor as Camera Module 3), autofocus, on a ribbon extension, plugged into port **CAM/DISP 0**. `config.txt` has `camera_auto_detect=0` and `dtoverlay=imx708,cam0,rotation=0` (`,cam0` fixed 2026-11-29: plain `imx708` listens on port 1 and fails with I2C error -121. `,rotation=0` added 2026-12-06 because the board is mounted flipped and the overlay defaults to 180). Board is physically turned 90° on the mount; libcamera can only rotate 0/180. A sliver of the left landing leg shows at the left edge of frame; harmless for detection. Backups: `config.txt.bak` (pre-cam0), `config.txt.bak2` (pre-rotation) |
| Flight controller | Pixhawk 6C, PX4 1.16.0. Connects to the Pi over USB as `/dev/ttyACM0` when plugged in. Calibrated 2026-11-22; motors on AUX 1 to 4, order and direction verified |
| RC receiver | RadioLink R6DSM on the Pixhawk's PPM/SBUS RC port. Not bound yet; the transmitter is bound on 2026-12-08 at school |
| Power in flight | INIU SnapGo 5000 mAh bank (5V 3A, built-in 8 cm USB-C cable, 115 g). Must be tested under full AI load before flight |
| Network at school | Phone hotspot `ml-hotspot` (Android), NetworkManager profile `hotspot`, priority 20 over home wifi (0). Set up and verified 2026-12-07. See `docs/school-network.md` |
| Logs (shared) | `/srv/vortex/logs` (JSONL files, group `vortexdev`, setgid) |
| Shared project dir | `/srv/vortex` owned `root:vortexdev`, mode `2775` |

**Accounts:** `ml` (admin, sudo), `vortex` (original admin, being retired), `ty` and `shane`
(teammates, no sudo, no docker). All four are in group `vortexdev`. On 2026-11-29 `ml` was
added to `video` (camera, `vcgencmd`), `dialout` (Pixhawk serial `/dev/ttyACM0`) and
`docker`. Teammates deliberately have none of these. Do not grant teammates docker,
video, dialout or sudo.

**Repo:** `github.com/MLucky518/vortex`. It may still live in the `vortex` user's home.
Target location is `/srv/vortex/vortex` (see task T0). Python uses `uv`. The existing
telemetry script connects via the `DRONE_ADDRESS` env var:

```bash
DRONE_ADDRESS=serial:///dev/ttyACM0:57600 uv run python 01_telemetry.py
```

---

## 3. What already works

| Component | State | Details |
|---|---|---|
| Hailo-10H | Working | `hailortcli fw-control identify` shows HAILO10H, fw 5.1.1 |
| `hailo-ollama` | **systemd service, enabled** (done 2026-11-29, survives reboot) | Ollama-compatible API on `http://localhost:8000`. Unit `/etc/systemd/system/hailo-ollama.service`: `User=ml`, `WorkingDirectory=/home/ml` (so `~/hailort.log` can be written), `Restart=on-failure`. Logs: `sudo journalctl -u hailo-ollama` |
| LLM | **`qwen2.5-instruct:1.5b` is the demo model** | 2.36 GB, about 6.7 tokens/s. `llama3.2:3b` is also downloaded but was rejected on 2026-11-29: about 2.7 tokens/s and it fell into a repetition loop until the 1024-token cap (`done_reason: length`, 6m45s). Do not switch back without asking |
| Open WebUI | Running in Docker, comes back on boot | Container `open-webui`, `--network=host`, port 8080, `--restart always`, volume `open-webui`. Docker is enabled |
| Persona | **Dave**, a custom model in Open WebUI on `qwen2.5-instruct:1.5b`, temperature 0.2, filter attached | Prompt lists what Dave CAN and CANNOT do, with two examples. Without log facts he invents numbers (made up "50 km/h"), which is why every number must come from the filter |
| Journal | Persistent since 2026-11-29 | Raspberry Pi OS ships `Storage=volatile`; overridden by `/etc/systemd/journald.conf.d/50-vortex-persistent.conf` (`Storage=persistent`, `SystemMaxUse=200M`). Use `sudo journalctl -b -1` to see the previous boot after a crash |
| Unexplained crash | 2026-11-29, once | Pi powered off (steady red LED) during the first Hailo detection test. Not reproduced with the Pixhawk on USB and hailo-ollama running. Logs were volatile then, so no evidence. If it recurs, check the previous boot's kernel log for undervoltage or Hailo errors |
| Fake log generator | `~/make_fake_flight.py` (not yet in the repo) | Writes a 300-sample JSONL flight log (`t, alt, batt_v, mode`, TAKEOFF/POSCTL/LAND) to `/srv/vortex/logs/flight-YYYYMMDD-HHMMSS.jsonl`. Takes an optional output folder argument |
| Log filter | **v0.2.0 installed, enabled, attached to Dave, proven** (2026-11-30) | Open WebUI Filter function. `inlet` reads the newest `/logs/flight-*.jsonl` and `/logs/detections-*.jsonl`, computes every number in Python, ignores detections under 0.6 confidence, and appends finished-sentence facts to the system message. Source: `~/flight_log_filter.py` (not yet in the repo) |
| Logs folder | `/srv/vortex/logs`, mode `2775` (group write fixed 2026-11-29) | Mounted read-only in Open WebUI as `/logs` (verified). Holds one fake flight log and one real detection log (the dog) |
| Detection clip | `~/detect.mp4` | Proven command in T5 |

**Known gotcha (already solved, do not regress):** hailo-ollama's server rejects requests
that include a `tools` array ("Node is NOT a STRING", HTTP 500). In Open WebUI, each model
must have **Function Calling = Default** and **builtin tools OFF**. If chat starts failing
with Server Connection Error, check this first.

The Open WebUI container should be (re)created with the logs mount. Verify with
`docker inspect open-webui --format '{{json .Mounts}}'`. Correct form:

```bash
docker run -d -e OLLAMA_BASE_URL=http://127.0.0.1:8000 \
  -v open-webui:/app/backend/data \
  -v /srv/vortex/logs:/logs:ro \
  --name open-webui --network=host --restart always \
  ghcr.io/open-webui/open-webui:main
```

Recreating the container keeps chats, accounts and the persona because they live in the
`open-webui` volume. Confirm with Michael before removing the old container.

---

## 4. Start-of-session health check

Run these first and report a short table of results. Do not fix anything until Michael
has seen it.

```bash
hostname; uname -r; free -h; df -h / /srv
hailortcli fw-control identify
systemctl is-active hailo-ollama 2>/dev/null || pgrep -a hailo-ollama || echo "hailo-ollama not running"
curl -s --max-time 5 http://localhost:8000/hailo/v1/list | head -c 400; echo
docker ps --format '{{.Names}}\t{{.Status}}'
docker inspect open-webui --format '{{json .Mounts}}'
ls -la /srv/vortex /srv/vortex/logs
rpicam-hello --list-cameras
ls -l /dev/ttyACM* 2>/dev/null || echo "Pixhawk not on USB"
```

---

## 5. Tasks

**Status and order as of 2026-12-01.** Work in this order, not in numeric order. Stop and
report after each task. Each task ends with a "done when" check and a short entry in
`docs/ai-demos.md` (what it does, how to run it, how to prove it works).

| Order | Task | Status |
|---|---|---|
| 1 | T0 Repo home + commit the 2026-12-06 bundle | To do |
| 2 | T1 / T3 paperwork | Covered by the T0 bundle |
| 3 | T9 Object tracking | To do |
| 4 | T10 Scene description (VLM) | To do |
| 5 | T4 Real telemetry logger | To do |
| 6 | T11 Voice questions (Mac mic, Whisper) | To do |
| 7 | T7b Flight recorder | To do |
| 8 | T8 CPU vs Hailo comparison | Stretch |
| n/a | T2 Logs mount | **Done** (verified 2026-11-29) |
| n/a | T5 Detection clip | **Done**; record a 20 to 30 s slide clip at a distance |
| n/a | T6 Vision + LLM at once | Answered inside T9 and T10 (see one-chip rule) |
| n/a | T7 Detection log | Rough version done; T9 replaces it |

### T0. Repo in its permanent home, plus the 2026-12-06 bundle
- Clone or move the repo to `/srv/vortex/vortex` so teammates can read it. Keep `logs`
  outside the repo at `/srv/vortex/logs`.
- Michael copies a bundle to `~/vortex-bundle/` laid out like the repo. Copy it in
  (do not overwrite existing files without showing Michael the diff), then commit in
  small logical commits:
  - `CLAUDE.md` (this file)
  - `deploy/hailo-ollama.service`, `deploy/50-vortex-persistent.conf` (match what is
    installed; check with `diff` against `/etc/systemd/...`)
  - `openwebui/functions/flight_log_filter.py` (v0.2.0, the installed version)
  - `scripts/make_fake_flight.py`
  - `shell/vortex.sh` (Pi commands) and `shell/vortex-mac.zsh` (Mac commands)
  - `docs/troubleshooting.md`, `docs/ai-demos.md`, `docs/feature-plan.md`,
    `docs/school-network.md`, `docs/presentation-day.md`
- Run `bash -n shell/vortex.sh`, then ask Michael to add
  `source /srv/vortex/vortex/shell/vortex.sh` to `~/.bashrc` and test `vx-health`.
- Add a `.gitignore` covering `__pycache__/`, `.venv/`, `*.mp4`, `*.jsonl`, `.env`.
- Before every commit, check nothing secret is staged: `git diff --cached | grep -iE "pass|token|secret|key"`
  and read any hit.
- **Done when:** `git -C /srv/vortex/vortex status` is clean, `ls -ld` shows group
  `vortexdev`, and `vx-health` runs.

### T1. hailo-ollama as a systemd service (DONE 2026-11-29, record it)
- The service is installed and verified across a reboot. Copy
  `/etc/systemd/system/hailo-ollama.service` and
  `/etc/systemd/journald.conf.d/50-vortex-persistent.conf` into the repo under `deploy/`,
  and write the 2026-11-29 troubleshooting into `docs/troubleshooting.md` as a table
  (symptom, cause, fix): camera permission denied (`ml` not in `video`), no cameras
  (`dtoverlay=imx708` listened on port 1, fixed with `,cam0`), LLM server not surviving
  reboot, `hailort.log` not writable, volatile journal.
- **Done when:** both files are committed and the doc exists.

### T2. Open WebUI with the logs mount (DONE 2026-11-29)
- Mount verified (`/srv/vortex/logs` to `/logs`, read-only). `docker exec open-webui ls /logs`
  lists the JSONL files. Re-check only if the container is ever recreated.

### T3. Log filter installed and proven (DONE 2026-11-30, v0.2.0, commit it)
- **Status:** v0.2.0 is installed in Open WebUI, enabled, and attached to Dave. Tested:
  duration "4 minutes 59 seconds", lowest voltage, detected objects list, and "I don't
  know" for top speed all correct. Michael copies `flight_log_filter.py` to `~/` on the Pi.
  Commit it to `openwebui/functions/flight_log_filter.py`, plus `make_fake_flight.py` to
  `scripts/`. Remember: repo first, then paste into Open WebUI.
- **Gotcha:** new Open WebUI functions start **disabled** (`is_active = 0`), and attaching a
  disabled filter to a model silently does nothing. Check with:
  `docker exec open-webui python3 -c "import sqlite3;c=sqlite3.connect('/app/backend/data/webui.db');print(list(c.execute('select id,is_active from function')))"`
- **Design rule learned:** the 1.5B model cannot convert or count reliably (it turned 299 s
  into "5 minutes 34 seconds"). Every fact must be a finished sentence with units already
  formatted.
- **Open:** Dave's answers sometimes exceed the Max Tokens setting. Test whether
  hailo-ollama honors `options.num_predict`; if not, document that length is controlled by
  the prompt only.
- **Demo prep:** pick 5 or 6 questions, run each 5 times in fresh chats, keep only the ones
  that pass every time. Write them in `docs/ai-demos.md`.

### T4. Real telemetry logger (Pixhawk over USB)
- `logger/telemetry_logger.py` using MAVSDK over `serial:///dev/ttyACM0:57600`. Read-only
  subscriptions: position (relative altitude, lat/lon), battery voltage and percent,
  flight mode, GPS satellites and fix, heading, armed state.
- Write one JSON object per line, about 1 Hz, to
  `/srv/vortex/logs/flight-YYYYMMDD-HHMMSS.jsonl`. Use the **same field names as the fake
  log** (`t, alt, batt_v, mode`) plus the new fields, so the T3 filter works unchanged.
- Handle the Pixhawk being unplugged: retry, do not crash-loop.
- On the bench the drone is disarmed and props are off; a bench log will show altitude
  near 0 and a resting battery. That is expected.
- Optional: `deploy/vortex-logger.service`.
- **Done when:** with the Pixhawk on USB, a log file grows, and the chat answers questions
  about it.

### T5. Camera detection demo
- Prereq: camera detected by `rpicam-hello --list-cameras` (confirmed working
  2026-11-29). If it disappears, check `dmesg | grep -i imx708` first: error -121 or
  "failed to read chip id" means a loose ribbon or wrong port, not software.
- **Proven 2026-11-29:** this records a clip with detection boxes drawn in (boxes appear
  when a person steps into view):
  `rpicam-vid -n -v 2 -t 5000 --width 1280 --height 720 --codec libav -o ~/detect.mp4 --post-process-file /usr/share/rpi-camera-assets/hailo_yolov8_inference.json`
  Without `--width/--height` it fails with "Low res image larger than video" (default
  640x480 is smaller than the model's 640x640 input). `rpicam-still`, with or without
  `--zsl`, saved photos **without** boxes ("HailoRT not ready!" when it switches to full
  resolution); for a still image, extract a frame from the video instead.
- Live demo using the Raspberry Pi post-process assets, for example:
  `rpicam-hello -t 0 --post-process-file /usr/share/rpi-camera-assets/hailo_yolov8_inference.json`
  (`-n` = no preview window, `-v 2` = text output). Michael connects over SSH, so check
  whether a preview window is possible; if not, record to a file instead and verify the
  boxes appear in the recording.
- Record a 20 to 30 second clip with detections for the slides as a fallback in case the
  live demo fails on presentation day.
- **Done when:** a saved video shows labeled boxes, and `docs/ai-demos.md` has the exact
  command.

### T6. Vision and LLM at the same time
- Unknown and untested: can the Hailo-10H run detection while hailo-ollama is loaded?
  Test it: start a chat request, run detection, watch for errors and timing.
- **Done when:** the doc states plainly "both at once works" or "run them one at a time,
  here's the switch procedure."

### T7. "What has the drone seen"
- **Rough version proven 2026-11-29.** `rpicam-vid -v 2` prints one line per detection
  per frame, format `Object: person[1] (0.59) @ 7,1 1075x718` (label, class id,
  confidence 0 to 1, box top-left x,y, box width x height in a 1280x720 frame). This
  pipeline wrote valid JSONL and correctly detected the dog:
  ```bash
  rpicam-vid -n -v 2 -t 15000 --width 1280 --height 720 --codec libav -o ~/detect.mp4 \
    --post-process-file /usr/share/rpi-camera-assets/hailo_yolov8_inference.json 2>&1 \
   | grep --line-buffered "Object:" \
   | sed -u -E 's/.*Object: ([a-z ]+)\[[0-9]+\] \(([0-9.]+)\).*/\1|\2/' \
   | while IFS='|' read -r label conf; do printf '{"t":"%s","label":"%s","conf":%s}\n' "$(date -Iseconds)" "$label" "$conf"; done \
   > ~/detections.jsonl
  ```
- Turn this into `vision/detect_log.sh` (or Python) in the repo, writing to
  `/srv/vortex/logs/detections-YYYYMMDD-HHMMSS.jsonl`, and add the box coordinates.
- **Confidence matters:** at very close range the model labeled Michael as "dog" at 0.4
  to 0.68. Summaries should ignore detections below 0.6, and the doc should say so.
- Hailo's `hailo-apps` repo (Python, per-frame callback) is the cleaner long-term route;
  only switch if the shell pipeline proves unreliable.
- Extend the T3 filter (or a second filter) to summarize detections: counts per label,
  first and last seen.
- **Done when:** the chat answers "What did the drone see in the last session?" with
  numbers that match the file.

### T7b. Flight recorder: start on arm, stop on disarm (after T4 and T7)
- One service, `vortex-recorder`, built on the T4 telemetry logger. It watches the
  Pixhawk's **armed** state over MAVLink (read-only).
- On **arm**: create a session folder `/srv/vortex/logs/flight-YYYYMMDD-HHMMSS/` and start
  three things into it: `telemetry.jsonl`, `detections.jsonl` (the T7 pipeline) and the
  video.
- On **disarm**: wait about 5 seconds, then stop the camera with SIGINT (not SIGKILL) so the
  video file is finalized, and write `summary.json` (duration, max altitude, battery start
  and minimum, detection counts with confidence of 0.6 or higher).
- **Crash safety:** a power cut mid-flight leaves an `.mp4` unreadable. Record to `.mkv`,
  which stays playable when cut off, or use `rpicam-vid --segment`. Verify by killing a
  test recording with `kill -9` and confirming the file still plays.
- **Disk:** keep at most about 20 GB of sessions and delete the oldest beyond that. Log
  the size of each session.
- The log filter reads the **newest session folder**, so Dave answers about the last
  flight as a whole.
- **Bench testing:** the drone cannot arm until the transmitter is bound (college session).
  Add a `--manual` flag that starts and stops a session from the keyboard, and test the
  arm trigger by arming at the college with **props off**.
- Read-only rule still applies: the recorder never sends anything to the Pixhawk.
- **Clock:** the Pi 5 has no RTC backup battery fitted, so offline (no wifi at the field) its
  clock can be wrong at boot. Name sessions from the Pixhawk's GPS time (MAVLink
  `SYSTEM_TIME`) when available, and fall back to the Pi clock with a `-pitime` suffix.
- **Choosing a log:** the filter currently uses the newest file. Upgrade it so Python (not
  the model) picks the session: if the question contains a date ("December 9", "12/9",
  "yesterday"), use the matching session, otherwise the newest. Also add a short list of
  available sessions to the facts so "what flights do you have?" works.

### Hailo GenAI and vision extras (T9 to T11)
**Ground rules for T9 to T11:**
- Hailo's `hailo-apps` repo (github.com/hailo-ai/hailo-apps) is the source for Hailo-10H
  examples (VLM, speech, tracking). Install it in its own venv under the repo or `~/hailo-apps`.
- **Version pin:** HailoRT and firmware are 5.1.1. Use the hailo-apps release that matches
  5.1.1. Never upgrade HailoRT, the PCIe driver, or `hailo-h10-all` without asking; a
  newer HailoRT (5.2.x) exists and would mean a driver and firmware change.
- **One chip:** a second program opening the Hailo can fail with
  `HAILO_OUT_OF_PHYSICAL_DEVICES`. Find out early whether `hailo-ollama` holds the device
  while idle (detection worked while it was running, so maybe not). Prefer short one-shot
  jobs that open the device, run, and release it. Document what works in
  `docs/ai-demos.md`. This also answers T6.
- Same pattern as the logs: each model writes JSONL facts to `/srv/vortex/logs`; Dave only
  quotes them through the filter.

### T9. Object tracking (small, improves existing logs)
- Today's detection log counts frames ("dog in 212 frames" is one dog counted repeatedly).
  Add track IDs so summaries say "1 dog, visible for 14 seconds".
- Option A: the tracker in `hailo-apps` detection pipelines. Option B (fallback, no new
  dependencies): a simple IoU tracker in Python over the box coordinates rpicam already
  prints (`@ x,y wxh`).
- New JSONL fields: `track_id`, `x`, `y`, `w`, `h`. Update the filter to report unique
  objects and how long each was visible, not frame counts.

### T10. Scene description with a vision-language model (biggest demo win)
- Use the Hailo-10H VLM (Qwen2-VL family) from `hailo-apps` / the GenAI model zoo.
- First version: `vision/describe.py` grabs one frame (`rpicam-still`), gets a one-sentence
  description, appends `{t, description}` to `/srv/vortex/logs/scenes-YYYYMMDD.jsonl`,
  exits. Run on demand and from a timer (for example every 30 s during a session).
- Filter: add "Latest scene description (at HH:MM:SS): ..." to the facts, so "What's in
  front of you?" works.
- Stretch: live on-demand capture from chat via a small localhost HTTP service the filter
  calls. Only if the one-chip question is solved.
- Record how long one description takes; it goes on a slide.

### T11. Voice questions with Whisper (Michael's MacBook mic, no USB mic)
- **Design:** Michael talks into his **MacBook's built-in microphone** using the microphone
  button in **Open WebUI** in his Mac browser. Open WebUI sends the audio to a speech-to-text
  (STT) engine, puts the text in the chat, and Dave answers through the filter as usual.
  Nothing new is plugged into the Pi.
- **Browser mic needs a secure page.** Browsers only allow the microphone on `https://` or
  `localhost`. `http://vortex-pi.local:8080` will be blocked. Use an SSH tunnel from the Mac,
  then open `http://localhost:8080` (no config changes on the Pi):
  `ssh -L 8080:localhost:8080 ml@vortex-pi`
  (`tailscale serve` with HTTPS is the alternative, but it changes Tailscale config: ask first.)
- **Step 1, prove the flow (no Hailo):** Open WebUI Admin Panel, Settings, Audio, STT engine
  **Whisper (Local)**. This runs Whisper on the Pi's CPU inside the container. Confirm the
  mic button transcribes and Dave answers. Record transcription time.
- **Step 2, move Whisper to the Hailo:** wrap the Hailo Whisper example from `hailo-apps` in a
  small **OpenAI-compatible transcription service** on the Pi (`POST /v1/audio/transcriptions`,
  bound to `127.0.0.1` only, as a systemd service). Point Open WebUI's STT engine to
  **OpenAI** with base URL `http://127.0.0.1:<port>/v1` (the container uses host networking,
  so 127.0.0.1 is the Pi), Request Format **Multipart Upload**, any placeholder API key.
  Per Open WebUI's docs it sends `POST <base>/audio/transcriptions` with multipart fields
  `file` (browser audio, usually **WebM**) and `model` (for example `whisper-1`), and expects
  JSON `{"text": "..."}` back. Convert the WebM to 16 kHz mono WAV with `ffmpeg` before
  handing it to Hailo Whisper.
- **Measure both:** say the same 10 test questions on CPU Whisper and Hailo Whisper. Record
  correct transcriptions out of 10 and seconds per transcription. That table is a slide.
- **Fallback for the demo:** if Hailo Whisper is unreliable, demo CPU Whisper and show the
  measurements as "why we kept it on CPU".
- One-chip rule applies: Hailo Whisper and the LLM compete for the device. Test a voice
  question end to end at least 5 times.

### T8. CPU vs Hailo speed comparison (stretch)
- Same detection model on CPU and on the Hailo, measure FPS (frames per second) for each,
  same camera or same video file. Record the two numbers and how they were measured.

---

## 6. Presentation hygiene

- Anything that may end up in a slide: no hostnames with secrets, no tokens, no
  passwords, no wifi names. Crop the QGroundControl map; it shows Michael's house.
- Prefer short, readable terminal output for screenshots.
- `docs/ai-demos.md` is the source for Shane's slides: for each demo, one sentence on what
  it shows, the command, and a "if it fails on the day" fallback.

## 7. Style

- Short status updates. A table when comparing results.
- When something fails, report: symptom, what you checked, cause, fix. Michael uses this
  format in the presentation.
- No em dashes in docs you write for Michael.

## Handoff
The Pi goes to the school after the 2026-12-08 presentation. `docs/HANDOFF.md` is the
next owner's guide; `scripts/handoff-cleanup.sh` removes Michael's logins and network
secrets and powers off. Keep HANDOFF.md accurate when anything about the system changes.
Never run handoff-cleanup.sh yourself.

## Flight recording (added 2026-12-08)
`vrec [s]` / `vstop` / `vstat` in `shell/vortex.sh` (Mac wrappers in `shell/vortex-mac.zsh`).
Detached with setsid, records MPEG-TS (`--libav-format mpegts`), stops with SIGTERM to
rpicam-vid (background jobs without job control ignore SIGINT), then remuxes to mp4 with
ffmpeg if present. Verified only against a fake rpicam-vid: first real-hardware test pending.
