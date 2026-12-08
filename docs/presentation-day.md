# Presentation plan: Tuesday 2026-12-08, 11 a.m.

## Sunday 12/6 (hardware day)
- [ ] Standoffs on, Pi + AI HAT stacked and screwed down
- [ ] Pi bracket mounted: zip tie at the top, velcro around the pillars, tug test
- [ ] Camera: electrical tape on the back of the board, foam pad, onto the gimbal plate,
      backup zip tie through a corner hole, lens above the landing gear
- [ ] Ribbon run through the extension: gentle curves, no sharp fold at any connector
- [ ] `rpicam-hello --list-cameras` still shows imx708 after mounting
- [ ] Power bank placed (rules in the section below) and strapped
- [ ] Power bank test: Pi on the bank only, run `vx-detect 15` and a Dave chat while
      `vx-power` runs in a second window. Pass: `throttled=0x0`, voltage above about 4.9 V,
      no reboot
- [ ] Receiver: LED flashes slowly with the Pixhawk on USB (powered, not yet bound)
- [ ] Balance check: lift the drone by two fingers under the center of the frame. It
      should hang level. If it tips, move the bank
- [ ] Tilt check in QGC (props off): nose up shows nose up, roll right shows right side down
- [ ] Teach the Pi the phone hotspot (`docs/school-network.md`)

## Monday 12/7 (software and rehearsal)
- [ ] Commit everything to the repo (T0)
- [ ] Record slide clips: detection, pose, segmentation (`vx-detect`, `vx-pose`, `vx-seg`)
- [ ] Rehearse the Dave questions in `docs/ai-demos.md`, 5 runs each, keep the passes
- [ ] Hotspot rehearsal: phone hotspot only, reboot the Pi, `vpi` + `vx-health` + `vtunnel`
- [ ] **Charge both flight batteries** (needs a charger: confirm one exists)
- [ ] Charge the power banks and the phone
- [ ] Pack (list below)

## Tuesday 12/8
| Time | Step |
|---|---|
| 8:30 to 9:00 | Arrive. Batteries stay warm inside |
| +0:10 | Phone hotspot on, Pi powered, `vx-health` |
| +0:20 | **Bind** transmitter to receiver (props OFF): transmitter on within 1 m, hold the receiver's ID SET button 1 s, LED stops flashing |
| +0:30 | Transmitter model type: multirotor. **Radio calibration** in QGC |
| +0:40 | Flight modes on a switch (Position, Altitude, Land) and a **kill switch** |
| +0:50 | RC loss test: transmitter off, QGC shows Return (props off) |
| +0:55 | Outdoor heading check; tilt check again |
| +1:00 | Props on, matched: CCW on M1 and M2, CW on M3 and M4. Check every nut |
| +1:10 | **Maiden hover:** Position mode, 1 to 2 m, 30 s, land |
| 11:00 | Present |

**Go/no-go:** if the maiden hover isn't clean, no flight for the audience. Show the motor
test, the configuration, and the AI demos on the bench.

## Power bank placement rules
1. Within **8 cm** of the Pi's USB-C power port (the built-in cable is 8 cm), with a gentle
   curve in the cable
2. As close to the **center** of the frame as possible; if it must be off center, put it
   opposite the heaviest thing on that side
3. Not under the GPS mast, not near prop arcs, not blocking the Pi's cooler
4. Strapped with velcro on two axes so it can't slide; never by the cable
5. Only the Pi plugged in (two outputs drop it to 15 W total)

## Packing list
- Drone (props bagged and labeled M1 to M4), prop nuts, pliers
- Both flight batteries, charged, in the LiPo bag
- Transmitter (from Ty / the college) and its manual on your phone
- Laptop with QGroundControl, charger
- Pi's **official wall supply** and a power strip (fallback for the AI demos)
- Both power banks, charged (one is the other team's)
- Phone + charging cable (hotspot)
- Spare zip ties, velcro straps, electrical tape, foam pads
- Power bank receipt for the professor

## Flight recording (video + detection log)
Same commands on the Pi, the Mac (`vortex-mac.zsh`) and Termius on the phone:
- `vrec 300`: start, auto-stops after 300 s (default 600). Start **before arming**.
- `vstat`: recording? how long, how many detections
- `vstop`: stop early, **after disarming**
- Mac: `vlast` copies the newest flight video to the Desktop and opens it
Recording runs detached on the Pi: losing wifi mid-flight doesn't stop it. Video is saved
as `.ts` (survives a crash or dead battery) and converted to `.mp4` when it ends, if
ffmpeg is installed (`sudo apt install -y ffmpeg`). Tested 2026-12-08 against a fake
camera only: run one real `vrec 20` / `vstop` on the Pi before relying on it.

## Monday night, before the drive (after the last Claude Code session)
Everything committed and pushed first: after this the Pi can't push.
- [ ] `git -C /srv/vortex/vortex status` is clean and `git log origin/main -1` shows the last commit
- [ ] Claude Code: `claude` → `/logout`, then remove it: `which claude` to find the binary,
      delete it and `~/.local/share/claude`, `~/.claude`, `~/.claude.json`
- [ ] `gh auth logout`, then revoke on GitHub: Settings → Applications → Authorized OAuth Apps → GitHub CLI
- [ ] `git config --global --unset user.email` and `git config --global --unset user.name`

## After the presentation: handoff (the Pi leaves Michael's hands)
Full guide for the next owner: `docs/HANDOFF.md`.
1. [ ] Open WebUI: delete Michael's admin account or hand it over (do this while it's still reachable)
2. [ ] `passwd`: set `ml` to a handover password (not one Michael uses anywhere else). Give it to the professor
3. [ ] `sudo bash /srv/vortex/vortex/scripts/handoff-cleanup.sh`, type `HANDOFF`.
       Removes leftover logins, SSH keys, shell history, the school/hotspot/home wifi profiles
       and password files, logs out of Tailscale, then powers off. SSH drops partway: expected
4. [ ] Green LED stops → unplug
5. [ ] From the Mac/phone: Tailscale admin console → Machines → vortex-pi → Remove.
       GitHub: revoke GitHub CLI under Authorized OAuth Apps if not done Monday
