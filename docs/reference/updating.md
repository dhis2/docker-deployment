# Updating

Keeping the deployment patched: the container images, this repository, Docker and the host.

Upgrading DHIS2 itself is a separate procedure with its own risks, covered in [DHIS2 versions and upgrades](dhis2-versions.md).

## What updates by itself, and what does not

| Component | Updates by itself? | How it is updated |
|:--|:--|:--|
| Ubuntu packages | Yes, security updates, through unattended-upgrades | Nothing to do, except rebooting when a new kernel asks for it |
| The kernel | Installed automatically, but only active after a reboot | Reboot, see [the host](#the-host) |
| Docker Engine, containerd and Compose | No. They come from Docker's own repository, which unattended-upgrades does not cover | `apt upgrade`, see [the host](#the-host) |
| Traefik, monitoring and VPN images | No. This repository pins each to an exact version, and Dependabot proposes newer ones here | [The routine](#the-routine) below |
| PostgreSQL and DHIS2 images | No. Their versions are yours to choose, in `instances/<name>/.env` | [DHIS2 versions and upgrades](dhis2-versions.md) |
| The Loki log driver plugin | No | [The log driver](#the-log-driver) |

Nothing on the server notifies you that an update is waiting, so do the routine on a schedule. Once a month is a reasonable start, and sooner when a security fix is announced for Traefik, which is the part that faces the internet.

## The routine

The compose files in this repository name every image by exact version and by digest, the checksum of its content. A server therefore runs exactly what was tested, and an image cannot be swapped for other content under the same tag. Updating the repository updates the versions, and `make pull` fetches them.

```shell
cd /opt/dhis2

# 1. A backup of every instance first
PROJECT_NAME=prod make backup

# 2. Bring the repository up to date, and read what changed
git pull
git log --oneline ORIG_HEAD..HEAD

# 3. Fetch the images. Nothing is restarted yet
make pull

# 4. Recreate the containers whose image or configuration changed
COMPOSE_OPTS=-d make start-traefik       # every instance is unreachable for a few seconds
COMPOSE_OPTS=-d make start-monitoring
make start-vpn
COMPOSE_OPTS=-d PROJECT_NAME=prod make start-instance   # for each instance; restarts DHIS2 if it changed
```

Each `start-*` target only recreates what differs from what is running, so running one that has nothing to do is harmless.

**Verify:** `sudo docker ps` shows everything `Up` and healthy, the instance answers on its hostname, and Grafana still shows fresh data.

Because the versions are exact, a patch release of Traefik or Grafana reaches a server only through this repository: `git pull` is the step that brings it, and skipping it means running the same build indefinitely.

Old images stay on disk after an update. Remove the ones no container uses any more:

```shell
sudo docker image prune
```

### Holding a version back

To keep one component on an older version, set its variable in the stack's `.env` to a full image reference, for example `GRAFANA_IMAGE=grafana/grafana:12.4.15` in `stacks/monitoring/.env`. Remove the line again when the reason is gone: an image set there no longer follows this repository, and is not checked against a digest unless you write one.

### How new versions get into this repository

For maintainers. [Dependabot](../../.github/dependabot.yml) checks weekly and opens a pull request when a pinned image, the Ansible version, a GitHub Action or a pre-commit hook has a newer release. For an image it updates the tag and the digest together. It can only read an image whose whole reference is written out, which is why the compose files use `${GRAFANA_IMAGE:-grafana/grafana:<version>@sha256:<digest>}` and not a variable for the tag alone.

GitHub reads Dependabot's configuration from the default branch only, so it does nothing until that file is on `master`.

Dependabot cannot see the following. Check them by hand when you do the routine, and bump them here:

| What | Where |
|:--|:--|
| Loki log driver plugin | `LOKI_DRIVER_VERSION` in `scripts/install-loki-driver.sh` |
| OpenTelemetry Java agent and its checksum | `OTEL_VERSION` and `OTEL_JAR_SHA256` in `overlays/profiling/docker-compose.yml` |
| Glowroot agent and its checksum | `GLOWROOT_VERSION` and `EXPECTED_SHA` in `overlays/glowroot/docker-compose.yml` |
| `server-baseline` collection | the commit in `requirements.yml` |
| The `busybox` image used by `scripts/grant-container-write.sh` | that script |
| PostGIS release line | the default `POSTGRES_VERSION` in `.env.template` and the compose files |

## The log driver

The Loki log driver is a Docker plugin, not a container, so `make pull` does not touch it. `scripts/install-loki-driver.sh` names the version and upgrades an installed plugin to it. Containers that log through the plugin have to be stopped while it is replaced:

```shell
make stop
sudo ./scripts/install-loki-driver.sh
```

Then start the stacks and instances again as in step 4 of the routine.

## The host

Security updates for Ubuntu's own packages are installed automatically. Two things are not:

**Docker.** Docker Engine, containerd and the Compose plugin are installed from Docker's repository. Update them by hand:

```shell
sudo apt update
sudo apt upgrade
```

Upgrading Docker restarts the Docker daemon and with it every container, DHIS2 and PostgreSQL included, so do it in a maintenance window. The containers come back by themselves.

**Reboots.** A new kernel is installed automatically but only runs after a reboot. Check, and reboot in a maintenance window when the file is there:

```shell
cat /var/run/reboot-required 2>/dev/null
sudo reboot
```

All stacks and instances start again after a reboot without any command.

## Upgrading a server that already runs this deployment

Changes that need a step from you when you update a server set up from an earlier state of this branch.

### Monitoring stack

- **Remove the image versions from `stacks/monitoring/.env`.** Earlier versions of `generate-stack-envs` wrote `GRAFANA_VERSION`, `PROMETHEUS_VERSION`, `LOKI_VERSION`, `NODE_EXPORTER_VERSION` and `CADVISOR_VERSION` into it. Those variables are no longer read, so delete the lines. Other `*_VERSION` variables you may have set for the shared stacks are ignored in the same way; the replacements are the `*_IMAGE` variables described under [holding a version back](#holding-a-version-back).
- **cAdvisor is no longer started by default.** It needs the Docker socket, which is equivalent to root on the host. The next `make start-monitoring` removes its container, and the per-container dashboard with it. To keep it, add `CADVISOR_ENABLED=true` to `stacks/monitoring/.env` first, see [monitoring](monitoring.md#container-metrics-with-cadvisor).
- **Loki moves from 2.9 to 3.7** and to a storage format the old version did not use. Logs collected before the update can no longer be read. They were never deleted either, so reclaim the space by starting Loki on an empty volume:

    ```shell
    make stop-monitoring
    sudo docker volume rm monitoring_loki
    COMPOSE_OPTS=-d make start-monitoring
    ```

- **Prometheus moves from 2.45 to 3.13.** It reads the existing metrics, but once it has run, the data cannot be opened by a Prometheus older than 2.55.
- **Grafana moves from 10.0 to 12.4.** Dashboards and users are kept. Grafana 12 no longer has the old "graph" and "singlestat" panel types, which the preloaded PostgreSQL dashboard uses, and replaces them with their successors when a dashboard is opened. Look at that dashboard, and at any of your own from before, after the update.
- **`GRAFANA_SECRET_KEY`.** Add a line `GRAFANA_SECRET_KEY=<a long random string>` to `stacks/monitoring/.env`, but only if you have not stored secrets in Grafana yet, such as a data source password. Secrets already stored were encrypted with Grafana's built-in key and become unreadable under a new one.

- **The supporting containers now have memory limits**, sized for a small server. On a server with many instances, check after the update that none of them is being restarted for lack of memory, see [memory limits](monitoring.md#memory-limits).

### Instances

- **Tempo moves from 2.3 to 2.10** and cannot open the traces the old version stored. After the update its container restarts over and over, and `sudo docker ps` shows it as `Restarting`. DHIS2 keeps running, but no traces are collected. Traces are only kept for an hour, so nothing of value is lost by starting Tempo on an empty volume. Do this for each instance:

    ```shell
    sudo docker rm --force <name>-tempo-1 <name>-tempo-init-1
    sudo docker volume rm <name>_tempo
    COMPOSE_OPTS=-d PROJECT_NAME=<name> make start-instance
    ```

    This does not restart DHIS2.

- **`POSTGRES_VERSION`** stays at whatever the instance's `.env` says. If that is `16-master`, the database runs a development build of PostGIS. Moving it to a release tag such as `16-3.7` puts an older PostGIS library under an existing database, so try it on a restored copy first.
- **Secure cookies.** Add `server.https = on` to `instances/<name>/dhis2/dhis.conf` and restart the instance. New instances get it automatically.
- **`encryption.password`.** New instances get their own key. An existing instance has been encrypting with DHIS2's built-in key. Setting a key now makes whatever it already encrypted unreadable, so only add `encryption.password` to an existing instance's `dhis.conf` if you are prepared to enter those secrets again.

- **Take back earlier permission workarounds.** `start-instance` now gives container root the access it needs to `stacks/traefik/conf.d/` by itself, but it does not remove access that was added by hand. If you made that directory writable for everyone to get a route published, undo it: `chmod o-w stacks/traefik/conf.d`. Any account on the server could otherwise add a route to Traefik.

### Backups

- Backups made earlier are readable by every account on the server. Close them once: `sudo chmod -R go-rwx backups/`.
- Scripts that call `make delete-instance` or `make clean` now need `CONFIRM=yes`.

### VPN

- **Replace the certificate authority**, see [replacing the CA](vpn.md#replacing-the-ca). The old one was not limited to `.internal` names and its private key stayed on the server.
- **Full tunnels need `WIREGUARD_IP_FORWARD=1`** in `overlays/wireguard/.env`. Without it the VPN only carries the admin interfaces, see [what a peer can reach](vpn.md#what-a-peer-can-reach).

## See also

- [DHIS2 versions and upgrades](dhis2-versions.md).
- [Instance lifecycle](instance-lifecycle.md): what each `make` target changes.
- [Monitoring](monitoring.md).
