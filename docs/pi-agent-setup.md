# Running Claude Code on vortex-pi

How to get Claude Code onto the Pi and start a work session. You do this part. Claude Code
reads `CLAUDE.md` for everything after.

**Why run it on the Pi and not the Mac:** the agent needs to run Hailo, Docker, camera and
Pixhawk commands directly and edit files in place. From the Mac it would have to push
every command through SSH.

Claude Code runs on the Pi, but the model itself runs in Anthropic's cloud. The Pi needs
internet, and about 4 GB of RAM free for Claude Code on top of the LLM and Open WebUI.

---

## One-time setup (about 15 minutes)

### 1. Connect
Tailscale on, then from the Mac:

```bash
ssh ml@vortex-pi
free -h          # check "total": 8 GB is comfortable, 4 GB is tight with the LLM loaded
```

### 2. tmux, so a dropped connection doesn't kill the session
tmux keeps programs running on the Pi after your SSH connection drops. Over Tailscale and
home wifi, drops happen.

```bash
sudo apt install -y tmux
```

The keys you need (press `Ctrl-b`, let go, then the next key):

| Keys | Does |
|---|---|
| `tmux new -s claude` | Start a session named claude |
| `Ctrl-b` then `%` | Split into two side-by-side panes |
| `Ctrl-b` then arrow key | Move between panes |
| `Ctrl-b` then `d` | Detach: leave it running, close your laptop |
| `tmux attach -t claude` | Come back to it later |

Layout: **left pane = Claude Code**, **right pane = you**, for sudo commands Claude asks
you to run.

### 3. Docker without sudo for `ml` (DONE 2026-11-29)
`ml` is already in `docker`, `video` and `dialout`. Confirm with `groups`. Ty and Shane do
**not** get these.

### 4. Install Claude Code
Check the current command at https://code.claude.com/docs/en/setup before running it. The
documented native installer is:

```bash
curl -fsSL https://claude.ai/install.sh | bash
claude --version
claude doctor    # read-only check of the install
```

You need a paid Claude plan (Pro, Max, Team or Enterprise) or an API key. The free plan
doesn't include Claude Code.

### 5. Put the briefing and scripts in place
From the **Mac**, in the folder where you saved the files (usually `~/Downloads`). Use the
**newest** `CLAUDE.md`:

```bash
scp CLAUDE.md flight_log_filter.py ml@vortex-pi:~/
```

`make_fake_flight.py` is already in your home folder on the Pi. Claude Code commits all
three to the repo in its first tasks.

On the **Pi**:

```bash
mkdir -p ~/work && mv ~/CLAUDE.md ~/work/
```

After task T0 the briefing lives in the repo at `/srv/vortex/vortex/CLAUDE.md`, and you
start Claude there instead.

### 6. Log in
```bash
cd ~/work
claude
```

There's no browser on the Pi, so when it asks you to log in it shows a link. Open that
link on your Mac, approve, and paste back the code if it asks for one.

---

## Every work session

```bash
ssh ml@vortex-pi
tmux attach -t claude || tmux new -s claude
cd ~/work            # or /srv/vortex/vortex after T0
claude
```

**First prompt of the night:**

> Read CLAUDE.md. Run the start-of-session health check and report the results as a
> table. Don't fix anything yet.

Then work through the tasks one at a time:

> Start T1. Stop and report when it's done.

**Hardware to have connected:**

| For | Plug in |
|---|---|
| Everything | Pi on its **wall power supply**. The power bank is for the drone, not the bench |
| T4 (telemetry logger) | Pixhawk to the Pi over USB. Battery not needed; USB powers the Pixhawk |
| T5 to T8 (camera) | Camera ribbon seated at both ends |

**Permission prompts:** leave Claude Code in its normal mode, where it asks before
running commands and editing files. Don't use the skip-permissions flag. With sudo and the
flight controller on this machine, the prompts are your safety net. You can approve a
safe command for the rest of the session when it offers.

**When Claude asks for sudo:** it prints the commands. Copy them into the right pane,
run them, and tell Claude the result.

**Ending a session:**
1. Tell Claude: "Commit what's done and update docs/ai-demos.md."
2. Type `/exit` in Claude Code, or press `Ctrl-c` twice.
3. `Ctrl-b` then `d` to detach, or just close the terminal. tmux keeps running.

---

## Plan for the next few days

| When | Goal |
|---|---|
| Tue 12/1 | Setup above, health check, T0 (repo), commit the finished work, then T9 (tracking) |
| 12/2 to 12/5 | T10 (scene description), T4 (real telemetry), T11 (voice through the Mac mic) |
| By Thu 12/3 | Power bank decided: the department has one, or order the INIU SnapGo |
| Weekend 12/5 to 12/6 | Demo question rehearsal, `docs/ai-demos.md` for Shane's slides, mount Pi and camera |
| Mon 12/7 | Power bank test (detection + Dave chat on the bank), final dry run at home |
| **Tue 12/8** | **Present** (alternate day per the professor) |

Already done on 11/29 and 11/30: hailo-ollama starts at boot, persistent logs, camera
fixed, detection clip, Dave answering from real logs (filter v0.2.0).

## Rules that also apply to you on camera
- Never `cat /boot/firmware/network-config` on screen. It holds the wifi password.
- Crop the QGroundControl map out of screenshots.
- No passwords or tokens visible in anything recorded.
