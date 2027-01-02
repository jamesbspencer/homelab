# Traefik Reverse Proxy

Traefik acts as the centralized edge router, SSL termination gateway, and reverse proxy for all inbound HTTP/HTTPS traffic to Spencer's Homelab, protected by the **CrowdSec Bouncer Plugin**.

---

## 🎯 Overview & Architecture

* **Role**: Single entry point for routing external and LAN requests to internal Docker containers based on host headers (`*.spencer.lan`).
* **Container Name**: `traefik`
* **Image**: `traefik:latest`
* **Network**: `net1` (Bridge network for routed web services)
* **Bound Host Ports**: `0.0.0.0:80:80` (HTTP), `0.0.0.0:443:443` (HTTPS), IPv4 only (see [Client IP Preservation](#client-ip-preservation))
* **Web UI / Dashboard**: `https://traefik.spencer.lan`
* **Plugins**:
  * `github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin` (`v1.8.4`): Local API threat decision caching and ban enforcement.
  * `github.com/PascalMinder/geoblock` (`v0.3.9`): Inbound geographic filtering (US only allowlist with local RFC 1918 bypass).
* **Logging**: Structured JSON access logs written directly to `/var/log/traefik/access.log`.

```mermaid
flowchart TD
    Client([Client Browser / API Client]) -->|HTTP :80| Redirect["Port 80 Redirect (to HTTPS :443)"]
    Client -->|HTTPS :443| Geo["1. Geoblock Plugin (PascalMinder/geoblock)"]
    
    subgraph Edge Defense Pipeline
        Geo -- "Blocked (Non-US)" --> GeoBlock["403 Forbidden (Geoblocked)"]
        Geo -- "Allowed (US / Private LAN)" --> Bouncer["2. CrowdSec Bouncer Plugin (Stream Mode)"]
        Bouncer -- "Banned (Threat Intel)" --> CSBlock["403 Forbidden (CrowdSec Ban)"]
        Bouncer -- "Allowed" --> Router{"Host Header Router"}
        Bouncer -.->|Periodic sync :8080| LAPI["CrowdSec LAPI (:8080)"]
    end

    subgraph Service Routing [*.spencer.lan]
        Router -->|chat.spencer.lan / ai.spencer.lan| OpenWebUI[Open WebUI :8080]
        Router -->|llm.spencer.lan| LiteLLM[LiteLLM Gateway & UI :4000, LAN-only]
        Router -->|lens.spencer.lan| Lens[LiteLLM Lens :4318, LAN-only]
        Router -->|n8n.spencer.lan| N8N[n8n :5678, LAN-only]
        Router -->|vault.spencer.lan| OpenBaoUI[OpenBao Secrets :8200]
        Router -->|sso.spencer.lan| Authentik[Authentik Server :9000]
        Router -->|logs.spencer.lan| DozzleUI[Dozzle Logs :8080]
        Router -->|push.spencer.lan| NtfyUI[ntfy Alerts :80]
        Router -->|git.spencer.lan| GiteaUI[Gitea :3000]
        Router -->|vfw.wiki.spencer.lan| OtterVFW[OtterWiki VFW :80]
        Router -->|memd.spencer.lan + public domain /mcp, /api/rpc| Memd[Context Vault memd :7811]
        Router -->|home.spencer.lan| HomepageUI[Homepage :3000]
        Router -->|traefik.spencer.lan| TraefikDash[Traefik Dashboard :internal]
    end

    Router -.->|JSON Access Log| AccessLog["/var/log/traefik/access.log"]
    AccessLog -.->|Real-Time Acquisition| CrowdSecEngine["CrowdSec Engine (Parser & Scenarios)"]
```

---

## ⚙️ Configuration

Traefik uses a dual-configuration approach:

### 1. Static Configuration (`traefik/traefik.yml`)
Configures global entrypoints, API/Dashboard enablement, access logging, plugin registration, and provider declarations:
* **Entrypoints**:
  * `web` on `:80` with automatic permanent redirection to `websecure` (:443).
  * `websecure` on `:443` with `forwardedHeaders.trustedIPs` configured for private subnets, and global middleware chain `["geoblock@file", "crowdsec-bouncer@file"]` applied in order.
* **Access Logging**:
  * `filePath: /var/log/traefik/access.log`
  * `format: json`
* **Experimental Plugins**:
  * `crowdsec-bouncer`: `github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin` (`v1.8.4`).
  * `geoblock`: `github.com/PascalMinder/geoblock` (`v0.3.9`).
* **Providers**:
  * `docker`: Watches Docker socket for container labels (`exposedByDefault: false`, network `net1`).
  * `file`: Dynamically watches `traefik/dynamic.yml` (`watch: true`).

> [!IMPORTANT]
> Changes to `traefik/traefik.yml` require a container restart:
> ```bash
> docker compose up -d --force-recreate traefik
> ```

### 2. Dynamic Configuration (`traefik/dynamic.yml`)
Configures dynamic TLS certificates, middlewares, and internal dashboard routing:
* **TLS Certificates**: Loads wildcard certificates from `traefik/certs/cert.pem` and `traefik/certs/key.pem` (`*.spencer.lan`), plus `traefik/certs/wiki-cert.pem` and `traefik/certs/wiki-key.pem` (`*.wiki.spencer.lan` for multi-instance OtterWiki hosts).
* **Middlewares**:
  * `redirect-to-https`: Permanent HTTPS scheme redirection middleware.
  * `geoblock`: Inbound country allowlist middleware configured with `countries: [US]`, `blackListMode: false`, `allowLocalRequests: true`, `xForwardedForReverseProxy: true`, and in-memory LRU cache (`cacheSize: 1000`).
  * `crowdsec-bouncer`: Stream mode middleware pointing to `http://crowdsec:8080`, reading the API key from `/etc/traefik/crowdsec_bouncer_key` with local subnet bypass (`127.0.0.1/32`, `192.168.0.0/16`, `10.0.0.0/8`).
* **Dashboard Router**: Routes `traefik.spencer.lan` to internal `api@internal` service.

### Client IP Preservation
`lan-only`, `geoblock`, CrowdSec and the rate limits only work if Traefik sees real client addresses. If clients appear as the `net1` gateway (`172.18.0.1`), internet visitors count as local and pass `lan-only`. Two host settings prevent this:
* **firewalld**: the `docker` zone must not masquerade. Docker adds its own outbound NAT rules. Check with `sudo firewall-cmd --zone=docker --query-masquerade` (expect `no`); fix with `sudo firewall-cmd --zone=docker --remove-masquerade`, then again with `--permanent`.
* **IPv4-only ports**: `net1` has no IPv6, so IPv6 connections go through `docker-proxy`, which replaces the client address. Keep the `0.0.0.0:` prefix on the Traefik ports.

To check, open a site from another device and confirm that `ClientHost` in the access log is that device's address.

---

## 📁 Mounted Volumes

| Host Path | Container Path | Purpose | Access |
|---|---|---|---|
| `./traefik/traefik.yml` | `/etc/traefik/traefik.yml` | Static configuration | Read/Write |
| `./traefik/dynamic.yml` | `/etc/traefik/dynamic.yml` | Dynamic configuration & TLS | Read/Write |
| `./traefik/acme.json` | `/etc/traefik/acme.json` | ACME storage (permissions 600) | Read/Write |
| `./traefik/certs` | `/etc/traefik/certs` | Wildcard TLS certificates | Read-Only |
| `./traefik/logs` | `/var/log/traefik` | JSON access log directory (read by CrowdSec) | Read/Write |
| `./traefik/crowdsec_bouncer_key` | `/etc/traefik/crowdsec_bouncer_key` | Secret key for CrowdSec bouncer authentication | Read-Only |
| `/var/run/docker.sock` | `/var/run/docker.sock` | Docker provider event socket | Read-Only |

---

## 🏷️ Service Registration Example

To expose any container via Traefik:
```yaml
services:
  my-service:
    image: my-service:latest
    networks:
      - net1
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.my-service.rule=Host(`myservice.spencer.lan`)"
      - "traefik.http.routers.my-service.entrypoints=websecure"
      - "traefik.http.routers.my-service.tls=true"
      - "traefik.http.services.my-service.loadbalancer.server.port=8080"
```
