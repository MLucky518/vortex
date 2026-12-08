# Vortex one-step commands for the Mac. Zsh.
#
# Install once (after cloning the repo to ~/vortex, or copy this file anywhere):
#   echo 'source ~/vortex/shell/vortex-mac.zsh' >> ~/.zshrc && source ~/.zshrc
#
# VORTEX_HOST: "vortex-pi" works over Tailscale anywhere with internet.
# On the same wifi or phone hotspot without Tailscale, use: export VORTEX_HOST=vortex-pi.local

export VORTEX_HOST="${VORTEX_HOST:-vortex-pi}"

alias vpi='ssh ml@$VORTEX_HOST'                      # log into the Pi

# Open WebUI through an SSH tunnel. Required for the microphone button:
# browsers only allow the mic on https:// or localhost pages.
vtunnel() {
  echo "Tunnel up. Open http://localhost:8080  (Ctrl-c to close)"
  ssh -N -L 8080:localhost:8080 ml@$VORTEX_HOST
}

vweb() { open "http://localhost:8080"; }               # open Dave (run vtunnel first)

vpull() {                                              # copy recorded clips to the Desktop
  mkdir -p ~/Desktop/vortex-media
  scp "ml@$VORTEX_HOST:~/vortex-media/*.{mp4,ts}" ~/Desktop/vortex-media/ 2>/dev/null
}

# Flight recording on the Pi from the Mac (same names work on the Pi itself and in
# Termius on the phone). Recording runs on the Pi, so it continues if the link drops.
_vx_remote() { ssh "ml@$VORTEX_HOST" "source /srv/vortex/vortex/shell/vortex.sh && $*"; }
vrec()  { _vx_remote vrec "${1:-600}"; }               # start: vrec 300 = 5 min cap
vstop() { _vx_remote vstop; }                          # stop early
vstat() { _vx_remote vstat; }                          # recording? how long?
vlast() {                                              # copy only the newest flight video
  mkdir -p ~/Desktop/vortex-media
  local f; f=$(ssh "ml@$VORTEX_HOST" 'ls -t ~/vortex-media/flight-*.mp4 ~/vortex-media/flight-*.ts 2>/dev/null | head -1')
  [[ -n "$f" ]] && scp "ml@$VORTEX_HOST:$f" ~/Desktop/vortex-media/ && open ~/Desktop/vortex-media/"${f:t}"
}

vping() { ping -c 3 "$VORTEX_HOST"; }                  # is the Pi reachable?

vqgc() { open -a QGroundControl; }
