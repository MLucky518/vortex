#!/usr/bin/env bash
# Vortex handoff cleanup: removes Michael's logins and network secrets from the Pi,
# then powers it off. Run once, after presenting, right before the Pi leaves his hands:
#
#   sudo bash /srv/vortex/vortex/scripts/handoff-cleanup.sh
#
# Order matters: everything that doesn't cut the SSH session runs first, in the
# foreground, so you see it. The network deletions (school, hotspot, home wifi,
# Tailscale) run last as a systemd job, so they finish after SSH drops, and the
# job ends with a poweroff. Prints file NAMES only, never their contents.
set -u

# Home wifi: looked up on the Pi at run time so its name is never stored in the repo.
HOME_SSID_PROFILE=$(nmcli -t -f NAME connection show 2>/dev/null | grep -m1 "^netplan-wlan0-" || true)
HOME_SSID="${HOME_SSID_PROFILE#netplan-wlan0-}"
ML_HOME="/home/ml"

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: sudo bash $0"; exit 1
fi

cat <<'EOF'
This removes from the Pi:
  - Claude Code and GitHub logins (if still there), git name/email
  - Michael's SSH authorized_keys
  - wifi profiles: school, hotspot, home (and the home wifi password files)
  - Tailscale login
and then POWERS OFF. Your SSH session will drop partway through.
Not touched: Open WebUI data, the repo, logs, the ml account itself.
EOF
read -rp "Type HANDOFF to continue: " ok
[[ "$ok" == "HANDOFF" ]] || { echo "Cancelled, nothing changed."; exit 1; }

step() { echo "==> $*"; }

# 1. Logins that may still be there (Monday night should have removed them)
step "Removing GitHub CLI and Claude Code logins for ml"
sudo -u ml gh auth logout --hostname github.com 2>/dev/null || true
rm -rf "$ML_HOME/.config/gh" "$ML_HOME/.claude" "$ML_HOME/.claude.json" "$ML_HOME/.local/share/claude"
rm -f "$ML_HOME/.local/bin/claude"
sudo -u ml git config --global --unset user.email 2>/dev/null || true
sudo -u ml git config --global --unset user.name 2>/dev/null || true

# 2. SSH keys
if [[ -f "$ML_HOME/.ssh/authorized_keys" ]]; then
  step "Removing $ML_HOME/.ssh/authorized_keys"
  rm -f "$ML_HOME/.ssh/authorized_keys"
fi

# 3. Shell history can hold commands with secrets in them
step "Clearing ml's shell history"
rm -f "$ML_HOME/.bash_history"

# 4. Network + Tailscale + poweroff, detached so it survives the SSH drop
step "Handing network cleanup to systemd. SSH will drop in a few seconds."
systemd-run --unit=vortex-handoff --description="Vortex handoff network cleanup" \
  /bin/bash -c "
    nmcli connection delete school 2>/dev/null
    nmcli connection delete hotspot 2>/dev/null
    nmcli connection delete '$HOME_SSID_PROFILE' 2>/dev/null
    # netplan / NetworkManager files that still name the home network
    # Skipped if no home profile was found: an empty pattern would match every file.
    if [ -n '$HOME_SSID' ]; then
      for f in \$(grep -rl '$HOME_SSID' /etc/netplan /etc/NetworkManager/system-connections 2>/dev/null); do
        shred -u \"\$f\"
      done
    fi
    # first-boot wifi config written by Raspberry Pi Imager (home wifi password in plain text)
    [ -f /boot/firmware/network-config ] && shred -u /boot/firmware/network-config
    tailscale logout 2>/dev/null
    sync
    systemctl poweroff
  "
echo "Done on this side. When the green LED stops, unplug."
echo "Then, from the Mac/phone:"
echo "  - Tailscale admin console -> Machines -> vortex-pi -> Remove"
echo "  - GitHub: Settings -> Applications -> Authorized OAuth Apps -> revoke GitHub CLI (if not done Monday)"
echo "  - If the ml password is one you use anywhere else, it's now known to whoever gets the Pi: change it before handing over, or re-image the SD card."
