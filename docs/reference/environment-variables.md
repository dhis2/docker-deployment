# Environment Variables Documentation

## File: `./docker-compose.yml`

### Service: app

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `DHIS2_IMAGE_REPOSITORY` |  | `dhis2/core` |
| `DHIS2_VERSION` |  | `43` |

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `COMPOSE_PROJECT_NAME` |  | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_DB` | Name of the database to use | `dhis` |
| `POSTGRES_DB_USERNAME` | Database username | `-` |
| `POSTGRES_DB_PASSWORD` | Database password | `-` |
| `SYSTEM_AUDIT_ENABLED` | Enable system audit logging | `off` |
| `DHIS2_ENCRYPTION_PASSWORD` | Key DHIS2 encrypts the secrets it stores in the database with, at least 24 characters. Read by dhis.conf | `-` |

#### Cpus

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `DHIS2_CPU_LIMIT` | CPU limit for DHIS2 in cores, for example 4. 0 means no limit | `0` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `DHIS2_MEMORY_LIMIT` | Memory limit for DHIS2, for example 8g. 0 means no limit. Java sizes its heap from this limit | `0` |

#### Pids_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `DHIS2_PIDS_LIMIT` | Upper limit on DHIS2's processes and threads | `4096` |

### Service: update-admin-password

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_PASSWORD` | Postgres user password | `-` |
| `POSTGRES_DB` | Name of the database to use | `dhis` |
| `DHIS2_ADMIN_USERNAME` | DHIS2 admin username | `-` |
| `DHIS2_ADMIN_PASSWORD` | DHIS2 admin password | `-` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_VERSION` |  | `16-3.7` |

### Service: publish-route

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `COMPOSE_PROJECT_NAME` |  | `-` |

#### Command

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `COMPOSE_PROJECT_NAME` |  | `-` |

### Service: create-monitoring-user

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `DHIS2_HOSTNAME` | Base URL the monitoring user is created against | `http://app:8080` |
| `DHIS2_ADMIN_USERNAME` | DHIS2 admin username | `-` |
| `DHIS2_ADMIN_PASSWORD` | DHIS2 admin password | `-` |
| `DHIS2_MONITOR_USERNAME` | DHIS2 user Prometheus scrapes as; must match stacks/monitoring/.env | `-` |
| `DHIS2_MONITOR_PASSWORD` | Password for the monitoring user; must match stacks/monitoring/.env | `-` |

### Service: postgres-exporter

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_EXPORTER_IMAGE` |  | `quay.io/prometheuscommunity/postgres-exporter:v0.21.1@sha256:a88794758ad461c75f3825b51cde4bde730bdff04b3b24d00efe14217e41f615` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_METRICS_USERNAME` | Metrics user credentials used to scrape PostgreSQL | `-` |
| `POSTGRES_METRICS_PASSWORD` | Metrics user credentials used to scrape PostgreSQL | `-` |
| `POSTGRES_DB` | Name of the database to use | `-` |

## File: `overlays/cadvisor/docker-compose.yml`

### Service: cadvisor

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `CADVISOR_IMAGE` |  | `ghcr.io/google/cadvisor:v0.61.1@sha256:4929b70e82079d001d0028b85d6a4dd25ad4666b719455c9542b983489963916` |

## File: `overlays/glowroot/docker-compose.yml`

### Service: app

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `JDK_JAVA_OPTIONS` | Extra JVM options; the Glowroot agent is appended to whatever is set | `-` |

### Service: glowroot-init

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `PYTHON_IMAGE` |  | `python:3.13.18-alpine@sha256:9ef1a599f863231c3d91e941389bfdc4a2d6070557243d54df1a4e57015b960e` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `GLOWROOT_VERSION` | Glowroot agent version to download | `0.14.4` |
| `EXPECTED_SHA` | SHA256 the downloaded Glowroot agent must match | `3b9db6b0fc0903233c5e17b6cfa7b022ef8ba6d71ae7d39a9fff6f637608f20c` |
| `APP_UID` | User ID owning the agent files; match the app container's user | `65534` |
| `APP_GID` | Group ID owning the agent files; match the app container's group | `65534` |
| `GLOWROOT_ADMIN_PASSWORD` | Password for the Glowroot 'admin' user | `-` |

## File: `overlays/profiling/docker-compose.yml`

### Service: app

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `COMPOSE_PROJECT_NAME` | Instance name; set by make from PROJECT_NAME | `-` |

### Service: tempo

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `TEMPO_IMAGE` |  | `grafana/tempo:2.10.10@sha256:12b0820f13ffa10ce956b6e9acc3b03f3cffded99109be6cc09d106fe56e5d38` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `TEMPO_MEMORY_LIMIT` | Memory limit for this instance's Tempo | `2g` |

### Service: otel-init

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `CURL_IMAGE` |  | `curlimages/curl:8.23.0@sha256:3fb7e13e5d179a845c97d78204f3f1064d1907037f26a3ebf91710571151fd93` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `OTEL_VERSION` | OpenTelemetry Java agent version to download | `2.11.0` |
| `OTEL_JAR_SHA256` | SHA256 the downloaded agent JAR must match | `4cff4ab46179260a61fc0d884f3f170cfbd9d2962dd260be2cff31262d0c7618` |

#### Command

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `OTEL_VERSION` | OpenTelemetry Java agent version to download | `-` |
| `OTEL_JAR_SHA256` | SHA256 the downloaded agent JAR must match | `-` |

## File: `overlays/wireguard/docker-compose.yml`

### Service: internal-certs

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `INTERNAL_CERT_DAYS` | Days the *.internal certificate is valid for; Apple platforms accept at most 825 | `825` |

### Service: wireguard

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `WIREGUARD_IMAGE` |  | `linuxserver/wireguard:1.0.20260223-r0-ls130@sha256:10db56ad834f94541307d5dfdbe87370e26d155bb341a5bf65789f970f24ab5c` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `WIREGUARD_SERVER_URL` | Public endpoint clients connect to; 'auto' detects it | `auto` |
| `WIREGUARD_SERVER_PORT` | UDP port WireGuard listens on | `51820` |
| `WIREGUARD_PEERS` | Comma-separated peer names to generate client configs for | `laptop` |
| `WIREGUARD_INTERNAL_SUBNET` | Tunnel subnet; must not overlap the client's local networks | `10.8.0.0` |
| `WIREGUARD_ALLOWED_IPS` | CIDRs the client routes through the tunnel; the default is a split tunnel that carries only the admin interfaces | `10.8.0.0/24` |

#### Ports

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `WIREGUARD_SERVER_PORT` | UDP port WireGuard listens on | `51820` |

#### Sysctls

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `WIREGUARD_IP_FORWARD` | 0: peers reach only what Traefik serves on the internal entrypoint. 1: the container also routes peer traffic onward, which a full tunnel needs but which lets peers reach every container on the proxy network directly | `0` |

## File: `stacks/backup/docker-compose.yml`

### Service: backup-database

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_DIR` | Host directory for this instance's backups (./backups/<PROJECT_NAME>) | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_DB_USERNAME` | Database username | `-` |
| `POSTGRES_DB_PASSWORD` | Database password | `-` |
| `POSTGRES_DB` | Database username | `dhis` |
| `POSTGRES_BACKUP_FORMAT` | Database backup format | `custom` |
| `POSTGRES_DB_PASSWORD` | Database password | `-` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_VERSION` |  | `16-3.7` |

### Service: backup-file-storage

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_DIR` | Host directory for this instance's backups (./backups/<PROJECT_NAME>) | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_TIMESTAMP` | Backup timestamp. Used to name the backup directory and the backup file. Since those are created by different containers, we need to ensure the backup timestamp is the same for both containers. | `-` |
| `BACKUP_SOURCE_PATH` | Directory to back up | `/opt/dhis2/files` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `RCLONE_IMAGE` |  | `rclone/rclone:1.76.0@sha256:7cbeec24a44f206067597c0368be4de90ae19a64d5113c7d1938bd737a81e466` |

### Service: prune-backups

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_DIR` | Host directory for this instance's backups (./backups/<PROJECT_NAME>) | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_KEEP_DAYS` | Backups older than this many days are deleted by `make prune-backups` | `-` |

### Service: restore-database

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_DIR` | Host directory for this instance's backups (./backups/<PROJECT_NAME>) | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_DB_USERNAME` | Database username | `-` |
| `POSTGRES_DB_PASSWORD` | Database password | `-` |
| `POSTGRES_DB` | Database username | `dhis` |
| `POSTGRES_PASSWORD` | The `PGPASSWORD` environment variable is used by the `pg_dump` command` | `-` |
| `DB_RESTORE_FILE` | Database restore file | `-` |
| `DB_RESTORE_NUMBER_OF_JOBS` | Number of parallel jobs for pg_restore | `4` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_VERSION` |  | `16-3.7` |

### Service: restore-file-storage

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `BACKUP_DIR` | Host directory for this instance's backups (./backups/<PROJECT_NAME>) | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `FILE_STORAGE_RESTORE_SOURCE_DIR` | Directory to restore from | `-` |
| `RESTORE_DESTINATION_PATH` | Directory to restore to | `/opt/dhis2/files` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `RCLONE_IMAGE` |  | `rclone/rclone:1.76.0@sha256:7cbeec24a44f206067597c0368be4de90ae19a64d5113c7d1938bd737a81e466` |

## File: `stacks/monitoring/docker-compose.yml`

### Service: grafana

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `GRAFANA_IMAGE` |  | `grafana/grafana:12.4.15@sha256:2894082f6cf7081aefdc1389265c04000812309208c190d75e8c65f7a30e4b7e` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `GRAFANA_ADMIN_PASSWORD` | Grafana admin password, generated into stacks/monitoring/.env | `-` |
| `GRAFANA_SECRET_KEY` | Key Grafana encrypts its stored secrets with, generated into stacks/monitoring/.env | `SW2YcwTIb9zpOOhoPsMm` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `GRAFANA_MEMORY_LIMIT` | Memory limit for Grafana | `1g` |

### Service: loki

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `LOKI_IMAGE` |  | `grafana/loki:3.7.10@sha256:b43c257ccfc925d4a50b8717cac61a3b51df8c48d01847936057e5c4075a24a7` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `LOKI_RETENTION_PERIOD` | How long container logs are kept (744h = 31 days). Read by config/loki/loki.yml. | `744h` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `LOKI_MEMORY_LIMIT` | Memory limit for Loki. Raise it if queries over long time ranges fail | `1g` |

### Service: prometheus

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `PROMETHEUS_IMAGE` |  | `prom/prometheus:v3.13.5@sha256:aafa9d694e6a883c02db516d9f6e5b84e14195f49a2a6456a4cca815edda72b9` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `PROMETHEUS_RETENTION_TIME` | How long metrics are kept | `15d` |

#### Command

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `PROMETHEUS_RETENTION_TIME` | How long metrics are kept | `15d` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `PROMETHEUS_MEMORY_LIMIT` | Memory limit for Prometheus. Its use grows with the number of instances | `2g` |

### Service: node-exporter

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `NODE_EXPORTER_IMAGE` |  | `prom/node-exporter:v1.13.1@sha256:7296504d4ada44b7d7ab4431e27e9f9900d8488f8d55842f4b12ae2704e16dfe` |

## File: `stacks/postgres/docker-compose.yml`

### Service: database

#### Volumes

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `COMPOSE_PROJECT_NAME` |  | `-` |
| `COMPOSE_PROJECT_NAME` |  | `-` |
| `COMPOSE_PROJECT_NAME` |  | `-` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_PASSWORD` | Postgres user password | `-` |
| `POSTGRES_DB` | Name of the database | `dhis` |
| `POSTGRES_DB_USERNAME` | Database username | `-` |
| `POSTGRES_DB_PASSWORD` | Database password | `-` |
| `POSTGRES_METRICS_USERNAME` | Metrics username | `-` |
| `POSTGRES_METRICS_PASSWORD` | Metrics user password | `-` |

#### Cpus

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_CPU_LIMIT` | CPU limit for PostgreSQL in cores, for example 4. 0 means no limit | `0` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_MEMORY_LIMIT` | Memory limit for PostgreSQL, for example 8g. 0 means no limit. Keep it above shared_buffers plus work memory | `0` |

#### Pids_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_PIDS_LIMIT` | Upper limit on PostgreSQL's processes; it needs one per connection | `1024` |

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `POSTGRES_VERSION` |  | `16-3.7` |

## File: `stacks/traefik/docker-compose.yml`

### Service: traefik

#### Image

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `TRAEFIK_IMAGE` |  | `traefik:v3.7.20@sha256:8301d6f60957a422f98918aacf2b01482abde3e74ead3719aabdb7c64045fe28` |

#### Environment

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `LOG_LEVEL` | Log level | `INFO` |
| `LOG_ACCESS` | Enable access logs | `true` |
| `LOG_FORMAT` | Access log format | `json` |
| `LETSENCRYPT_ACME_EMAIL` | Email address Let's Encrypt registers certificates and expiry notices to | `-` |
| `LETSENCRYPT_ACME_CASERVER` | ACME directory URL; point at the staging CA while testing to avoid rate limits | `https://acme-v02.api.letsencrypt.org/directory` |

#### Mem_Limit

| Variable | Description | Default Value |
|----------|-------------|---------------|
| `TRAEFIK_MEMORY_LIMIT` | Memory limit for Traefik. Raise it on a server with many instances or very many concurrent connections | `512m` |
