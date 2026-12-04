# Monitoring

The shared Grafana, Prometheus and Loki stack: what it collects, how to reach it, and what to configure.

One monitoring stack serves every instance on the host. It is started once and picks up instances as they are created, with no restart.

## Starting it

Part of the one-time host setup. It needs `stacks/monitoring/.env`, written by `make generate-stack-envs`.

```shell
COMPOSE_OPTS=-d make start-monitoring
```

`make stop-monitoring` stops it. Volumes persist, so collected metrics and logs survive a restart.

Starting it is optional. Instances run perfectly well without it — they still attach to the `monitoring` network, so nothing fails; Prometheus and Loki simply are not collecting, and the Loki log driver's pushes fail silently on their short timeout. Add it later at any time.

## What is collected

| Component         | Collects                                                                                                   |
|:--|:--|
| **Prometheus**    | Metrics from each instance's DHIS2 `/api/metrics` endpoint and its `postgres-exporter`, plus Traefik and the host. |
| **Loki**          | Logs from every container — DHIS2, PostgreSQL, Traefik — pushed by the Docker Loki log driver.              |
| **Grafana**       | Queries both, with preloaded dashboards. The one user-facing component.                                    |
| **node-exporter** | Host-level CPU, memory, disk and network.                                                                  |
| **cAdvisor**      | Per-container resource usage. Opt-in, see [below](#container-metrics-with-cadvisor).                        |

DHIS2's own monitoring API is enabled on every instance, exposing JVM, database pool, Hibernate, uptime and CPU metrics alongside application metrics.

### Preloaded dashboards

Grafana comes provisioned with community dashboards for Traefik, PostgreSQL and node-exporter (host), plus one for cAdvisor (containers) when that is switched on. There is no DHIS2 application dashboard preloaded — the metrics are being collected and are queryable in Grafana, but you build or import the dashboard for them yourself.

## Reaching Grafana

Grafana is **not** published to the internet. It is served at `https://grafana.internal`, a hostname that resolves only inside the WireGuard tunnel.

1. Make sure the monitoring stack is running and the VPN is up (`make start-vpn`).
2. Connect to the VPN and install the internal certificate authority — see [VPN access](vpn.md).
3. Open `https://grafana.internal` and log in as `admin`, with `GRAFANA_ADMIN_PASSWORD` from `stacks/monitoring/.env`.

Change that password after your first login.

## How instances are discovered

`make start-instance` writes two Prometheus target files:

```text
stacks/monitoring/targets/dhis2/<name>.json       -> <name>-app:8080
stacks/monitoring/targets/postgres/<name>.json    -> <name>-postgres-exporter:9187
```

Prometheus watches those directories through file-based service discovery and begins scraping without a restart. `stop-instance` removes them and scraping stops. Both carry an `instance="<name>"` label, which is how metrics are separated per instance in Grafana. Loki applies the same label to logs.

### The shared monitoring credentials

Prometheus authenticates to each instance's DHIS2 metrics endpoint as a dedicated DHIS2 user, created by the `create-monitoring-user` job when an instance first starts.

Those credentials — `DHIS2_MONITOR_USERNAME` and `DHIS2_MONITOR_PASSWORD` — live in `stacks/monitoring/.env`, and `create-instance` copies them into each new instance's env file. **They must match across all instances**, since one Prometheus scrapes all of them with one set of credentials.

The practical consequence: if you regenerate `stacks/monitoring/.env`, every existing instance's env file is out of step and its DHIS2 targets go DOWN. Either keep the file, or regenerate all the instance env files with it.

## Configuration

Set in `stacks/monitoring/.env`:

| Variable                    | Default  | Purpose                                                              |
|:--|:--|:--|
| `GRAFANA_ADMIN_PASSWORD`    | Generated | Grafana admin login.                                                 |
| `DHIS2_MONITOR_USERNAME`    | `monitor` | DHIS2 user Prometheus scrapes as. Must match every instance.         |
| `DHIS2_MONITOR_PASSWORD`    | Generated | As above.                                                            |
| `PROMETHEUS_RETENTION_TIME` | `15d`     | How long metrics are kept.                                           |
| `LOKI_RETENTION_PERIOD`     | `744h`    | How long logs are kept — 31 days.                                    |
| `GRAFANA_SECRET_KEY`        | Generated | Key Grafana encrypts its stored secrets with, such as data source passwords. Do not change it once Grafana holds any. |

| `CADVISOR_ENABLED` | `false` | Adds cAdvisor and its dashboard, see [below](#container-metrics-with-cadvisor). |

Images are not in that file. `stacks/monitoring/docker-compose.yml` names each by exact version and digest, so that updating this repository updates them, see [updating](updating.md). `GRAFANA_IMAGE`, `PROMETHEUS_IMAGE`, `LOKI_IMAGE`, `NODE_EXPORTER_IMAGE` and `CADVISOR_IMAGE` can be set there to a full image reference to hold a component back.

Logs older than `LOKI_RETENTION_PERIOD` are deleted by Loki's compactor, configured in `stacks/monitoring/config/loki/loki.yml`. Loki also stops accepting logs when the disk holding its volume is more than 90% full, so a full disk shows up as missing logs before it shows up as anything else.

Retention is the setting to think about first: both defaults trade disk for history, and on a busy instance logs in particular can grow quickly. There is no alerting configured — no Alertmanager, no notification channels — so nothing tells you when something is wrong. Watching the dashboards, or wiring up your own alerting, is on you.

## Memory limits

Each container of the supporting stacks has a memory limit. The point is to protect DHIS2 and PostgreSQL: a monitoring component that leaks or is fed a huge query gets restarted by Docker instead of pushing the database out of memory.

The values come from a measurement with one instance under a synthetic load (about 7,000 requests through Traefik in eight minutes, plus queries against Prometheus, Loki, Tempo and Grafana), with at least three times the peak that was seen:

| Container | Peak seen | Limit | Variable |
|:--|:--|:--|:--|
| Traefik | 99 MiB | 512 MiB | `TRAEFIK_MEMORY_LIMIT` in `stacks/traefik/.env` |
| Prometheus | 348 MiB | 2 GiB | `PROMETHEUS_MEMORY_LIMIT` in `stacks/monitoring/.env` |
| Loki | 330 MiB | 1 GiB | `LOKI_MEMORY_LIMIT` in `stacks/monitoring/.env` |
| Grafana | 341 MiB | 1 GiB | `GRAFANA_MEMORY_LIMIT` in `stacks/monitoring/.env` |
| Tempo, per instance | 518 MiB | 2 GiB | `TEMPO_MEMORY_LIMIT` in `instances/<name>/.env` |
| cAdvisor | 167 MiB | 512 MiB | fixed |
| node-exporter | 36 MiB | 128 MiB | fixed |
| postgres-exporter, per instance | 80 MiB | 256 MiB | fixed |
| WireGuard | 60 MiB | 256 MiB | fixed |
| WireGuard proxy | 6 MiB | 128 MiB | fixed |

One instance and a short test are not your server. Prometheus and Traefik grow with the number of instances, Loki with the size of the queries you run, Tempo with traffic. If one of them keeps restarting, look for `OOMKilled` in `sudo docker inspect <container>`, raise its variable and start the stack again.

DHIS2 and PostgreSQL have no limit by default; see [tuning](../guides/production-deployment.md#tuning).

## Container metrics with cAdvisor

The host dashboard shows what the server as a whole is using. To see it per container, CPU, memory and network for each DHIS2 instance, database and supporting service, you need cAdvisor. It is not started by default.

The reason is what it needs in order to work. cAdvisor finds out which container is which by asking Docker, through the Docker socket, and anyone who can talk to that socket can start a container with full access to the host. If an attacker ever got code running inside the cAdvisor container, they would own the server and every instance on it. No other component in this deployment is given that socket. There is no way around it: without the socket cAdvisor still measures, but it can only label the results with internal identifiers, not container names.

What limits the exposure when it is on: it has no capabilities, a read-only filesystem and read-only mounts, publishes no port, and is reachable only from the monitoring stack's own internal network.

To switch it on, set this in `stacks/monitoring/.env` and start the stack again:

```dotenv
CADVISOR_ENABLED=true
```

```shell
COMPOSE_OPTS=-d make start-monitoring
```

That adds the container, a Prometheus scrape job for it and the *cadvisor dashboard* in Grafana. Setting it back to `false` and running the same command removes all three.

## The Loki log driver

Container logs reach Loki through a Docker plugin, which must be installed on the host. `make start-traefik`, `make start-instance` and `make start-vpn` install it if it is missing; to do it by hand, or to upgrade it to the version the script names:

```shell
./scripts/install-loki-driver.sh
```

Traefik's access log and PostgreSQL's log go to Loki this way too. The access log is the record of who connected to an instance and from where, and it is kept for as long as `LOKI_RETENTION_PERIOD` says.

Because logs go to the driver rather than Docker's default json-file driver, `docker logs` output still works, but log rotation and retention are governed by Loki's settings rather than Docker's.

## See also

- [VPN access](vpn.md) — required to reach Grafana.
- [Profiling and APM](profiling.md) — Glowroot and Tempo tracing, which are per instance.
- [Architecture](architecture.md) — the networks involved.
- [Troubleshooting](troubleshooting.md) — targets showing DOWN, and other symptoms.
