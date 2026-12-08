"""
title: Vortex Flight Log Filter
author: Vortex team (CIS 116, SUNY Ulster)
version: 0.3.0
description: Reads the newest flight log and detection log from /logs, computes the facts in Python, and hands them to Dave so he never has to calculate or guess.
"""

import glob
import json
import os
from datetime import datetime

from pydantic import BaseModel, Field


class Filter:
    class Valves(BaseModel):
        log_dir: str = Field(
            default="/logs",
            description="Folder with the JSONL logs, as seen inside the Open WebUI container",
        )
        min_conf: float = Field(
            default=0.6,
            description="Ignore detections below this confidence (0 to 1)",
        )
        max_labels: int = Field(
            default=5,
            description="List at most this many object types, most frequent first",
        )

    def __init__(self):
        self.valves = self.Valves()

    # ---------- helpers ----------

    def _newest(self, pattern):
        files = glob.glob(os.path.join(self.valves.log_dir, pattern))
        return max(files, key=os.path.getmtime) if files else None

    @staticmethod
    def _read_jsonl(path):
        rows = []
        with open(path, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if not line:
                    continue
                try:
                    rows.append(json.loads(line))
                except json.JSONDecodeError:
                    continue  # skip a half-written last line
        return rows

    @staticmethod
    def _nums(rows, key):
        out = []
        for r in rows:
            try:
                out.append(float(r[key]))
            except (KeyError, TypeError, ValueError):
                pass
        return out

    # ---------- flight facts ----------

    def _flight_facts(self):
        path = self._newest("flight-*.jsonl")
        if not path:
            return ["No flight log is available."]
        rows = self._read_jsonl(path)
        name = os.path.basename(path)
        if not rows:
            return [f"The latest flight log ({name}) is empty."]

        facts = [f"Latest flight log: {name} ({len(rows)} samples)"]

        t = self._nums(rows, "t")
        # Real logs (logger/telemetry_logger.py) carry "armed": count only armed time as
        # flight, so time on the ground before takeoff and after landing is not "flight".
        if any("armed" in r for r in rows):
            armed_t = self._nums([r for r in rows if r.get("armed") is True], "t")
            if len(armed_t) < 2:
                facts.append(
                    "The drone was never armed in this log, so it did not fly "
                    "(bench test or ground recording only)"
                )
            t = armed_t
        if len(t) >= 2:
            dur = int(round(max(t) - min(t)))
            mins, secs = divmod(dur, 60)
            facts.append(
                f"Flight duration: {mins} minute{'s' if mins != 1 else ''} "
                f"{secs} second{'s' if secs != 1 else ''} ({dur} seconds total)"
            )

        alt = self._nums(rows, "alt")
        if alt:
            facts.append(f"Maximum altitude: {max(alt):.1f} meters")

        bv = self._nums(rows, "batt_v")
        if bv:
            facts.append(f"Battery voltage at start: {bv[0]:.2f} volts")
            facts.append(f"Lowest battery voltage: {min(bv):.2f} volts")
            facts.append(f"Battery voltage at end: {bv[-1]:.2f} volts")

        modes = []
        for r in rows:
            m = r.get("mode")
            if m and (not modes or modes[-1] != m):
                modes.append(m)
        if modes:
            facts.append("Flight modes, in order: " + " then ".join(modes))

        return facts

    # ---------- detection facts ----------

    def _detection_facts(self):
        path = self._newest("detections-*.jsonl")
        if not path:
            return ["No camera detection log is available."]
        rows = self._read_jsonl(path)
        name = os.path.basename(path)

        kept = []
        for r in rows:
            try:
                if float(r.get("conf", 0)) >= self.valves.min_conf and r.get("label"):
                    kept.append(r)
            except (TypeError, ValueError):
                pass

        if not kept:
            # Dave is told to copy the 'Everything the camera detected' line, so it must
            # exist even when the log is empty, or he answers with the bare phrase.
            return [
                f"Latest camera detection log: {name}",
                f"Everything the camera detected: nothing "
                f"(no object with confidence {self.valves.min_conf:.2f} or higher)",
            ]

        stats = {}
        for r in kept:
            s = stats.setdefault(r["label"], {"frames": 0, "best": 0.0, "first": None, "last": None})
            s["frames"] += 1
            s["best"] = max(s["best"], float(r["conf"]))
            ts = r.get("t")
            if ts:
                s["first"] = s["first"] or ts
                s["last"] = ts

        ranked = sorted(stats.items(), key=lambda kv: -kv[1]["frames"])
        top = ranked[: self.valves.max_labels]

        facts = [
            f"Latest camera detection log: {name} "
            f"(only detections with confidence {self.valves.min_conf:.2f} or higher are counted)",
            "Everything the camera detected, most frequent first: "
            + ", ".join(f"{label} (highest confidence {s['best']:.2f})" for label, s in top)
            + ("" if len(ranked) <= len(top) else f", plus {len(ranked) - len(top)} rarer objects"),
        ]
        for label, s in top:
            frames = f"{s['frames']} frame" + ("" if s["frames"] == 1 else "s")
            line = f"Detected '{label}' in {frames}, highest confidence {s['best']:.2f}"
            try:
                first = datetime.fromisoformat(s["first"])
                last = datetime.fromisoformat(s["last"])
                secs = (last - first).total_seconds()
                line += f", seen between {first:%H:%M:%S} and {last:%H:%M:%S} (about {secs:.0f} seconds)"
            except (TypeError, ValueError):
                pass
            facts.append(line)
        return facts

    # ---------- Open WebUI hook ----------

    def inlet(self, body: dict, __user__: dict = None) -> dict:
        try:
            facts = self._flight_facts() + self._detection_facts()
        except Exception as e:  # never break the chat because of a bad log
            facts = [f"The logs could not be read ({type(e).__name__})."]

        block = (
            "\n\nFACTS FROM THE DRONE'S LOGS (computed by the onboard computer):\n"
            + "\n".join(f"- {f}" for f in facts)
            + "\n\nWhen asked about the last flight or what the drone saw, answer using only these facts. "
            "Copy the wording and numbers exactly as written; never convert units or calculate. "
            "If asked what the drone saw or detected, copy the 'Everything the camera detected' line. "
            "If a number is not in these facts, say you don't know."
        )

        messages = body.get("messages", [])
        if messages and messages[0].get("role") == "system":
            messages[0]["content"] = (messages[0].get("content") or "") + block
        else:
            messages.insert(0, {"role": "system", "content": block.strip()})
        body["messages"] = messages
        return body
