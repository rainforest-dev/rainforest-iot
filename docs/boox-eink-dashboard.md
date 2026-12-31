# Bedroom e-ink dashboard (Boox Note Max)

The Boox Note Max in the bedroom shows the `eink-bedroom` Home Assistant dashboard
(`dashboards/eink-bedroom.json`) full screen in the Home Assistant Companion app.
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
the first run (`/eink-bedroom`, hidden from the sidebar) and replaces its config ## Set up the Boox

1. Give the Boox a fixed DHCP lease on the router and turn off the randomized MAC for the home
   Wi-Fi, so HA and the router see one stable device.
2. In HA, create a non-admin user for the tablet.
3. Install the Home Assistant Companion app from Google Play and sign in as that user. In the
   app's profile: default dashboard `eink-bedroom`, "Always hide the sidebar" on. In
   Settings → Companion app: keep the screen on and use full screen.
4. Boox app optimisation for the Companion app: refresh mode "Regal" or "Balanced", animations
   off, contrast up, "Keep in background" on so Android does not kill it.
5. Runs on battery: "Keep screen on" is off, so Android sleeps between refreshes and the panel
   keeps the last frame. Keeping the screen on instead holds the SoC and Wi-Fi awake and needs
   the charger.
6. Remote control comes with the app: notifications to `notify.mobile_app_<boox>` with
   `command_screen_on`, `command_webview` (path `/eink-bedroom/home`) or
   `command_screen_brightness_level` wake it, reopen the dashboard or dim it from automations.

Fully Kiosk Browser does the same with motion wake and scheduled screen off, but it is closed
source and its remote control needs a paid licence; reach for it only if the app falls short.

## Hourly refresh

`dashboards/eink-bedroom-automations.yaml` wakes the tablet on the hour with
`command_screen_on`, then reopens the dashboard with `command_webview`; Android sleeps again after
its screen timeout. HA's automations live in `/config/automations.yaml` on the Pi, so append the
entry there and reload automations (Developer tools → YAML → Automations).
