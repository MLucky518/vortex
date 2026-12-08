#!/usr/bin/env python3
"""Vortex telemetry logger: record the Pixhawk's telemetry to a JSONL flight log.

READ-ONLY. This opens the Pixhawk's USB serial port and only LISTENS to the MAVLink
messages PX4 already broadcasts. It never sends a single byte: no heartbeat, no
commands, no parameter reads or writes. It cannot arm, move or reconfigure anything.

Writes one JSON object per second to /srv/vortex/logs/flight-YYYYMMDD-HHMMSS.jsonl,
with the same field names as the fake log (t, alt, batt_v, mode) so Dave's filter
works unchanged, plus armed, batt_pct, lat, lon, sats, fix, heading, speed.

    /srv/vortex/venv-logger/bin/python logger/telemetry_logger.py --seconds 600

Normally started by `vrec` and stopped by `vstop` (shell/vortex.sh).
The file is created only once the Pixhawk is heard, so no Pixhawk = no empty log.
If the USB cable drops mid-recording it keeps retrying and appends to the same file.
"""
import argparse
import json
import os
import signal
import sys
import time
from datetime import datetime

from pymavlink import mavutil

STOP = False


def _stop(signum, frame):
    global STOP
    STOP = True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--device", default="/dev/ttyACM0")
    ap.add_argument("--baud", type=int, default=57600)
    ap.add_argument("--out-dir", default="/srv/vortex/logs")
    ap.add_argument("--ts", default=None, help="timestamp for the file name (vrec passes its own)")
    ap.add_argument("--seconds", type=float, default=0, help="stop after this long; 0 = until stopped")
    ap.add_argument("--pidfile", default=None, help="write our PID here (vstop uses it)")
    args = ap.parse_args()
    if args.pidfile:
        with open(args.pidfile, "w") as f:
            f.write(str(os.getpid()))

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)

    ts = args.ts or datetime.now().strftime("%Y%m%d-%H%M%S")
    path = os.path.join(args.out_dir, f"flight-{ts}.jsonl")
    start = time.monotonic()
    deadline = start + args.seconds if args.seconds > 0 else None

    state = {"alt": None, "batt_v": None, "batt_pct": None, "mode": None, "armed": None,
             "lat": None, "lon": None, "sats": None, "fix": None, "heading": None, "speed": None}
    out = None
    t0 = None          # time of first sample, so t starts at 0 like the fake log
    next_write = 0.0
    conn = None

    while not STOP and (deadline is None or time.monotonic() < deadline):
        if conn is None:
            if not os.path.exists(args.device):
                time.sleep(1)
                continue
            try:
                conn = mavutil.mavlink_connection(args.device, baud=args.baud, autoreconnect=False)
                print(f"listening on {args.device}", flush=True)
            except Exception as e:
                print(f"open failed ({type(e).__name__}), retrying", flush=True)
                conn = None
                time.sleep(2)
                continue

        try:
            msg = conn.recv_match(blocking=True, timeout=1)
        except Exception as e:  # cable pulled, port vanished
            print(f"link lost ({type(e).__name__}), retrying", flush=True)
            try:
                conn.close()
            except Exception:
                pass
            conn = None
            time.sleep(1)
            continue

        if msg is not None:
            kind = msg.get_type()
            if kind == "HEARTBEAT" and msg.get_srcComponent() == 1 and msg.type != mavutil.mavlink.MAV_TYPE_GCS:
                state["armed"] = bool(msg.base_mode & mavutil.mavlink.MAV_MODE_FLAG_SAFETY_ARMED)
                state["mode"] = conn.flightmode
            elif kind == "GLOBAL_POSITION_INT":
                state["alt"] = round(msg.relative_alt / 1000.0, 2)
                state["lat"] = msg.lat / 1e7 if msg.lat else None
                state["lon"] = msg.lon / 1e7 if msg.lon else None
                if msg.hdg != 65535:
                    state["heading"] = round(msg.hdg / 100.0, 1)
            elif kind == "SYS_STATUS":
                if msg.voltage_battery not in (0, 65535):
                    state["batt_v"] = round(msg.voltage_battery / 1000.0, 2)
                if msg.battery_remaining >= 0:
                    state["batt_pct"] = msg.battery_remaining
            elif kind == "GPS_RAW_INT":
                state["sats"] = msg.satellites_visible
                state["fix"] = msg.fix_type
            elif kind == "VFR_HUD":
                state["speed"] = round(msg.groundspeed, 2)

        now = time.monotonic()
        if state["mode"] is not None and now >= next_write:   # mode set = Pixhawk heard
            if out is None:
                out = open(path, "a", encoding="utf-8")
                t0 = now
                print(f"logging to {path}", flush=True)
            row = {"t": round(now - t0, 1), "time": datetime.now().isoformat(timespec="seconds")}
            row.update(state)
            out.write(json.dumps(row) + "\n")
            out.flush()
            next_write = now + 1.0

    if out:
        out.close()
        print(f"stopped, log: {path}", flush=True)
    else:
        print("stopped, Pixhawk never heard, no log written", flush=True)


if __name__ == "__main__":
    sys.exit(main())
