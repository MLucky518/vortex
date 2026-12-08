# Getting the Pi online at school (phone hotspot plan)

**Goal:** the Pi and the Mac join Michael's phone hotspot automatically, so nothing
depends on the campus wifi. Do the setup at home, the day before.

**Why a hotspot instead of campus wifi:** campus wifi uses per-person logins (WPA2-
Enterprise), may block device-to-device traffic, and putting a personal login on a shared
Pi is a risk. The hotspot is a private network we control. Tailscale still works over it
because the hotspot has internet.

## At home, the day before
**Status: done 2026-12-07.** Hotspot name `ml-hotspot` (Android), profile `hotspot`,
priority 20 over home wifi (0). Verified: `hotspot wlan0` active, pings OK, SSH via Tailscale.

1. **Phone hotspot settings (Android):**
   - Name: `ml-hotspot`. No spaces, apostrophes or emoji (see the trailing-space trap below)
   - Security: WPA2, or WPA2/WPA3 transition. Not WPA3-only
   - Band: 2.4 GHz
   - Turn off "turn off hotspot when no devices connected"
   - After renaming: **Save**, then hotspot off/on (or restart the phone) so it rebroadcasts
2. **Check the name the phone actually broadcasts, byte for byte:**
   ```bash
   nmcli -f SSID-HEX,SSID device wifi list --rescan yes | grep -i ml-hotspot
   ```
   `ml-hotspot` must be exactly `6D6C2D686F7473706F74`. A trailing `20` is a trailing
   space the phone keyboard added: the list *shows* the name but connecting by name fails
   with "No network with SSID ... found". Fix the name on the phone.
3. **Save the profile with the password while still on home wifi** (the password never
   lands in shell history; never on camera, never in the repo):
   ```bash
   read -rsp "Hotspot password: " PSK; echo
   sudo nmcli connection add type wifi ifname wlan0 con-name hotspot ssid "ml-hotspot" \
     wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PSK" \
     connection.autoconnect yes connection.autoconnect-priority 20
   unset PSK
   nmcli -f NAME,AUTOCONNECT,AUTOCONNECT-PRIORITY connection show
   ```
   Don't use `nmcli --ask device wifi connect` over SSH: it drops home wifi *before*
   prompting for the password, the SSH session dies with the prompt, and the switch fails.
4. **Switch:** `sudo nmcli connection up hotspot`. SSH drops; reconnect with
   `ssh ml@vortex-pi` (Tailscale) after ~20 s and check
   `nmcli -f NAME,DEVICE connection show --active` shows `hotspot wlan0`.
   If the hotspot goes away, the Pi falls back to home wifi on its own (autoconnect).

5. **Rehearse:** turn on the hotspot, join it with the Mac, reboot the Pi
   (`sudo reboot`), wait 90 s, then from the Mac:
   ```bash
   export VORTEX_HOST=vortex-pi.local   # same network, no Tailscale needed
   vping && vpi
   ```
   Then `vx-health` should show `network: hotspot`. If `vortex-pi.local` doesn't resolve,
   use `VORTEX_HOST=vortex-pi` (Tailscale) instead.

## At school
1. Phone hotspot on **first**, and confirm it's broadcasting. The Pi only knows the hotspot
   there: if the phone isn't broadcasting when the Pi boots, the Pi retries but has no network.
   Mac joins the hotspot (or any network with internet, since Tailscale works from anywhere).
2. Power the Pi. Wait 90 s.
3. `vpi`, then `vx-health`.
4. `vtunnel` in a second Mac terminal, then open http://localhost:8080 for Dave.

## School wifi on presentation day (Michael's call: use it, delete it after)
Do this **after** you're SSHed in over the hotspot, so there's always a way back.
```bash
sudo nmcli device wifi rescan; sleep 3
nmcli -f SSID,SIGNAL,SECURITY device wifi list
```
If SECURITY says `802.1X` it's WPA2-Enterprise (personal SUNY login):
```bash
read -rp "School username: " U; read -rsp "School password: " P; echo
sudo nmcli connection add type wifi ifname wlan0 con-name school ssid "SCHOOL-SSID" \
  wifi-sec.key-mgmt wpa-eap 802-1x.eap peap 802-1x.phase2-auth mschapv2 \
  802-1x.identity "$U" 802-1x.password "$P" \
  connection.autoconnect no
unset U P
sudo nmcli connection up school
```
- `autoconnect no` is the safety net: if campus wifi blocks Tailscale or device-to-device
  traffic and you lose the Pi, power-cycle it and it boots back onto the hotspot.
- Reconnect with `ssh ml@vortex-pi` after ~20 s. If it works, make school preferred with the
  hotspot as backup:
  `sudo nmcli connection modify school connection.autoconnect yes connection.autoconnect-priority 30`
- Can't reach it within 2 min: power-cycle (`vx-off` if reachable, otherwise pull power) and
  run the demo on the hotspot.
- Guest network with a sign-in web page (captive portal): skip it. A headless Pi can't click
  "I agree".
- **After the presentation: `sudo nmcli connection delete school`.** Michael's personal
  login must not stay on the drone.

## Notes
- Data use is small: SSH and the local web page. The LLM runs on the Pi, not the internet.
- Keep the phone charging: hotspots drain batteries fast.
- If the hotspot fails completely: plug an Ethernet cable from the Mac to the Pi; both
  get link-local addresses and `ssh ml@vortex-pi.local` usually works directly.
