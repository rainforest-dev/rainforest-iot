# Bedroom HomePod: announcements, the bedtime reminder and Bambii's music

The Bedroom HomePod mini (`<HOMEPOD_IP>`) is driven by Music Assistant (MA) on the Pi, and
Home Assistant (HA) talks to it through MA's `media_player.bedroom_2`. `media_player.bedroom`
is the separate `apple_tv` integration entity and is the one Google Home exposes.

```
HA script → music_assistant integration → MA (localhost:8095) → AirPlay 2 → HomePod mini
```

HA's config lives in the `homeassistant_configuration` volume, edited from the HA UI, so it is
not applied by Terraform. The YAML files next to this README are copies of what was added to
`/config/scripts.yaml` and `/config/automations.yaml`; keep them in sync by hand.

## State that is not in any file here

| Where | Setting | Why |
|---|---|---|
| HA `music_assistant` config entry | `url = http://localhost:8095` | It pointed at `https://music-assistant.rainforest.tools`; when the Mac's tunnel went down on 2026-10-17 HA lost MA and every MA player went `unavailable`. HA and MA both use host networking on the Pi, so loopback needs no tunnel. The integration has no reconfigure flow: stop HA, edit `.storage/core.config_entries`, start HA. HA's zeroconf flow rewrites this URL to whatever `base_url` MA advertises every time it rediscovers MA, which is why MA's `base_url` is the LAN address (`main.tf`); with the public hostname there, the URL flipped back to the tunnel at each HA or MA restart. |
| MA image | `2.10.9` (was 2.7.11) | 2.7's librespot cannot fetch Spotify audio since 2026-08-10. Rollback: see "Upgrading or rolling back HA and MA" below on the Pi. |
| MA player `Bedroom` | streaming mode `auto` (AirPlay 2, PTP) | The HomePod mini plays only over AirPlay 2 with PTP; RAOP and `ap2_compat` never connect. PTP needs UDP 319/320 open from the LAN. |
| MA plugin `Spotify Connect` | backend Spotify Soloist, player `Bedroom` | Shows the HomePod as `Bedroom \| Music Assistant` in Spotify apps on the LAN. go-librespot connects but this account gets no audio on it. |
| MA provider `Spotify` | playback backend Spotify Soloist | Needed for `script.bambii_music_on`. librespot fails every track with `error audio key 0 1` on this account. Soloist needs a Premium API key from developer.spotify.com/dashboard/soloist and one pairing from a Spotify app on the LAN. |
| HA image | `2026.10.4` (was 2026.3.3) | Waze needs pywaze ≥ 1.2.4; 2026.3.3 ships 1.1.1, which Waze answers with 403 since 2026-10. |
| HA HomeKit bridge | `input_boolean.bambii_music`, `input_boolean.bedtime_reminder`, `input_boolean.sleep_meditation`, `input_boolean.sleep_meditation_next` and `script.good_morning` in `include_entities` | Apple Home shows each as a switch. Bambii Music turning on runs `script.bambii_music_on`; 睡前提醒 off skips the 22:30 reminder. Changed through the bridge's options flow, which also dropped `switch.dehumidifier_power`: the entity no longer exists. |
| HA Waze Travel Time | `Home → 台北車站`, origin `zone.home`, region `eu` | Placeholder entry; it exists so `waze_travel_time.get_travel_times` is registered. That action takes free-text destinations such as a calendar event's location. |
| HA calendars | Remote Calendar (an iCal URL) | No Google Cloud project needed. Use the calendar's *secret* iCal address; the public one answers 404 unless the calendar is public. The URL is a read credential, so it lives only in the integration, never in git. |
| HA `http` | trusted proxies the LAN `/24` in Settings → System → Network | Imported from YAML by 2026.8+, then narrowed from the RFC1918 ranges. Requests reach HA from the Mac (cloudflared) and directly from k3s pods, which send no forwarded headers. The setting lives only in `.storage/http`: after restoring the volume from an older backup, re-enter it there or the tunnel answers 400. |
| avahi on the Pi | `allow-interfaces=eth0,wlan0`, `use-ipv6=no`, `publish-aaaa-on-ipv4=no` | Applied by hand on 2026-10-25 and matching `ansible/templates/avahi-daemon.conf.j2`, which only `tailscale-remove.yml` renders. A rebuilt Pi needs it applied again, or iPhones resolve `raspberrypi-5.local` to an IPv6 address UFW does not allow. |
| Container hostnames | `music-assistant`, `homebridge` | Both run with host networking; with the Pi's hostname they publish `raspberrypi-5.local` (MA's AirPlay DACP record, Homebridge's own avahi) and the Pi's avahi renames itself `raspberrypi-6.local`. |
| UFW on the Pi | LAN → tcp `32768:60999`, udp `319:320` | Spotify Connect and Soloist pairing bind their getInfo endpoint to a random ephemeral port; with it blocked, Spotify apps see the mDNS record and hide the device. The range also exposes any other host-network process that binds an ephemeral port, to the LAN only. In `ansible/playbooks/system-hardening.yml`. |

## Entities

- `script.homepod_announce(message, volume=40)`: Google Translate TTS in `zh-TW`, played with
  MA's announce. MA sets the volume for the announcement, then restores the volume and whatever
  was playing. The script reads the volume first and sets it back 3 s after the announce
  returns if MA left it elsewhere. MA 2.7.11, the rollback image, did not restore it; 2.10.8 does,
  so normally the check finds nothing to fix.
- `script.bambii_music_on(playlist, volume=0.25)` / `script.bambii_music_off`: play or stop a
  Spotify playlist through MA. `input_boolean.bambii_music` (exposed to Google Home as
  "Bambii Music") calls them. Its triggers need `from:` so restoring the switch after an HA
  restart does not start music.
  The switch follows the HomePod: `bambii_music_switch_sync_off` turns it off after 20 s without
  Spotify started by HA (counted once the start script has finished), so one press starts the music again after someone stops it by hand, and
  `bambii_music_switch_sync_on` turns it on when a dashboard runs the script directly. It stays an
  `input_boolean` with sync automations, not a template switch, because the player state does not
  say which playlist is playing: an announcement also reads as `playing` (with the last track's
  id), and the wake alarm is Spotify too. `media_content_id` starts with `spotify--` for Spotify that HA
  started, `spotify_connect://` for a phone and `builtin://` for the meditation podcast. Turning the
  switch off stops the HomePod only when it is not playing one of the other two. Resuming by hand after
  the switch has gone off does not turn it back on. While the player is `unavailable`
  the switch keeps its state.
- `automation.homepod_ti_xing_fan_ben`: disabled reminder template.
- `script.leave_reminder_check(dry_run, buffer_minutes=10)`: reads every `calendar.*` entity for
  the next 4 hours, asks `waze_travel_time.get_travel_times` for the drive from `zone.home` to
  each event's location, and announces 「「<event>」<HH:MM>開始，開車約 N 分鐘，該準備出門了」 once
  start − drive − buffer has passed. Announced events are remembered in
  `input_text.leave_reminder_announced` (last 6, key `<start epoch>-<first 12 chars of the title>`).
  When Waze finds no route to the location it assumes 30 minutes and leaves the drive time out of
  the message. All-day events and events without a location are skipped. `dry_run: true` writes the message to the HA
  log as `DRY RUN:` and records nothing.
- `automation.gai_chu_men_ti_xing`: runs the check every 5 minutes, 07:00–23:00 only.
- `automation.gai_chu_men_ti_xing_geng_xin_xing_shi_li`: Remote Calendar refetches only once a
  day, so this updates every calendar entity every 15 minutes.
- `automation.ban_ban_yin_le_mei_ri_pai_cheng`: disabled daily schedule for Bambii's music.
- `script.bedtime_reminder(dry_run, volume=30)`: announces 「十點半了，進入無藍光時間。放下手機，一起念小說吧，十一點睡覺。」
  through `script.homepod_announce`. `dry_run: true` writes it to the HA log as `DRY RUN:`.
- `automation.shui_qian_ti_xing_22_30`: runs it at `input_datetime.bedtime_reminder_time` (22:30)
  while `input_boolean.bedtime_reminder` (睡前提醒) is on. The spoken text is
  `input_text.bedtime_reminder_message`; the script falls back to the old fixed text when the
  helper is empty. Both helpers (and the wake alarm time and switches) are in Bambii's allowlist,
  and its `home-routines` skill lets either of them change them from Discord. Google Home (`google_assistant.yaml`) and Apple Home (the HomeKit
  bridge) both show the switch, so either can pause it. A newly created helper starts off, so
  turn it on once after rebuilding from these files. It has no `initial:` on purpose, because that would undo a pause at every HA
  restart.

- `script.sleep_podcast(volume, max_minutes=30, pick_url, pick_title, dry_run)` (Sleep Meditation;
  `volume` defaults to `input_number.sleep_podcast_volume`): has MA play one free episode of the
  sleep series 【Vitamind 一起愛睏】, stops after `max_minutes` if it is still playing, then restores
  the volume it found. It takes the first of these that exists:
  1. `pick_url`, passed by Bambii when asked in Discord (only `https://m.cdn.firstory.me/` URLs);
  2. the episode chosen in `input_select.sleep_meditation_choice`;
  3. Bambii's nightly pick in `input_text.sleep_podcast_pick` / `_pick_title`, if it is less than
     24 hours old (`input_datetime.sleep_podcast_pick_at`, stamped by an automation);
  4. a random episode from the whole podcast (about 150 of 361 qualify). It is stored as the pick,
     so a second press the same night replays it;
  5. the old pick, when the episode list is empty.

  Changing the menu while an episode plays switches the episode; the night light and the
  `max_minutes` limit keep their original schedule. `dry_run: true` only logs the choice.
- `shell_command.sleep_meditation_episodes` runs `/config/sleep_meditation_episodes.py`, which reads
  the podcast feed and prints a short JSON list of bedtime-suitable episodes, or the last good list when the feed is down. The
  2 MB feed is parsed there because handling it in templates held about 115 MB of HA's 1 GiB per run.
  Word lists in the script leave out talk, promotion, Cantonese versions and daytime episodes
  (morning, commute, exams). The random choice also skips other seasons, episodes for one situation
  (illness, heartbreak, pregnancy) and anything under 5 or over 35 minutes. The menu shows only the
  sleep series.
- `script.sleep_meditation_next` moves to the next of tonight's three episodes, or to a random one
  when there is no list from today or yesterday, and switches at once if one is playing. Apple Home
  and Google Home get it as `input_boolean.sleep_meditation_next` (Next Meditation, 換冥想), which
  turns itself off. Bambii writes the three titles joined with `|` to
  `input_text.sleep_podcast_pick_title`; an automation moves the list to
  `input_text.sleep_meditation_options`.
- `sleep-meditation-dashboard.yaml` is the 睡前冥想 page in the HA sidebar. Automations refill the
  menu at start, 04:00 and 18:00, and set it back to 自動 at noon.
- Bambii's `sleep-meditation` skill picks at 21:30, weighing the calendar, sleep log, weather, season and
  shared notes, and a script posts the pick and two alternatives to Discord at 21:40; answering 「冥想 2」 replaces the pick.
- `light_minutes` (default 15, 0 = no light) on `script.sleep_podcast` starts `script.sleep_nightlight` alongside, without
  waiting for it.
- `script.sleep_nightlight(light_minutes=15)` (Sleep Night Light): turns the Bedroom Hue group
  (`light.bedroom_bedroom`) on at 2200 K and 25%, then once a minute fades it toward deep amber
  (xy 0.596, 0.365, about rgb 255,80,0) and 2%, and finally switches it off over 60 s. Before each
  step it checks the light. Off: it stops. Turned up to 50% or more: it stops and leaves the light
  on, assuming someone wants it. Any other change (more than about 10% from what it set): it
  skips the fade steps but still switches the light off at the end; each skip and stop is written
  to the logbook with the brightness it saw. On 2026-12-08 the first check misread the brightness
  right after turn-on, the old version stopped, and the lights stayed on all night. The Hue bridge reports
  near-white xy back as `color_temp`, so colour changes alone are not detected.
- Sleep log: starting `script.sleep_podcast` stores the time in `input_datetime.sleep_log_bedtime`;
  `script.good_morning` (Good Morning, Apple Home / Siri) stores `input_datetime.sleep_log_waketime`.
  Bambii's nightly `sleep-meditation` cron copies the last pair into
  `~/.hermes/state/sleep-log.csv` on the Mac, since HA's recorder keeps only about 10 days.
- `automation.sleep_podcast`: runs it at `input_datetime.sleep_podcast_time` (22:45) while
  `input_boolean.sleep_podcast_enabled` (Sleep Meditation Schedule) is on. Since 2026-12-04 the
  schedule is off: they press Sleep Meditation in Apple Home (or ask Siri「睡前冥想」) once
  they are in bed, because a fixed time often found them not in bed yet.
- `script.wake_alarm(playlist, start_volume=0.05, step=0.015, max_volume=0.35, interval_seconds=30)`
  (Wake Alarm): plays Spotify "Easy Morning" (`spotify:playlist:3MpMZTJI3cgqU50A9kNPv7`) shuffled
  and raises the volume one step every 30 s, reaching 0.35 after 10 minutes. Before each step it
  checks that the HomePod is still playing and the volume is still where the script left it
  (±0.02, since MA reports whole percent); otherwise it stops ramping and leaves the music alone.
- `automation.wake_alarm`: runs it at `input_datetime.wake_alarm_time` (07:30) while
  `input_boolean.wake_alarm_enabled` (Wake Alarm Schedule) is on, Monday to Friday only while
  `input_boolean.wake_alarm_weekdays_only` is on.
- `fan.homepod_volume` (HomePod Volume, 臥室音量): a template fan made in the UI (Settings →
  Helpers → Template → Fan), so it is not in these files. Speed (0-100 %) is
  `media_player.bedroom_2`'s volume both ways; off sets the volume to 0 and on with no speed sets
  0.3 when it was below 0.05. It exists because playback that HA pushes over AirPlay never shows in
  the iPhone or Watch Now Playing, so Apple Home, Google Home and Siri ("set HomePod Volume to
  30%") get a slider instead. It is a fan, not a light, because as a light it joined Google's
  Bedroom Lights group and "turn on the bedroom lights" raised the volume (it was
  `light.bedroom_volume` until 2026-12-07). It is in the HomeKit bridge and in
  `google_assistant.yaml`.
- Names are English because Siri listens in one language and the iPhones use English. Apple Home
  gets switches through the HomeKit bridge's `include_entities` (options flow, UI only, or
  `/api/config/config_entries/options/flow`): Sleep Meditation and Good Morning were added on
  2026-12-04; since 2026-12-22 Sleep Meditation is `input_boolean.sleep_meditation`, which can be
  turned off, and Next Meditation is there too; Wake Alarm and the two Schedule booleans are not in the bridge yet. Google Home
  reads `google_assistant.yaml` on the Pi; `google-assistant-snippet.yaml` is a copy of it
  without the `service_account` include. Since 2026-12-04 it uses `expose_by_default: false` and
  lists every exposed entity with a room, because exposing whole domains put a dozen offline
  media players (old Macs, TVs, AirPlay duplicates) into Google Home. Google Home turns scripts
  into scenes, which get no tile in the app, so Sleep Meditation and Good Morning reach Google as
  the switches `input_boolean.sleep_meditation` and `input_boolean.good_morning`. Automations in
  `automations.yaml` tie them to the scripts: Sleep Meditation on starts `script.sleep_podcast`,
  off stops the HomePod (the script then restores the volume), and the switch mirrors the script
  so it also shows on when started from Apple Home; Good Morning runs `script.good_morning` and
  turns itself off. Run `google_assistant.reload` and `google_assistant.request_sync` after
  editing it.
- Curtains are not in HA: the two SwitchBot Curtain 3 reach Google Home through SwitchBot, and their
  schedules are Google Home household routines. The bedroom Hue spots and the kitchen SwitchBot Bot
  ("Light Switch") also reach Google through their own integrations, so they are not in this file.
- New helpers start off and the times start at 00:00, because none of them has `initial:`. After
  adding them, turn the three switches on and set 22:45 and 07:30 once. Also set
  `input_datetime.bedtime_reminder_time` to 22:30 and `input_number.sleep_podcast_volume` to 0.3. All of it loads with a
  reload of input booleans, input datetimes, REST commands, scripts and automations, plus a
  YAML reload for Google Assistant; no restart is needed.

## Test

```bash
curl -X POST -H "Authorization: Bearer $HA_TOKEN" -H 'Content-Type: application/json' \
  -d '{"message":"測試","volume":25}' http://<PI_IP>:8123/api/services/script/homepod_announce
docker exec music-assistant grep -E 'Announcement to player Bedroom' /data/musicassistant.log | tail -3
```

A working run logs `playing the announcement` and then `restore previous state`.

## Upgrading or rolling back HA and MA

Both run the `stable` tag through Terraform (`modules/homeassistant`, `modules/music-assistant`),
so an upgrade is: `docker pull` the version tag on the Pi (30+ minutes on the SD card), tag the
running image as `<version>-rollback`, back up the volume, retag `stable`, then
`terraform apply -target=module.<name>`. The `null_resource` provisioners re-run against the new
container and are idempotent.

Backups in `~/backups/` on the Pi:

| Service | Image tag to roll back to | Volume backup |
|---|---|---|
| Music Assistant | `ghcr.io/music-assistant/server:2.10.8-rollback` | `music_assistant_data-20261103-2.10.8.tgz` |
| Music Assistant | `ghcr.io/music-assistant/server:2.7.11-rollback` | `music_assistant_data-20261025-2.7.11.tgz` |
| Home Assistant | `ghcr.io/home-assistant/home-assistant:2026.3.3-rollback` | `homeassistant_configuration-20261025-2026.3.3.tgz` |

Roll back: stop the container, restore the volume
(`docker run --rm -v <volume>:/c -v ~/backups:/b alpine sh -c 'rm -rf /c/* /c/.[!.]* && tar xzf /b/<file> -C /c'`),
`docker tag <rollback tag> <image>:stable`, then `terraform apply -target=module.<name>`.
