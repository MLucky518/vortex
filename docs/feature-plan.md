# Vortex: feature plan

**As of 2026-12-06.** Presentation Tuesday 2026-12-08, 11 a.m.

Vortex is a Holybro X500 V2 quadcopter (Pixhawk 6C, PX4 1.16) carrying a Raspberry Pi 5
with a Hailo-10H AI accelerator. The flight controller flies; the Pi watches, records and
talks. Nothing on the Pi is ever in the flight control loop.

## Working today
| Feature | What it does |
|---|---|
| Onboard LLM ("Dave") | qwen2.5 1.5B on the Hailo-10H, served by hailo-ollama, chat through Open WebUI. No internet needed |
| Log-grounded answers | A Python filter reads the newest flight and detection logs and hands Dave exact facts; Dave quotes, never calculates |
| Live object detection | YOLOv8 on the Hailo, boxes drawn into 720p video |
| Detection log | Every detection written as JSONL (time, label, confidence) for Dave to summarize |
| Survives reboot | LLM server and Open WebUI start on boot; logs persist across crashes |
| Remote access | Tailscale, per-person accounts, least-privilege groups |

## Planned, in priority order
| # | Feature | What it adds | Effort | Risk |
|---|---|---|---|---|
| 1 | **Object tracking** | IDs objects across frames: "1 dog, visible 14 s" instead of "dog in 212 frames" | Small | Low. Plain-Python fallback needs no new software |
| 2 | **Scene description (vision-language model)** | Camera frame in, one sentence out: "a dog lying on a gray rug". Dave answers "what's in front of you?" | Medium | Medium. Sharing the one Hailo chip with the LLM is untested |
| 3 | **Real telemetry logger** | Reads altitude, battery, mode and GPS from the Pixhawk over USB (read-only) into the same log format Dave already reads | Medium | Low. Needs the Pixhawk on the Pi's USB |
| 4 | **Voice questions** | Ask Dave out loud through the MacBook mic. Whisper speech-to-text, first on the Pi's CPU, then on the Hailo, with accuracy and speed measured both ways | Medium | Medium. Small Whisper models are reported as rough on accuracy |
| 5 | **Flight recorder** | Starts video, detections and telemetry when the drone arms, stops on disarm, one folder per flight, crash-safe video | Medium | Medium. Arm trigger can only be tested with the transmitter |
| 6 | CPU vs Hailo comparison | Same model on both, frames per second side by side | Small | Low |

## After the presentation
- **Geotagged detections:** join the detection log with GPS from the telemetry log, so
  Dave can say *where* the drone saw something, and plot it on a map. A natural
  search-and-rescue demo.
- **Choose a flight by date:** "what did you see on December 8?" picks the right session
  in Python, not in the model.
- **Power from the flight battery:** a 5V 5A regulator (BEC) replaces the power bank:
  lighter, full power for the Pi 5, no second battery to charge.
- **Proper camera mount:** a printed bracket with vibration damping.
- **Automated rebuild:** `deploy/install.sh` sets up a fresh Pi from the repo in one
  command, including pushing the log filter into Open WebUI through its API.

## Design rules we learned
1. **The model never does arithmetic.** Python computes; the model phrases.
2. **Small models invent.** Every number must come from a log, and "I don't know" is a
   feature.
3. **One chip, one job at a time** until shared use of the Hailo is proven.
4. **Read-only to the flight controller.** The Pi never sends commands that could move
   the motors.
