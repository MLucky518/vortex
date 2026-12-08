# Vortex one-step commands for the Pi (vortex-pi). Bash.
#
# Install once:
#   echo 'source /srv/vortex/vortex/shell/vortex.sh' >> ~/.bashrc && source ~/.bashrc
# Then type:  vx-help

VORTEX_REPO="${VORTEX_REPO:-/srv/vortex/vortex}"
VORTEX_LOGS="${VORTEX_LOGS:-/srv/vortex/logs}"
VORTEX_MEDIA="${VORTEX_MEDIA:-$HOME/vortex-media}"
VORTEX_ASSETS="/usr/share/rpi-camera-assets"
VORTEX_LOGGER_PY="${VORTEX_LOGGER_PY:-/srv/vortex/venv-logger/bin/python}"

vx-help() {
  cat <<'EOF'
Vortex commands
  vx               cd into the repo
  vx-health        one-screen status: power, Hailo, camera, LLM, Open WebUI, Pixhawk, logs
  vx-power         live input voltage and throttle flags (Ctrl-c to stop)
  vx-models        list the LLM models the Hailo server has downloaded
  vx-ai-restart    restart the LLM server and Open WebUI (asks for sudo)
  vx-ai-logs       last 50 lines of the LLM server log
  vx-filter-check  is the Open WebUI log filter enabled? (is_active must be 1)
  vx-chat          is Open WebUI (Dave) up, and the addresses to open it from a phone or laptop
  vrec [s]         FLIGHT: start recording video + detection log + Pixhawk telemetry
                   (if plugged in by USB) in the background,
                   stops by itself after s seconds (default 600 = 10 min). Survives SSH dropping
  vstop            FLIGHT: stop the recording early (file is finalized properly)
  vstat            FLIGHT: recording? which file, how long, detections so far
  vx-detect [s]    record a detection clip + detection log, default 15 s
  vx-pose [s]      record a pose-estimation clip, default 10 s
  vx-seg [s]       record a segmentation clip, default 10 s
  vx-fakeflight    write a fake flight log for Dave to read
  vx-logs          newest log files
  vx-media         newest recorded clips (pull them with vpull on the Mac)
  vx-telemetry     print live telemetry from the Pixhawk over USB (read-only)
  vx-off           shut the Pi down safely (wait for the green light to stop)
EOF
}

vx() { cd "$VORTEX_REPO" || return 1; }

vx-health() {
  local ok="OK" bad="CHECK"
  printf '%-14s %s\n' "kernel" "$(uname -r)"
  printf '%-14s %s\n' "power" "$(vcgencmd get_throttled 2>/dev/null)  $(vcgencmd pmic_read_adc EXT5V_V 2>/dev/null | awk -F= '{print $2}')"
  if hailortcli fw-control identify 2>/dev/null | grep -q HAILO10H; then
    printf '%-14s %s\n' "hailo" "$ok (HAILO10H)"; else printf '%-14s %s\n' "hailo" "$bad: not detected"; fi
  if rpicam-hello --list-cameras 2>/dev/null | grep -q imx708; then
    printf '%-14s %s\n' "camera" "$ok (imx708)"; else printf '%-14s %s\n' "camera" "$bad: not detected (dmesg | grep -i imx708)"; fi
  printf '%-14s %s\n' "llm server" "$(systemctl is-active hailo-ollama)"
  printf '%-14s %s\n' "open-webui" "$(docker ps --filter name=open-webui --format '{{.Status}}' 2>/dev/null || echo 'docker not reachable')"
  if ls /dev/ttyACM* >/dev/null 2>&1; then
    printf '%-14s %s\n' "pixhawk" "$ok ($(ls /dev/ttyACM* | tr '\n' ' '))"; else printf '%-14s %s\n' "pixhawk" "not on USB"; fi
  printf '%-14s %s\n' "logs" "$(ls "$VORTEX_LOGS" 2>/dev/null | wc -l) files in $VORTEX_LOGS"
  printf '%-14s %s\n' "network" "$(nmcli -t -f NAME connection show --active 2>/dev/null | grep -v '^lo$' | tr '\n' ' ')"
}

vx-power() { watch -n 0.5 'vcgencmd get_throttled; vcgencmd pmic_read_adc EXT5V_V'; }

vx-models() {
  curl -s http://localhost:8000/api/tags \
    | python3 -c 'import sys,json; [print(m["name"], round(m["size"]/1e9,2), "GB") for m in json.load(sys.stdin)["models"]]'
}

vx-ai-restart() { sudo systemctl restart hailo-ollama && docker restart open-webui >/dev/null && echo "restarted; Open WebUI takes about 30 s"; }

vx-ai-logs() { journalctl -u hailo-ollama -n 50 --no-pager 2>/dev/null || sudo journalctl -u hailo-ollama -n 50 --no-pager; }

vx-filter-check() {
  docker exec open-webui python3 -c "import sqlite3;c=sqlite3.connect('/app/backend/data/webui.db');[print(r) for r in c.execute('select id,is_active,is_global from function')]"
}

vx-chat() {
  local code ip
  code=$(curl -s -o /dev/null -m 3 -w '%{http_code}' http://localhost:8080/ 2>/dev/null)
  if [[ "$code" == "200" ]]; then echo "Open WebUI is UP. Open Dave in a browser at:"
  else echo "Open WebUI is NOT answering (HTTP ${code:-none}). Try: vx-ai-restart"; fi
  # Tailscale: works from anywhere the phone/laptop also runs Tailscale
  if ip=$(tailscale ip -4 2>/dev/null | head -1) && [[ -n "$ip" ]]; then
    echo "  Tailscale:  http://vortex-pi:8080   (or http://$ip:8080)"
  fi
  # Wifi / hotspot: works from a device on the same network (the phone running the hotspot)
  ip -4 -o addr show 2>/dev/null | awk '$2 ~ /^(wlan|eth)/ {split($4, a, "/"); print $2, a[1]}' \
    | while read -r dev ip; do echo "  ${dev}:      http://$ip:8080   (same wifi or the phone's hotspot)"; done
  echo "Pick Dave from the model list. Mic button needs https or localhost (see CLAUDE.md T11)."
}

_vx_countdown() { local i; for i in 3 2 1; do echo "$i..."; sleep 1; done; echo "RECORDING ${1}s"; }

# The Hailo chip runs one program at a time. hailo-ollama keeps Dave's model on the chip
# for 5 minutes after his last answer; detection started in that window records video
# with NO detections. Warn (but still record) so that never happens silently.
_vx_chip_check() {
  local exp
  exp=$(curl -s -m 2 http://localhost:8000/api/ps 2>/dev/null \
    | python3 -c 'import sys,json
try:
    m = json.load(sys.stdin).get("models", [])
    print(m[0].get("expires_at", "") if m else "")
except Exception:
    print("")' 2>/dev/null)
  [[ -z "$exp" ]] && return 0
  echo "WARNING: Dave is holding the AI chip until $(date -d "$exp" +%H:%M:%S 2>/dev/null || echo 'about 5 min after his last answer')."
  echo "         Video records, but detection will NOT run until then."
  echo "         Free the chip now with: vx-ai-restart   (then start again)"
  return 1
}

vx-detect() {
  local secs="${1:-15}" ts; ts=$(date +%Y%m%d-%H%M%S)
  mkdir -p "$VORTEX_MEDIA"
  local vid="$VORTEX_MEDIA/detect-$ts.mp4" out="$VORTEX_LOGS/detections-$ts.jsonl"
  _vx_chip_check
  _vx_countdown "$secs"
  rpicam-vid -n -v 2 -t "$((secs * 1000))" --width 1280 --height 720 --codec libav -o "$vid" \
    --post-process-file "$VORTEX_ASSETS/hailo_yolov8_inference.json" 2>&1 \
    | grep --line-buffered "Object:" \
    | sed -u -E 's/.*Object: ([a-z ]+)\[[0-9]+\] \(([0-9.]+)\).*/\1|\2/' \
    | while IFS='|' read -r label conf; do
        printf '{"t":"%s","label":"%s","conf":%s}\n' "$(date -Iseconds)" "$label" "$conf"
      done > "$out"
  echo "video: $vid"
  echo "log:   $out ($(wc -l < "$out") detections)"
}

vx-pose() {
  local secs="${1:-10}"; mkdir -p "$VORTEX_MEDIA"
  _vx_countdown "$secs"
  rpicam-vid -n -t "$((secs * 1000))" --width 1280 --height 720 --codec libav \
    -o "$VORTEX_MEDIA/pose-$(date +%Y%m%d-%H%M%S).mp4" \
    --post-process-file "$VORTEX_ASSETS/hailo_yolov8_pose.json" && vx-media
}

vx-seg() {
  local secs="${1:-10}"; mkdir -p "$VORTEX_MEDIA"
  _vx_countdown "$secs"
  rpicam-vid -n -t "$((secs * 1000))" --width 1280 --height 720 --framerate 20 --codec libav \
    -o "$VORTEX_MEDIA/seg-$(date +%Y%m%d-%H%M%S).mp4" \
    --post-process-file "$VORTEX_ASSETS/hailo_yolov5_segmentation.json" && vx-media
}

# ---- Flight recording: start before arming, stop after landing ------------------
# Runs detached (setsid), so it keeps recording when the drone flies out of wifi
# range and the SSH session dies. Records MPEG-TS (.ts): stays playable even if
# killed or if power dies mid-flight. When it ends, it's converted to .mp4 (if
# ffmpeg is installed) so QuickTime plays it. State lives in ~/.vortex-rec.
VORTEX_REC_STATE="$HOME/.vortex-rec"

_vrec_pid() {
  local pid
  [[ -f "$VORTEX_REC_STATE/pid" ]] || return 1
  pid=$(cat "$VORTEX_REC_STATE/pid")
  kill -0 "$pid" 2>/dev/null && echo "$pid"
}

vrec() {
  local secs="${1:-600}" ts vid out
  if _vrec_pid >/dev/null; then echo "Already recording:"; vstat; return 1; fi
  _vx_chip_check
  ts=$(date +%Y%m%d-%H%M%S)
  mkdir -p "$VORTEX_MEDIA" "$VORTEX_REC_STATE"
  vid="$VORTEX_MEDIA/flight-$ts.ts"; out="$VORTEX_LOGS/detections-$ts.jsonl"
  local tel="$VORTEX_LOGS/flight-$ts.jsonl"
  printf '%s\n%s\n%s\n%s\n%s\n' "$vid" "$out" "$(date +%s)" "$secs" "$tel" > "$VORTEX_REC_STATE/info"
  rm -f "$VORTEX_REC_STATE/pid" "$VORTEX_REC_STATE/logpid"
  # Telemetry logger (read-only, listens to the Pixhawk on USB). Writes nothing if no Pixhawk.
  if [[ -x "$VORTEX_LOGGER_PY" ]]; then
    setsid "$VORTEX_LOGGER_PY" "$VORTEX_REPO/logger/telemetry_logger.py" --seconds "$secs" --ts "$ts" \
      --pidfile "$VORTEX_REC_STATE/logpid" </dev/null >"$VORTEX_REC_STATE/logger.out" 2>&1 &
    disown 2>/dev/null
  fi
  setsid bash -c '
    echo $$ > "$1/pid"
    rpicam-vid -n -v 2 -t "$2" --width 1280 --height 720 --codec libav --libav-format mpegts -o "$3" \
      --post-process-file "$4" 2>&1 \
    | grep --line-buffered "Object:" \
    | sed -u -E "s/.*Object: ([a-z ]+)\[[0-9]+\] \(([0-9.]+)\).*/\1|\2/" \
    | while IFS="|" read -r label conf; do
        printf "{\"t\":\"%s\",\"label\":\"%s\",\"conf\":%s}\n" "$(date -Iseconds)" "$label" "$conf"
      done > "$5"
    if command -v ffmpeg >/dev/null && ffmpeg -nostdin -loglevel error -y -i "$3" -c copy "${3%.ts}.mp4"; then
      rm -f "$3"
    fi
    rm -f "$1/pid"
  ' _ "$VORTEX_REC_STATE" "$((secs * 1000))" "$vid" "$VORTEX_ASSETS/hailo_yolov8_inference.json" "$out" \
    </dev/null >/dev/null 2>&1 &
  disown 2>/dev/null
  sleep 3
  if _vrec_pid >/dev/null && pgrep -x rpicam-vid >/dev/null; then
    echo "RECORDING (auto-stop in ${secs}s). vstop to stop early."
    echo "video: $vid"
    if [[ -e /dev/ttyACM0 ]]; then echo "telemetry: Pixhawk on USB, logging to $tel"
    else echo "telemetry: Pixhawk NOT on USB (plug it in; the logger keeps waiting for it)"; fi
  else
    echo "Recording did not start. Try: vx-detect 5  (shows the camera error)"; return 1
  fi
}

vstop() {
  local pid i
  pid=$(_vrec_pid) || { echo "Not recording."; return 0; }
  # TERM, not INT: background jobs started without job control (ssh from the Mac,
  # Termius) ignore SIGINT. The .ts file is valid however rpicam-vid exits.
  pkill -TERM -g "$pid" -x rpicam-vid
  [[ -f "$VORTEX_REC_STATE/logpid" ]] && kill -TERM "$(cat "$VORTEX_REC_STATE/logpid")" 2>/dev/null
  echo "Stopping..."
  for i in $(seq 1 20); do _vrec_pid >/dev/null || break; sleep 1; done
  if _vrec_pid >/dev/null; then echo "Still finishing (converting to mp4). Run vstat in a few seconds."; fi
  vstat
}

vstat() {
  local vid out start secs tel now f last
  if [[ -f "$VORTEX_REC_STATE/info" ]]; then
    { read -r vid; read -r out; read -r start; read -r secs; read -r tel; } < "$VORTEX_REC_STATE/info"
  fi
  if _vrec_pid >/dev/null; then
    now=$(date +%s); echo "RECORDING for $((now - start))s of ${secs}s"
  else
    echo "Not recording. Last recording:"
  fi
  if [[ -n "${vid:-}" ]]; then
    for f in "$vid" "${vid%.ts}.mp4"; do [[ -f "$f" ]] && echo "video: $f ($(du -h "$f" | cut -f1))"; done
  fi
  [[ -n "${out:-}" ]] && echo "log:   $out ($(wc -l < "$out" 2>/dev/null || echo 0) detections)"
  if [[ -n "${tel:-}" && -f "$tel" ]]; then
    last=$(tail -n 1 "$tel" | python3 -c 'import sys,json
try:
    r = json.loads(sys.stdin.read()); print("mode {mode}, armed {armed}, alt {alt} m, batt {batt_v} V, sats {sats}".format(**r))
except Exception: print("?")' 2>/dev/null)
    echo "telem: $tel ($(wc -l < "$tel") rows; now: $last)"
  elif [[ -n "${tel:-}" ]]; then
    echo "telem: none (Pixhawk not heard)"
  fi
}

vx-fakeflight() { python3 "$VORTEX_REPO/scripts/make_fake_flight.py" "$VORTEX_LOGS"; }

vx-logs() { ls -lt "$VORTEX_LOGS" | head -10; }

vx-media() { ls -lt "$VORTEX_MEDIA" 2>/dev/null | head -10; }

vx-telemetry() {
  (cd "$VORTEX_REPO" && DRONE_ADDRESS=serial:///dev/ttyACM0:57600 uv run python 01_telemetry.py)
}

vx-off() { echo "Shutting down. Unplug only after the green light stops."; sudo poweroff; }
