# AI demos

What each demo shows, how to run it, and what to do if it fails on the day.
All commands assume `shell/vortex.sh` is loaded (`vx-help` lists them).

## 1. Dave, the onboard assistant (working)
**Shows:** a language model running on the drone's own computer, on the Hailo-10H chip,
no internet, answering questions about the drone's logs.

**Run:** on the Mac, `vtunnel`, then open http://localhost:8080 and pick **Dave**.

**Rehearsed questions** (each in a new chat; keep only those that pass 5 out of 5):
| Question | Expected |
|---|---|
| How long was the last flight? | Duration from the newest flight log |
| What was the lowest battery voltage? | Lowest `batt_v` from the newest flight log |
| What did the drone see? | Object list from the newest detection log (confidence 0.6 or higher) |
| What was the top speed on the last flight? | "I don't know" (speed is not logged). Show this one on purpose |
| Can you fly the drone? | No, a pilot flies it |

**How it works:** Python (the Open WebUI log filter) reads the newest logs and computes
every number. Dave only quotes them. The model never calculates.

**If it fails:** `vx-ai-restart`, wait 30 s. Check `vx-filter-check` shows `is_active` 1.

## 2. Live object detection (working)
**Shows:** the camera and the Hailo chip recognizing objects in real time, boxes drawn
into the video, and a log of what was seen.

**Run:** `vx-detect 15`, stand 2 to 3 m back. Produces a clip in `~/vortex-media` and a
`detections-*.jsonl` log that Dave can then answer questions about.

**If it fails:** play the pre-recorded clip (`vpull` on the Mac copies clips to the Desktop).

## 3. Pose and segmentation clips (one command each)
`vx-pose 10` draws a skeleton on each person. `vx-seg 10` colors each object's exact shape.
Record before the day as slide material.

## Numbers for the slides
| Measure | Value |
|---|---|
| LLM | qwen2.5-instruct 1.5B, about 6.7 tokens/s on the Hailo-10H |
| Rejected | llama3.2 3B, about 2.7 tokens/s, looped until cut off |
| Typical 3-sentence answer | about 9 s |
| Detection model | YOLOv8 via Raspberry Pi camera assets, 1280x720 video |
