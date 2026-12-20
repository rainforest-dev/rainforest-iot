# Tainan bedroom: humidity, closet mould and the AC

The bedroom closet at the Tainan house has mould. There is no dehumidifier
in that room, so the Panasonic AC (`climate.leng_qi_ji`, CS-QX50FA2, `panasonic_smart_app`)
does the drying, driven by the Dyson HP09's humidity sensor.

```
humidity > 70% for 1 h → AC dry mode 2 °C under the room (min 18 °C, re-set every 10 min)
→ < 55% (after 20 min), room < 19 °C, or 1 h → AC off → 乾燥防霉 dries the coil
at most 2 runs a day, 6 h apart
```

HA's config lives in the `homeassistant_configuration` volume on the Pi 4, edited by hand, so
Terraform does not apply the YAML here. Keep these copies in sync with `/config` by hand.

## What the room has

| Entity | Notes |
|---|---|
| `sensor.dyson_hp09_humidity`, `_temperature` | Room humidity and temperature. `state_class: measurement`, so HA keeps hourly long-term statistics indefinitely. |
| `sensor.bedroom_indoor_outdoor_thermo_hygrometer_3281_humidity`, `_temperature`, `_battery` | SwitchBot Indoor/Outdoor Thermo-Hygrometer inside the closet (BLE, `switchbot` integration, no hub), added 2026-12-02. Received by the Pi 4's own Bluetooth at about -51 dBm. |
| `climate.leng_qi_ji` | Modes `cool, dry, fan_only, auto, heat, off`. Reports indoor temperature, no humidity, no target humidity: dry mode only takes a temperature. |
| `number.leng_qi_ji_ding_shi_guan_ji` (定時關機) | The AC's own off-timer, minutes 0-1440 (read `0x0C`, set `0x8C`). Unavailable while the AC is off. Each run sets 90, so the AC stops even if HA goes down mid-run; handover sets it back to 0. |
| `switch.leng_qi_ji_gan_zao_fang_mei` (乾燥防霉) | Command `0x17`, a flag stored in the AC: once on, every power-off runs the fan to dry the coil. The integration marks it `unavailable` whenever the AC is off, which is normal. |
| `sensor.dehumidifier_humidity`, `humidifier.bedroom_dehumidifier` | The LG dehumidifier on the ThinQ account. It is at another house, not here; left out of the automations and of Prometheus. |

The Tainan HomePod minis (`Study`, `Study (2)`) are in the study, and HA cannot read their
temperature or humidity sensors anyway.

## Automations (`automations.yaml`)

They read `sensor.bedroom_humidity`, the highest humidity among the room's sensors that are
online (the Dyson and the closet SwitchBot, so the closet drives runs whenever it is damper
than the room, and the Dyson being unplugged no longer stops them), and
`sensor.bedroom_temperature` (Dyson, else the AC's indoor reading). Alerts go to
`notify.mobile_app_YOUR_PHONE`.

- `closet_dehumidify_start`: humidity above 70% for the whole last hour
  (`sensor.bedroom_humid_last_hour`, a history_stats ratio of `binary_sensor.bedroom_humid`,
  re-checked every 30 minutes), room above 20 °C, AC off, no
  fault, fewer than 2 runs today (`sensor.closet_dehumidify_runs_today`), and at least 6 hours
  since the last run ended (`input_datetime.closet_dehumidify_last_end`; run length and the
  rest are timed from these input_datetimes, not from the marker, because a restart resets
  `last_changed`). Records the
  starting humidity, sets dry mode 2 °C under the room temperature (at least 22 °C; at the room's own temperature the
  compressor idles and humidity climbs back), and turns 乾燥防霉 on while the AC is on.
- `closet_dehumidify_fallback`: no room humidity for 2 h (Dyson unplugged) and outdoor humidity
  above 80% (`weather.forecast_home`): one dry run at 14:00, recorded with start humidity 0.
- `closet_dehumidify_setpoint`: every 10 minutes during a run, resets the dry setpoint to 2 °C
  under the room (at least 18 °C). On 2026-12-19 a run set 23 °C with the room at 25 °C; 15
  minutes later the room was 22 °C, under the setpoint, the compressor stopped, and humidity went
  from 51% back to 71%.
- `closet_dehumidify_track_min`: keeps the judge sensor's lowest reading of the run
  (`input_number.closet_dehumidify_min_humidity`).
- `closet_dehumidify_stop`: ends a run once the judge sensor is under 55% (after at least 20
  minutes), when the room is under 19 °C, or at 1 hour; re-checked every 10 minutes so a restart
  mid-run cannot leave the AC on. Turns the AC off only if it is still in dry mode. A normal run
  that hits the hour without its lowest reading ever getting under 55% sets
  `input_boolean.closet_dehumidify_fault` (衣櫥除濕故障) and alerts; one that got there and
  rebounded only gets a notice. No run starts while the fault is on; turn it off in HA after
  checking the room. Fallback runs end at the hour and are never judged.
- `closet_dehumidify_fault_reset`: clears a fault left on for 24 h.
- `closet_dehumidify_sensor_offline`: alerts when the Dyson, the closet sensor, or both have
  sent nothing for 2 h.

The max (room or closet) decides when a run starts. Progress, the 55% stop and the fault
are judged on one sensor fixed at the start (`input_text.closet_dehumidify_judge`): the Dyson
when it is online, else the closet. The closet lags the room air, and the max can switch source
mid-run, so judging on it would flag working runs as faults. If the judge sensor drops out
mid-run, the run is not judged dry and ends at the cap. The fault only applies
when the judge itself started at 65% or more: a closet-driven run in a dry room has little
room left to fall and is not a failure.
- `closet_dehumidify_handover`: if anyone switches the AC out of dry mode, the automation lets
  go and will not turn it off later.

`input_boolean.closet_dehumidify` (衣櫥除濕中) marks a run the automation started, so it never
switches off an AC someone turned on themselves.

On 2026-11-28 a 65% start with a 1 h rest gave a 10-minute run every hour or two: dry mode
took the room from 72% to 52% in 10 minutes and it was back at 65% within 2 hours, because the
walls and clothes give the water back. Fewer, longer runs dry those too and avoid paying for
compressor start-up each time. Mould depends on how long surfaces stay damp (rarely a problem
below about 80% at the surface), not on a brief peak.

Dry mode works less well in winter, when the room is cool. If a closet sensor shows the inside
staying above 70% after the room is down to 55%, the closet needs airflow (door ajar, back panel
off the wall, desiccant) before a dehumidifier is worth buying.

## Alerts that do not depend on the Tainan HA

The Pi 5 Prometheus in Taipei (`modules/prometheus-stack`, group `remote-sites`) watches the
exported series and pages through the Taipei HA, so these still reach the phone when the Tainan
Pi 4, its HA or the automations are down:

- `TainanACDryTooLong`: `climate.leng_qi_ji` in dry mode for 90 minutes. The automation ends
  every run within an hour, so this means it is not running, or someone left dry mode on.
- `TainanHAMetricsMissing`: the NAS cannot scrape the Tainan HA, or the AC series is gone, for
  15 minutes. Nothing is watching an AC the automation started.

They cannot turn the AC off. If the Tainan HA is down, use the Panasonic app.

## History in Grafana

HA's `prometheus` integration exports only the entities listed by name in `configuration-snippet.yaml`, the closet SwitchBot included. The
NAS Alloy scrapes `/api/prometheus` as `job="homeassistant"` and remote-writes it to the Pi 5
with `site="tainan"`. Metric names start with `hass_`, for example:

```promql
hass_sensor_humidity_percent{site="tainan", entity="sensor.dyson_hp09_humidity"}
hass_sensor_temperature_celsius{site="tainan"}
hass_climate_action{site="tainan"}
hass_input_boolean_state{site="tainan", entity="input_boolean.closet_dehumidify"}
```

The Pi 5 Prometheus keeps 7 days. For anything longer use HA's own long-term statistics
(History, or a Statistics graph card), which go back to 2025-01 for the Dyson.

## Setup

1. In HA, Settings → People → add a user `prometheus`, not an administrator, local access only.
   Log in as it once, Profile → Security → create a long-lived access token. Log in as yourself
   again.
2. Add `configuration-snippet.yaml` to `/config/configuration.yaml` and the three automations to
   `/config/automations.yaml`, then restart HA.
3. Put `homeassistant_target` and `homeassistant_token` in `sites/tainan/terraform.tfvars`
   (see the example) and apply `sites/tainan`. The token stays in tfvars, never in git.
4. Check: `up{job="homeassistant", site="tainan"}` is 1, and the `hass_` series above exist.

The token is not limited to `/api/prometheus`: as a normal HA user it can read every entity and
call services such as `climate` and `switch`. It travels over plain HTTP on the IoT VLAN and sits
in the Alloy container's env on the NAS (`docker inspect`). Keep the user non-admin, and revoke
the token in HA (Profile → Security) if the NAS or the VLAN is ever suspect.
