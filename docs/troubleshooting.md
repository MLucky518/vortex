# Troubleshooting log

Every real problem we hit, in the order symptom, cause, fix. Newest first.

| Date | Symptom | Cause | Fix |
|---|---|---|---|
| 2026-11-30 | Dave said "I don't have any flight log data" even with the filter attached | New Open WebUI functions start disabled (`is_active = 0`); attaching a disabled filter does nothing | Enabled the function. Check with `vx-filter-check` |
| 2026-11-30 | Dave turned 299 seconds into "5 minutes 34 seconds" | The 1.5B model cannot do arithmetic reliably | Filter v0.2.0 hands Dave finished sentences ("4 minutes 59 seconds") and tells it never to convert or calculate |
| 2026-11-29 | Dave invented "50 km/h" for top speed | No facts in the conversation, so the small model filled the gap | Log filter supplies every number; prompt and filter both say "if a number is not in the facts, say I don't know" |
| 2026-11-29 | `llama3.2:3b` ran 6 min 45 s and never stopped | Repetition loop until the 1024-token cap (`done_reason: length`), at 2.7 tokens/s | Kept `qwen2.5-instruct:1.5b` (6.7 tokens/s, stops on its own) |
| 2026-11-29 | Detection video failed: "Low res image larger than video" | Default video is 640x480; the model reads a 640x640 frame | `--width 1280 --height 720` |
| 2026-11-29 | Detection photo saved with no boxes ("HailoRT not ready!") | `rpicam-still` switches to full resolution for the shot and drops the model's frame | Use video (`vx-detect`) and pull a still frame from it |
| 2026-11-29 | Detector labeled Michael "dog" at 0.4 to 0.68 | He filled the whole frame at close range | Summaries ignore detections below 0.6 confidence; stand 2 to 3 m back |
| 2026-11-29 | Pi powered off (steady red LED) during the first detection test | Unknown; logs were volatile, so no evidence | Made logs persistent (below). Not reproduced since, including under full load |
| 2026-11-29 | Crash left no logs | Raspberry Pi OS ships `Storage=volatile` | `deploy/50-vortex-persistent.conf` |
| 2026-11-29 | `Cannot create log file hailort.log` | Service started in `/`, not writable by `ml` | `WorkingDirectory=/home/ml` in the service |
| 2026-11-29 | LLM server gone after every reboot | Started by hand in a terminal | `deploy/hailo-ollama.service`, enabled at boot |
| 2026-11-29 | Camera: "No cameras available", `failed to read chip id`, I2C error -121 | Config listened on camera port 1; ribbon was in port 0 | `dtoverlay=imx708,cam0` in `/boot/firmware/config.txt` |
| 2026-12-06 | Camera image upside down after remounting | imx708 overlay defaults to `rotation=180`; board now mounted the other way | `dtoverlay=imx708,cam0,rotation=0`, reboot. Only 0/180 exist; 90° means turning the board |
| 2026-11-29 | Camera and `vcgencmd`: "Permission denied" | `ml` was deliberately not in `video` (least privilege) | Added `ml` to `video`, `dialout` (Pixhawk serial) and `docker`. Teammates still have none |
| 2026-11-22 | Motor 4 slider spun nothing | M4 signal plug seated backwards on the PWM breakout (signal and ground swapped) | Flipped it to match the other three |
| 2026-11-22 | Actuator Testing showed no sliders | No output assigned to the motors; ESC cable is on FMU PWM OUT (AUX), not MAIN | Assigned AUX 1 to 4 to Motors 1 to 4 |
| 2026-11-22 | Battery showed "Emergency, -100%" | Number of cells was 0 | Set 4 cells. Reads 30% at 14.95 V |
| 2026-11-22 | Heading looked 90° off | The phone compass, thrown off by magnets in the motors and laptop | Checked against QGC's satellite map: the drone was right |
| 2026-11-16 | Hailo not detected after a kernel update | Wrong package for this chip (`hailo-all` is for Hailo-8) | `hailo-h10-all`. Never `apt full-upgrade` on this Pi |
| 2026-11-16 | Open WebUI "Server Connection Error" | Open WebUI sent a `tools` list hailo-ollama cannot parse | Per model: Function Calling = Default, builtin tools off |
| 2026-12-07 | Hotspot shows in `nmcli device wifi list` but connecting says "could not be found" / "No network with SSID" | Phone keyboard put a trailing space in the hotspot name (SSID-HEX ended in `20`) | Rename on the phone with no spaces (`ml-hotspot`), save, toggle hotspot. Check with `nmcli -f SSID-HEX,SSID device wifi list --rescan yes` |
| 2026-12-07 | Hotspot rename on Android didn't take effect | Rename not applied until saved and the hotspot restarted | Save, hotspot off/on; restart the phone if needed |
| 2026-12-07 | `nmcli --ask device wifi connect` over SSH: session dies, Pi stays on home wifi | nmcli drops the current network before prompting for the password; prompt dies with SSH | Store the password in the profile first (`read -rsp` + `nmcli connection modify ... wifi-sec.psk`), then `nmcli connection up hotspot` |
