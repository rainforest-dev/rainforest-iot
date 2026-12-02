# Bedroom e-ink dashboard (Boox Note Max)

The Boox Note Max in the bedroom shows the `eink-bedroom` Home Assistant dashboard
(`dashboards/eink-bedroom.json`) full screen in Fully Kiosk Browser.
The dashboard uses only static cards (clock, weather, tiles, to-do), so the e-ink panel redraws
only the parts that change. It is hidden from the sidebar.

## Push the dashboard

The dashboard is a storage-mode dashboard, so the JSON in git is the source and HA's copy is
overwritten on every push. Edits made in the HA UI are lost on the next push: export them first
(dashboard → ⋮ → Edit → Raw configuration editor).

```bash
ssh -f -N -o ExitOnForwardFailure=yes -L 18123:127.0.0.1:8123 rpi5
HA_URL=http://127.0.0.1:18123 \
HA_TOKEN=$(sed -nE 's/^homeassistant_token *= *"(.*)"/\1/p' terraform.tfvars) \
  node tools/ha-dashboard-push.mjs dashboards/eink-bedroom.json
pkill -f 'L 18123:127.0.0.1:8123'
```

The tunnel is there because macOS Local Network privacy blocks `node` from reaching the Pi's
LAN address from an agent session; loopback is never gated. The script creates the dashboard on
the first run (`/eink-bedroom`, hidden from the sidebar) and replaces its config after that.

## Set up the Boox

1. Give the Boox a fixed DHCP lease on the router and turn off the randomized MAC for the home
   Wi-Fi, so HA and the router see one stable device.
2. In HA, create a non-admin user for the tablet, sign in as it once and turn on
   Profile → "Always hide the sidebar". Pick the default light theme.
3. Install Fully Kiosk Browser from Google Play. Start URL:
   `http://<pi>:8123/eink-bedroom/home`. Sign in as the tablet user.
4. Boox app optimisation for Fully Kiosk: refresh mode "Regal" or "Balanced", turn off
   animations, raise the contrast, and turn on "Keep in background" so Android does not kill it.
5. Fully Kiosk: keep the screen on while charging, and a screensaver that turns the screen off
   at night if wanted. Keep it plugged in: the SoC stays awake while the page is up.
6. Optional, with a Fully Kiosk PLUS licence: enable Remote Administration and add the
   `fully_kiosk` integration in HA to switch the screen and reload the page from automations.
