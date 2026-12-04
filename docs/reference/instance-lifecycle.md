# Instance lifecycle

What each `make` target does, and what it changes on disk and in Docker.

## Variables

| Variable                | Default              | Applies to                | Purpose                                                                                                     |
|:--|:--|:--|:--|
| `PROJECT_NAME`          | the directory name   | All per-instance targets  | Names the instance. Used as the Compose project name; the instance's files live in `instances/<name>/`.      |
| `APP_HOSTNAME`          | —                    | `create-instance`         | The public hostname for the instance. Required.                                                             |
| `SUDO`                  | `sudo`               | Every target using Docker | Set to empty (`SUDO=`) to call Docker directly instead of through `sudo`.                                   |
| `COMPOSE_OPTS`          | —                    | `start-*` targets         | Appended to `docker compose up`, so it takes that command's own options — `-d` to detach, `--force-recreate`, `--no-deps`. It cannot add compose files: `-f` is a global flag on `docker compose` and has to precede `up`. |
| `BACKUP_DIR`            | `./backups/<name>`   | Backup and restore        | Where dumps are written and read from.                                                                      |
| `BACKUP_TIMESTAMP`      | UTC timestamp        | Backup                    | Overrides the generated filename stem.                                                                      |
| `BACKUP_KEEP_DAYS`      | none                 | `prune-backups`           | Backups older than this many days are deleted. Required by that target.                                     |
| `CONFIRM`               | none                 | `delete-instance`, `clean` | Set to `yes` to skip the confirmation. Required when there is no terminal to ask on.                       |
| `DB_RESTORE_FILE`       | —                    | `restore-database`        | Dump filename, relative to `BACKUP_DIR`.                                                                    |
| `FILE_STORAGE_RESTORE_SOURCE_DIR` | —          | `restore-file-storage`    | File storage archive directory, relative to `BACKUP_DIR`.                                                   |

Because `PROJECT_NAME` defaults to the name of the directory you are in, always set it explicitly on per-instance targets. Forgetting it targets an instance named after your checkout.

## States

An instance is in one of three states.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> Configured : make create-instance<br/>writes instances/name/

    Configured --> Running : make start-instance<br/>starts database + app, registers routes

    Running --> Configured : make stop-instance<br/>stops containers, removes routes<br/>configuration is kept

    Configured --> [*] : make delete-instance<br/>destroys data and configuration
    Running --> [*] : make delete-instance
```

- **Configured** — `instances/<name>/` exists with an env file and configuration. No containers, no routes, no data.
- **Running** — containers up, Traefik routing the hostname, Prometheus scraping it.
- **Deleted** — nothing left. Irreversible.

## Host setup targets

Run once per host, not per instance.

| Target                 | What it does                                                                                                                     |
|:--|:--|
| `generate-stack-envs`  | Writes `stacks/traefik/.env`, `stacks/monitoring/.env` and `overlays/wireguard/.env` with generated passwords. Requires `GEN_LETSENCRYPT_ACME_EMAIL`. Refuses to overwrite existing files. |
| `start-traefik`        | Creates the shared networks and volumes, then starts Traefik. Watches `stacks/traefik/conf.d/` for route changes.                |
| `stop-traefik`         | Stops and removes the Traefik containers. Volumes, including issued certificates, are kept.                                      |
| `start-monitoring`     | Starts Grafana, Prometheus, Loki and node-exporter, plus cAdvisor if `CADVISOR_ENABLED=true` is set in `stacks/monitoring/.env`. Watches `stacks/monitoring/targets/` for new scrape targets. |
| `pull`                 | Fetches the images of the shared stacks and of every instance. Restarts nothing; see [updating](updating.md).                     |
| `stop-monitoring`      | Stops and removes the monitoring containers. Volumes, including collected metrics and logs, are kept.                            |
| `start-vpn`            | Starts WireGuard and its proxy, minting the `*.internal` certificates on first run.                                              |
| `stop-vpn`             | Stops the VPN. Peer configurations and certificates persist.                                                                     |
| `get-vpn-ca`           | Writes `rootCA.pem` to the current directory, for installing in a client's trust store.                                          |
| `ensure-networks`      | Creates the shared `proxy` and `monitoring` networks. Idempotent, and a prerequisite of the `start-*` targets, so rarely run directly. |
| `ensure-volumes`       | Creates the shared volumes. Same.                                                                                                |
| `install-loki-driver`  | Installs the Docker Loki log driver plugin if absent. Run automatically by `start-instance` and `start-vpn`.                      |

The three `.env` files created by `generate-stack-envs` are written `0600` and contain credentials. They are gitignored — keep them out of version control, and back them up somewhere safe, since the Grafana password and the shared monitoring credentials only exist there.

## Per-instance targets

| Target             | What it does                                                                                                                                   |
|:--|:--|
| `create-instance`  | Generates `instances/<name>/.env` with passwords and the given `APP_HOSTNAME`, and copies `config/dhis2/` and `config/postgresql/` into `instances/<name>/`. Refuses to run if either already exists. No containers are started. |
| `start-instance`   | See [below](#what-start-instance-does).                                                                                                        |
| `stop-instance`    | Brings the app, overlay and database containers down, removes the `<name>-db` network, and deletes the Traefik route and both Prometheus target files. Volumes and `instances/<name>/` are kept. |
| `delete-instance`  | Everything `stop-instance` does, plus removing the data volumes and the `instances/<name>/` directory. **Irreversible.** Asks for confirmation on a terminal. Without one, as in cron or a script, it refuses unless `CONFIRM=yes` is set. |
| `list-instances`   | Prints every configured instance with its hostname and running container count.                                                                |
| `start-postgres`   | Runs `check-instance-config`, creates the `<name>-db` network and starts only PostgreSQL, waiting for health. A prerequisite of `start-instance`. |
| `check-instance-config` | Fails if the instance does not exist, or if `instances/<name>/postgresql/` is missing `postgresql.conf`, `pg_hba.conf` or `conf.d/`, printing the fix. Changes nothing. Run by `start-postgres`. |
| `config`           | Prints the fully resolved Compose configuration for the instance. Useful for checking what a variable actually evaluated to.                    |

## Server-wide targets

Act on every instance in `instances/` and all shared stacks at once.

| Target  | What it does |
|:--|:--|
| `stop`  | Runs `stop-instance` for every instance, then `stop-vpn`, `stop-monitoring` and `stop-traefik`. All volumes and `instances/*/` are kept. |
| `clean` | Like `stop`, but also removes every volume: each instance's data, monitoring data, Traefik certificates and the `*.internal` certificates. `instances/*/`, the stack `.env` files and the VPN peer configurations are kept, so everything can be started again from scratch. **Irreversible.** Asks for confirmation on a terminal, and refuses without one unless `CONFIRM=yes` is set. |

### What `start-instance` does

```mermaid
sequenceDiagram
    actor Operator
    participant Make
    participant Docker
    participant Traefik
    participant Prometheus

    Operator->>Make: PROJECT_NAME=name make start-instance
    Make->>Docker: ensure proxy + monitoring networks exist
    Make->>Docker: install Loki log driver if missing
    Make->>Docker: create name-db network
    Make->>Docker: compose up postgres --wait
    Docker-->>Make: PostgreSQL healthy
    Make->>Traefik: remove conf.d/name.yml
    Make->>Prometheus: write targets/dhis2/name.json
    Make->>Prometheus: write targets/postgres/name.json
    Note right of Prometheus: scraping begins
    Make->>Docker: compose up app + overlays
    Docker->>Docker: app healthy, update-admin-password
    Docker->>Traefik: publish-route writes conf.d/name.yml
    Note right of Traefik: route live within ~1s
    Docker-->>Operator: serving on APP_HOSTNAME
```

The containers started for each instance are the application, PostgreSQL, `postgres-exporter`, `tempo`, and the one-shot `otel-init`, `glowroot-init`, `update-admin-password`, `publish-route` and `create-monitoring-user` jobs. The profiling and Glowroot overlays are applied unconditionally — see [profiling and APM](profiling.md).

`update-admin-password` runs on **every** start, re-applying `DHIS2_ADMIN_PASSWORD` from the env file. This is what makes it safe to restore a database dump that carries its own users and still log in with a password you know. It also means a password you change inside DHIS2 is reset on the next `start-instance` unless you update the env file too.

The public route is not published until `update-admin-password` has succeeded, so the instance is never reachable from the internet with the default `admin` / `district` credentials. `start-instance` removes the route before starting, and `publish-route` writes it again once the password is set. If `update-admin-password` fails, the instance keeps running but stays unrouted. If `publish-route` itself fails, `start-instance` exits with an error instead of reporting success for an instance nobody can reach.

`publish-route` writes the route as container root. On a server where Docker remaps container root to an unprivileged host user, which the provisioning playbook sets up, that user cannot write to a directory the operator owns. `start-instance` therefore runs `scripts/grant-container-write.sh` first, which gives `stacks/traefik/conf.d/` to the group container root maps to. `make backup` does the same for `backups/<name>/`.

Once the route is published, `start-instance` removes the finished `update-admin-password`, `create-monitoring-user` and `glowroot-init` containers. Their environment holds passwords, which `docker inspect` would otherwise keep showing. If one of them fails it is left in place, so its log can be read.

Starting an instance is idempotent. Running `start-instance` against a running instance reconciles it with its configuration, which is how you apply a configuration change.

## Files an instance owns

| Path                                               | Written by        | Contains                                              |
|:--|:--|:--|
| `instances/<name>/.env`                            | `create-instance` | Hostname, versions, all generated credentials (`0600`) |
| `instances/<name>/dhis2/dhis.conf`                 | `create-instance` | DHIS2 configuration for this instance                 |
| `instances/<name>/postgresql/`                     | `create-instance` | PostgreSQL configuration for this instance            |
| `instances/<name>/traefik.yml`                     | `start-instance`  | The rendered route, before it is published            |
| `stacks/traefik/conf.d/<name>.yml`                 | `publish-route`   | The public route and the Glowroot internal route      |
| `stacks/monitoring/targets/dhis2/<name>.json`      | `start-instance`  | Prometheus scrape target for the application          |
| `stacks/monitoring/targets/postgres/<name>.json`   | `start-instance`  | Prometheus scrape target for the database exporter    |
| `backups/<name>/`                                  | `backup`          | Database dumps and file storage archives              |

Docker volumes hold the database, DHIS2 file storage, and each shared stack's data. They are named after the Compose project, so they survive `stop-instance` and are removed by `delete-instance` and `clean`.

## Development targets

Covered in [contributing](../contributing.md): `init`, `reinit`, `check`, `playwright`, `test`, `test-ui`, `docs`.

## See also

- [DHIS2 versions and upgrades](dhis2-versions.md) — choosing a version, and the upgrade procedure.
- [Architecture](architecture.md) — the networks these containers join and why.
- [Environment variables](environment-variables.md) — every variable in the compose files.
- [Backup and restore](backup-restore.md).
