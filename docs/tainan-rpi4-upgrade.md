# Tainan Raspberry Pi 4: adoption and upgrade plan

The Pi 4 at the Tainan site is managed by hand. `sites/tainan-rpi4` brings its running containers into
Terraform without changing them, and the upgrades follow as separate commits. Access and routing are in
`docs/tainan-site-setup.md`, section 8.

## Status

Done on 2026-11-26 and 2026-11-27: the Pi rebooted cleanly with the table 107 routing intact, the OS has
no pending upgrades, and `sites/tainan-rpi4` runs Home Assistant 2026.11.3, shairport-sync 5.6.3 and
OpenSpeedTest v2.0.9. The custom integrations are updated from Home Assistant (HACS is the built-in
Marketplace since 2026.11). The sections below are the plan as written.

## Current state

Inventory taken on 2026-11-01, read-only.

| Item | State |
|---|---|
| Hardware | Raspberry Pi 4 Model B, 8 GB, 59 GB SD card (63% used) |
| OS | Debian 12, kernel 6.6.62, 476 days of uptime, 420 apt upgrades pending |
| Docker | 27.5.1, Compose 2.32.4 |
| `homeassistant` | Container install, 2025.1.4, host network, privileged, volume `homeassistant_configuration` |
| `acton-3` | shairport-sync AirPlay receiver for the Acton III speaker on the headphone jack, image from January 2025 |
| `openspeedtest` | Ports 3000 and 3001, image from January 2024 |
| Stopped | `homepage`, `helper`, `add-configuration` and two devcontainers, not adopted |

Home Assistant has 459 MB of config, a 14 MB recorder database, 15 devices and 75 entities.
`automations.yaml` and `scripts.yaml` are empty, and `configuration.yaml` has 11 lines. Its custom
integrations are HACS 2.0.4, `dyson_local` 1.4.2 and `panasonic_smart_app` 2.8.4. The log has about
10,000 recorder task errors; read those before the upgrade, because a damaged database changes the plan.

CPU was idle when sampled: load 0.18, each container under 2%. Fleet showed 38% earlier, which this sample
does not explain.

## Adoption

The containers and volumes were imported on 2026-11-02 and the plan was empty afterwards. State is local and
gitignored, at `sites/tainan-rpi4/terraform.tfstate` in the main checkout, so run this root with that state.

## Backup

The steps below do not stop any service. Copying a live SQLite file can give a corrupt copy, so take the
recorder database with SQLite's backup API and leave the live files out of the archive.

```bash
ssh rpi4-tainan "docker exec homeassistant python3 -c \"import sqlite3; s=sqlite3.connect('/config/home-assistant_v2.db'); d=sqlite3.connect('/tmp/recorder-backup.db'); s.backup(d); d.close()\""
ssh rpi4-tainan "docker exec homeassistant cat /tmp/recorder-backup.db | gzip" \
  | ssh <nas>.<teleport-proxy> "umask 077 && cat > <nas-backup-dir>/recorder-$(date +%Y%m%d).db.gz"
ssh rpi4-tainan "docker exec homeassistant rm /tmp/recorder-backup.db"

for v in homeassistant_configuration shairport_sync_configuration; do
  ssh rpi4-tainan "sudo tar czf - --exclude='home-assistant_v2.db*' -C /var/lib/docker/volumes/$v/_data ." \
    | ssh <nas>.<teleport-proxy> "umask 077 && cat > <nas-backup-dir>/$v-$(date +%Y%m%d).tar.gz"
done
```

The archive holds `secrets.yaml` and tokens under `.storage`, so it is written readable by the owner only.
Check it with `tar tzf` on the NAS.

### Nightly backup to the NAS

The NAS pulls a Home Assistant backup from the Pi 4 every night and keeps the newest 7, next to
the manual copies above. The NAS starts the transfer over the LAN, so it does not depend on a
Teleport certificate, which expires after 12 hours.

On the NAS, a dedicated key for this job only:

```bash
ssh-keygen -t ed25519 -N "" -C nas-ha-backup-rpi4 -f ~/.ssh/ha_backup_rpi4
chmod 600 ~/.ssh/ha_backup_rpi4
```

On the Pi 4, `/usr/local/bin/ha-backup-stream` (root-owned, 0755) writes the archive to stdout. The
recorder database is copied with SQLite's backup API, never as the live file:

```sh
#!/bin/sh
set -eu
docker exec homeassistant python3 -c "import sqlite3; s=sqlite3.connect('/config/home-assistant_v2.db'); d=sqlite3.connect('/tmp/recorder-backup.db'); s.backup(d); d.close()"
docker exec homeassistant sh -c 'cd / && tar czf - --exclude="config/home-assistant_v2.db*" --exclude=config/backups --exclude=config/tts config tmp/recorder-backup.db; rc=$?; rm -f /tmp/recorder-backup.db; exit $rc'
```

The key goes in `~/.ssh/authorized_keys` of the Pi's login user, pinned to that command and to the
NAS address, so it can do nothing but produce a backup:

```
from="<nas-lan-ip>",command="/usr/local/bin/ha-backup-stream",restrict ssh-ed25519 AAAA… nas-ha-backup-rpi4
```

On the NAS, `~/bin/ha-backup-pull-rpi4.sh` (mode 0700):

```bash
#!/bin/bash
set -euo pipefail
PI=<pi-user>@<rpi4-iot-ip>
KEY="$HOME/.ssh/ha_backup_rpi4"
DIR=<nas-backup-dir>
KEEP=7

cd "$DIR"
f="ha-$(date +%Y%m%d-%H%M).tar.gz"
ssh -i "$KEY" -o BatchMode=yes -o ConnectTimeout=20 -T "$PI" > "$f.part"
gzip -t "$f.part"
list=$(tar tzf "$f.part")
grep -qx 'config/configuration.yaml' <<< "$list"
grep -qx 'tmp/recorder-backup.db' <<< "$list"
mv "$f.part" "$f"
ls -1t ha-*.tar.gz | tail -n +$((KEEP + 1)) | xargs -r rm -f
echo "$(date '+%F %T') ok $f $(stat -c %s "$f") bytes" >> ha-backup.log

mkdir -p .metrics
cat > .metrics/ha_backup_rpi4.prom.tmp <<EOF
# HELP backup_last_success_timestamp_seconds Unix time of the last good backup.
# TYPE backup_last_success_timestamp_seconds gauge
backup_last_success_timestamp_seconds{backup="ha-rpi4"} $(date +%s)
# HELP backup_last_size_bytes Size of the last good backup.
# TYPE backup_last_size_bytes gauge
backup_last_size_bytes{backup="ha-rpi4"} $(stat -c %s "$f")
EOF
mv .metrics/ha_backup_rpi4.prom.tmp .metrics/ha_backup_rpi4.prom
```

Schedule it in DSM: Control Panel → Task Scheduler → Create → Scheduled Task → User-defined script,
user = the backup dir's owner, daily at 04:00, command `bash ~/bin/ha-backup-pull-rpi4.sh`. Turn on
"send run details by email" only when the script exits abnormally, so a failed night is reported.
`ha-backup.log` in the backup dir has one line per good run.

A good run also writes `.metrics/ha_backup_rpi4.prom`. Set `textfile_dir` in
`sites/tainan/terraform.tfvars` to that directory and apply `sites/tainan`: the site Alloy reads it
with the textfile collector (`job="site-textfile"`) and remote-writes it to the Pi 5 Prometheus. The
`SiteBackupStale` alert (main root, group `remote-sites`) fires when
`backup_last_success_timestamp_seconds` is more than 26 h old and goes to the phone through the
`ha-push` route. `SiteBackupMissing` fires when the metric has not arrived at all for 26 h (a pull
that never succeeded, a deleted `.prom` file, or Alloy unable to read `textfile_dir`). Together
they catch a failed pull, a stopped DSM task and a broken key alike, without any
check from the Mac that would need a Teleport login.

The archive holds `secrets.yaml` and tokens under `.storage`. Leave the backup dir's ACL as it is
(owner only); don't chmod it. Only `ha-*.tar.gz` files are rotated, so the dated manual copies stay.

To restore: stop the container, unpack `config/` over the `homeassistant_configuration` volume,
put `tmp/recorder-backup.db` back as `home-assistant_v2.db`, start the container.

## Upgrade order

| Step | Change | Downtime | Rollback |
|---|---|---|---|
| 1 | Back up to the NAS | None | None needed |
| 2 | Import into Terraform | None | Delete the state |
| 3 | Reboot on the current OS | 2 to 3 minutes | Someone on site |
| 4 | `apt full-upgrade`, reboot | About 5 minutes | Someone on site; no package rollback |
| 5 | Home Assistant 2026.10.4, pinned tag | About 5 minutes | Old image and the backup |
| 6 | HACS and the two custom integrations | One HA restart | Restore `custom_components` |
| 7 | shairport-sync and OpenSpeedTest, pinned | Under a minute each | Old image ID |
| 8 | Remove stopped containers and unused images | None | Pull again |

Total downtime is about 15 minutes, spread across steps. Do steps 3 and 4 when someone can reach the Pi
that day. Pull new images before stopping a container: a 2 GB pull over Wi-Fi takes a while and should
not count as downtime.

## Risks

The reboot is the largest one. The routing has never been through a boot, and the rule that keeps the Pi
reachable is in NetworkManager plus `/etc/sysctl.d`. If it fails, the Pi can still answer on the IoT subnet
but the relay through the NAS cannot reach it, and the only fix is someone on site. Step 3 runs ahead of
the package upgrade so that a failure has one possible cause. Eth0 comes back on boot unless its
autoconnect is off.

`apt full-upgrade` covers 420 packages, including the kernel, systemd, NetworkManager, OpenSSH and Docker.
The Docker upgrade restarts all three containers. Stay on Debian 12: moving to Debian 13 is a separate
decision.

Home Assistant jumps 21 monthly releases. It can go straight to the target because there is no YAML
config to migrate. The release notes from 2025.2 to 2026.10 have these changes that apply here:

- 2025.5: HomeKit child accessories take their names from Home Assistant.
- 2025.8: Apple TV reports `off` where it reported `standby`.
- 2026.3: images use `zstd`, which needs Docker 23 or later. The Pi has 27.5.1.
- 2026.6: Bluetooth scanning defaults to Auto.

The template and script changes in those notes do not apply, because this install has no templates or
scripts in YAML. UI-created helpers were not checked.

The recorder schema migration is one way, so rollback means the old image plus the restored database. The
14 MB database should migrate quickly.

Of the custom integrations, `panasonic_smart_app` released v2.14.0 in July 2026 and is active. `dyson_local`
last released v1.5.7 in July 2025 and last changed in August 2025, so nothing shows it works on
2026.10. If it fails, the Dyson devices drop out until it is replaced; the rest of Home Assistant keeps
running.

`homeassistant` stays privileged during adoption and the upgrade. That goes against the repo's no-privileged
rule, and dropping it should be a separate change so that a Bluetooth or D-Bus failure is not confused with
the version jump.
