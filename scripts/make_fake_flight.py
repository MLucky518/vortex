#!/usr/bin/env python3
"""Write a fake 5-minute flight log to /srv/vortex/logs for testing Dave's log filter.

Profile: TAKEOFF climbs to 15 m over 20 s, POSCTL hovers 15 m +/- 3 m,
LAND descends over the last 30 s. Battery sags from about 16.4 V to 14.9 V.
"""
import json
import math
import os
import random
import sys
from datetime import datetime

out_dir = sys.argv[1] if len(sys.argv) > 1 else "/srv/vortex/logs"
path = os.path.join(out_dir, datetime.now().strftime("flight-%Y%m%d-%H%M%S.jsonl"))

with open(path, "w", encoding="utf-8") as f:
    for t in range(300):
        if t < 20:
            mode, alt = "TAKEOFF", 15.0 * t / 20
        elif t < 270:
            mode, alt = "POSCTL", 15.0 + 3.0 * math.sin(t / 15) + random.uniform(-0.2, 0.2)
        else:
            mode, alt = "LAND", max(0.0, 15.0 * (299 - t) / 29)
        batt = 16.4 - 1.5 * t / 299 + random.uniform(-0.03, 0.03)
        f.write(json.dumps({"t": t, "alt": round(alt, 2), "batt_v": round(batt, 2), "mode": mode}) + "\n")

print(path)
