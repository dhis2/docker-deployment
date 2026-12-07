# VPN access via WireGuard

The standalone WireGuard stack provides a private tunnel for reaching admin and
monitoring UIs that are not exposed publicly:

| Hostname                            | Service              |
|:--|:--|
| `grafana.internal`                  | Grafana (monitoring) |
| `${PROJECT_NAME}.glowroot.internal` | Glowroot APM UI      |

DHIS2 itself stays public on `${APP_HOSTNAME}` via Let's Encrypt - only admin
surfaces are moved behind the VPN.

## How it works

```text
Client                          Server
┌──────────┐                    ┌───────────────────────────────────────────┐
│ Browser  │                    │  wireguard container                      │
│          │                    │  ┌─────────────────────────────────────┐  │
│  ↓ DNS   │   WireGuard UDP    │  │ wg0 (10.8.0.1)                      │  │
│ 10.8.0.1 │ ◀───── tunnel ───▶ │  │ CoreDNS  → *.internal → 10.8.0.1    │  │
│          │                    │  │ socat    → :443 → traefik:8443      │  │
│  ↓ TCP   │                    │  └─────────────────────────────────────┘  │
│ :443     │                    │             │                             │
└──────────┘                    │             ▼  (proxy network)            │
                                │  ┌─────────────────────────────────────┐  │
                                │  │ traefik                             │  │
                                │  │  internal.yml → grafana, glowroot   │  │
                                │  │  TLS: wireguard-certs volume        │  │
                                │  └─────────────────────────────────────┘  │
                                └───────────────────────────────────────────┘
```

- **WireGuard** (`linuxserver/wireguard`, pinned to an exact build) terminates the VPN tunnel and generates per-peer client configs under `overlays/wireguard/config/`. It does not route peer traffic onward by default, so a peer reaches the two things listed here and nothing else, see [what a peer can reach](#what-a-peer-can-reach).
- **CoreDNS** (bundled in the WireGuard container, configured via
  `overlays/wireguard/coredns/Corefile`) answers `*.internal` with `10.8.0.1` for VPN clients.
- **socat sidecar** (`wireguard-proxy`) runs in the WireGuard container's network namespace and forwards `10.8.0.1:443` to `traefik:8443` over the
  `proxy` Docker network. `8443` is Traefik's `internal` entrypoint, which is not published to the host, preventing direct internet access under normal Docker bridge networking. The Docker host and other containers on `proxy` can still reach it. Docker DNS resolves `traefik` on each new connection, so Traefik container restarts don't require any reconfiguration.
- **internal-certs** runs on every launch and, the first time, issues a root CA and a certificate for `grafana.internal` / `${PROJECT_NAME}.glowroot.internal`, stored in the
  `wireguard-certs` Docker volume. The CA can only sign `.internal` names and its private key is never stored, see [TLS certificates](tls.md#internal-hostnames--a-private-authority).
- **Traefik** mounts the same `wireguard-certs` volume read-only at
  `/etc/traefik/certs/` and serves the internal routes defined in
  `stacks/traefik/conf.d/internal.yml`. Internal routes use the
  `security-internal` middleware (everything `security` has except HSTS) - HSTS on a self-signed cert would lock browsers out unrecoverably if a client hit the route before trusting the CA.

## Configuration

The VPN stack reads `overlays/wireguard/.env`, created by `make generate-stack-envs`
from `overlays/wireguard/.env.template`. Edit it before launching:

| Variable                    | Default       | Description                                                            |
|:--|:--|:--|
| `WIREGUARD_PEERS`           | `dhis2`       | Comma-separated peer names to generate configs for                     |
| `WIREGUARD_SERVER_URL`      | `auto`        | Public endpoint clients connect to (use the server's public IP or FQDN) |
| `WIREGUARD_SERVER_PORT`     | `51820`       | UDP port WireGuard listens on                                          |
| `WIREGUARD_INTERNAL_SUBNET` | `10.8.0.0`    | Tunnel subnet (must not overlap with the client's local networks)      |
| `WIREGUARD_ALLOWED_IPS`     | `10.8.0.0/24` | CIDRs routed through the tunnel on the client. Default (split tunnel) reaches all `*.internal` services and works with every client; `0.0.0.0/0` (full tunnel) needs wg-quick/official apps, not NetworkManager, and `WIREGUARD_IP_FORWARD=1` |
| `WIREGUARD_IP_FORWARD`      | `0`           | Whether the server routes peer traffic onward. `0` limits peers to the admin interfaces. `1` is needed for a full tunnel, see [what a peer can reach](#what-a-peer-can-reach) |

## Launch

Assumes `make generate-stack-envs` has already been run during server setup (it
creates `overlays/wireguard/.env`). Edit that file, then start the VPN:

```shell
# in overlays/wireguard/.env, set WIREGUARD_SERVER_URL and WIREGUARD_PEERS
make start-vpn
```

This brings up `internal-certs` (one-shot - issues the certificates on first run,
no-op afterwards), then `wireguard`, then `wireguard-proxy`, and finally touches
`stacks/traefik/conf.d/internal.yml` so the running Traefik reloads and picks
up the newly issued certificates. It ends by printing what the certificate job did,
including the certificate's expiry date.

Use `make stop-vpn` to tear down the stack. Peer configs and the cert volume
persist across restarts.

> **Firewall:** UDP `WIREGUARD_SERVER_PORT` (default `51820`) must be open inbound
> on the server. The `server-provisioning/` playbook opens 51820 by default
> (`firewall_allowed_udp_ports`). If you change the port, list the new one there
> too: the firewall matches the port clients connect to.

> **Running the server on macOS (Docker Desktop):** disable *Settings -> Resources -> Network -> "Use kernel networking for UDP"*. With it enabled (the default), inbound UDP to a published port has its source IP rewritten before delivery, which breaks the WireGuard handshake.

## What a peer can reach

With the default `WIREGUARD_IP_FORWARD=0`, the VPN server does not forward packets. A connected peer can reach exactly two things, both on `10.8.0.1`: DNS, and port 443, which leads to Traefik's internal entrypoint and so to Grafana and Glowroot behind their own logins. It cannot reach any container directly, whatever `AllowedIPs` its own configuration claims.

`WIREGUARD_IP_FORWARD=1` turns forwarding on, which a full tunnel (`WIREGUARD_ALLOWED_IPS=0.0.0.0/0`) needs in order to carry the peer's internet traffic. The cost is that every peer can then also open connections to every container on the `proxy` network, each DHIS2 instance and Traefik included, on any port and without passing through Traefik. Only turn it on if every peer is as trusted as a server administrator.

Changing either setting takes effect at the next `make start-vpn`.

## macOS clients

The macOS WireGuard app differs from Linux + NetworkManager in two ways:

- **`.internal` name resolution.** A bare domain in the tunnel's `DNS =` line is treated as a *search* domain, not a split-DNS *match* domain, so `grafana.internal` will not resolve by name. Instead add a resolver file (active while the tunnel is up): `sudo mkdir -p /etc/resolver && printf 'nameserver 10.8.0.1\n' | sudo tee /etc/resolver/internal` (remove with `sudo rm /etc/resolver/internal`).
- **Use `https://`.** The tunnel forwards only port 443, so opening `grafana.internal` (which defaults to `http://`) fails with `ERR_CONNECTION_REFUSED`. Always use `https://grafana.internal`.

## Enrol a peer

After `make start-vpn`, each peer's config lives at
`overlays/wireguard/config/peer_<name>/peer_<name>.conf` (root-owned because
the container ran as root). Extract one with:

```shell
sudo cat overlays/wireguard/config/peer_alice/peer_alice.conf > alice.conf
```

For mobile clients, QR codes are written alongside as `peer_<name>.png`.

Import on Linux with NetworkManager:

```shell
nmcli connection import type wireguard file ./alice.conf
# Route .internal queries to the VPN's CoreDNS instead of the system resolver
nmcli connection modify alice ipv4.dns-search "~internal"
nmcli connection up alice
```

The `~internal` search domain is important: it tells systemd-resolved to send
`.internal` queries to the WireGuard DNS (10.8.0.1) rather than the system's
default resolver, which would otherwise return NXDOMAIN.

## Trust the internal CA

The root CA is self-signed and unique per server. Without installing
it, browsers reject `https://grafana.internal` with an untrusted-cert warning.
It is limited to `.internal` names, so trusting it does not let anyone holding
it impersonate other websites to you.
Export it from the `wireguard-certs` volume:

```shell
make get-vpn-ca
```

This writes `rootCA.pem` to the current directory. Install it in the OS trust
store:

- **Linux (Fedora/RHEL):** `sudo cp rootCA.pem /etc/pki/ca-trust/source/anchors/dhis2-mkcert.crt && sudo update-ca-trust`
- **Linux (Debian/Ubuntu):** `sudo cp rootCA.pem /usr/local/share/ca-certificates/dhis2-mkcert.crt && sudo update-ca-certificates`
- **macOS:** `sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain rootCA.pem`

Restart the browser (full quit) after installing.

### Replacing the CA

The certificate is valid for 825 days and cannot be renewed under the same CA,
because the CA's private key is not kept. `make start-vpn` prints the expiry date.
To issue a new CA and certificate:

```shell
make rotate-vpn-ca
make get-vpn-ca
```

Install the new `rootCA.pem` on every client as above, and remove the previous one
from their trust stores.

A server set up with an earlier version of this stack has a CA made by `mkcert`,
which was not limited to `.internal` names and whose private key was left in a
stopped container on the server. `make start-vpn` removes that container and prints
a warning for as long as the old CA is in use. Replace it the same way, and make
sure the old CA is removed from every client: it is the one that could have been
misused.

> **Note:** Firefox uses its own trust store. Install via
> *Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import*.

## Verify

With the VPN connected and the CA installed:

```shell
resolvectl query grafana.internal     # should resolve to 10.8.0.1 via the VPN link
curl https://grafana.internal/api/health
```

The public DHIS2 hostname should continue to work whether or not the VPN is up:

```shell
curl https://${APP_HOSTNAME}/
```
