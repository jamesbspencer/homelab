# OtterWiki - Multi-Instance Git-Backed Markdown Wikis

[An Otter Wiki](https://otterwiki.com) (`redimp/otterwiki:2`) provides simple Markdown wikis whose pages are stored in a local Git repository. Each wiki runs as its own `otterwiki-<slug>` container with isolated state.

## Instances

| Instance | Container | LAN URL | Public URL | Data |
|---|---|---|---|---|
| VFW Wiki | `otterwiki-vfw` | `https://vfw.wiki.spencer.lan` | `https://${OTTERWIKI_VFW_PUBLIC_DOMAIN}` | `./otterwiki/vfw/data` |

## Architecture

```mermaid
flowchart LR
    Client["Browser (LAN & Public WAN)"] -->|"HTTPS :443"| Traefik["Traefik (Geoblock + CrowdSec)"]
    Traefik -->|"HTTP :80 (net1)"| Wiki["otterwiki-vfw"]
    Wiki --> Data["./otterwiki/vfw/data (/app-data)"]
```

- **Network**: `net1` only; no host ports.
- **Auth**: **Native OtterWiki authentication** (no Authentik ForwardAuth). `READ_ACCESS`, `WRITE_ACCESS`, and `ATTACHMENT_ACCESS` are set to `'REGISTERED'` in `settings.cfg`. On a fresh instance, the first account registered becomes Administrator.
- **Storage**: `settings.cfg`, `db.sqlite`, `.ssh/` (Ed25519 deploy key), and `repository/` (Git clone of `jspencer/vfw` on Gitea) in `./otterwiki/<slug>/data` (gitignored; backed up by `scripts/homelab-backup.sh` as `state/otterwiki.tar.gz`).
- **Gitea Sync (`otterwiki-vfw`)**: Connected via native OtterWiki `GIT_REMOTE_PULL_*` and `GIT_REMOTE_PUSH_*` over SSH (`ssh://git@gitea:22/jspencer/vfw.git`) using a dedicated read/write repository deploy key (`otterwiki-vfw`, `/app-data/.ssh/id_ed25519`). Changes saved in the wiki push to Gitea automatically, and pulls fetch updates from Gitea.
- **UID/GID**: the image honours `PUID`/`PGID`.
- **Health**: `curl` against `127.0.0.1:80` (any HTTP response = up).

## TLS & DNS notes

- **Public domain**: Let's Encrypt HTTP-01 via Traefik (Porkbun `CNAME` record pointing to the root domain).
- **LAN**: `*.spencer.lan` does **not** match `vfw.wiki.spencer.lan` (two labels). Covered by a separate self-signed cert (`traefik/certs/wiki-cert.pem`, SAN `*.wiki.spencer.lan`) registered in `traefik/dynamic.yml` and an OpenWrt `dnsmasq` domain entry (`dhcp.@domain`). Clients must trust `wiki-cert.pem`.

## Adding another wiki (`<slug>`)

1. `mkdir -p otterwiki/<slug>/data && touch otterwiki/<slug>/data/.gitkeep`; create `settings.cfg` (unique `SECRET_KEY`, `READ_ACCESS`/`WRITE_ACCESS`/`ATTACHMENT_ACCESS = 'REGISTERED'`).
2. Add `OTTERWIKI_<SLUG>_SECRET_KEY` / `OTTERWIKI_<SLUG>_PUBLIC_DOMAIN` to `.env` and `.env.example`.
3. Copy the `otterwiki-vfw` service in `docker-compose.yaml`, renaming routers/service/paths.
4. Add public DNS record (Porkbun) and LAN DNS entry (OpenWrt `dhcp`), Homepage tile, and update this guide.

## Operations

```bash
docker logs -f otterwiki-vfw
git -C otterwiki/vfw/data/repository log -n 5 --stat
docker compose pull otterwiki-vfw && docker compose up -d otterwiki-vfw
# Restore: stop container, extract state/otterwiki.tar.gz into /data/homelab, start
```
