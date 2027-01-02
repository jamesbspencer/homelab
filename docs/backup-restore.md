# Homelab Backup, NAS Replication & Disaster Recovery Runbook

This runbook documents the automated daily backup pipeline, Synology DiskStation NAS replication, and verified point-in-time restoration procedures for `/data/homelab`.

---

## Architecture & Schedule

```mermaid
flowchart LR
    Cron["Host Cron (Daily 02:00)"] --> Script["scripts/homelab-backup.sh"]
    Script -->|"pg_dumpall + pg_dump"| PG["pgvector (all DBs + globals)"]
    Script -->|"tar.gz archives"| State["Service State (Traefik, OpenBao, Authentik, Gitea, Paperless, OtterWiki, memd, n8n, Configs)"]
    PG --> Local["/data/homelab/backups/ (7 daily, 4 weekly)"]
    State --> Local
    Local -->|"rsync -rltD --delete"| NAS["/mnt/nas-backups/homelab-backups (//nas.spencer.lan/share1)"]
    Script -->|"Completion / Failure Alert"| Ntfy["ntfy (backups topic)"]
```

| Component | Details |
| :--- | :--- |
| **Backup Script** | [`scripts/homelab-backup.sh`](../scripts/homelab-backup.sh) |
| **Schedule** | Daily at `02:00` via host crontab (`0 2 * * * /data/homelab/scripts/homelab-backup.sh >> /data/homelab/backups/backup.log 2>&1`) |
| **Local Staging** | `/data/homelab/backups/` (`daily/` and Sunday `weekly/` hardlink tiers, gitignored) |
| **Retention Policy** | **7 daily** snapshots + **4 weekly** (Sunday) snapshots |
| **NAS Mount** | `//nas.spencer.lan/share1` → `/mnt/nas-backups` via systemd on-demand automount (`x-systemd.automount`, `idle-timeout=60`, `nofail`) |
| **NAS Credentials** | `/etc/nas-backup.creds` (`0600`, `root:root`, outside repository) |
| **NAS Mirror Path** | `/mnt/nas-backups/homelab-backups/` (configured via `BACKUP_NAS_DEST` in `.env`) |
| **Alerts** | `ntfy` topic `backups` (success summary + high-priority failure trap) |

---

## What Is Backed Up

1. **PostgreSQL (`postgres/`)**:
   - `globals.sql.gz` — cluster roles and permissions (`pg_dumpall --globals-only`)
   - `<database>.sql.gz` for every non-template database except `postgres` (currently `authentik`, `gitea`, `litellm`, `memd`, `n8n`, `openwebui`, `openwebui_knowledge`, `paperless`). New databases are included automatically.
2. **Critical Service State (`state/`)**:
   - `traefik.tar.gz` — `traefik/certs`, `traefik/acme.json`, `traefik/traefik.yml`, `traefik/dynamic.yml`
   - `openbao.tar.gz` — `openbao/config`, `openbao/data` (Raft storage)
   - `memd.tar.gz` — `memd/fetch.yaml`, `memd/docs`, `memd/integrations` (`memd/secrets/` intentionally excluded)
   - `n8n.tar.gz` — `n8n/data/storage` (files stored by workflows; may be only an empty folder). `n8n/data/config` is excluded because it can hold the encryption key
   - `authentik.tar.gz` — `authentik/media`, `authentik/custom-templates`
   - `otterwiki.tar.gz` — `otterwiki/` (all wiki instances: `settings.cfg`, `db.sqlite`, Git `repository/`); restore by extracting into `/data/homelab` with the container stopped
   - `gitea.tar.gz` — `gitea/gitea/conf`, `gitea/git/repositories`
   - `paperless.tar.gz` — `paperless/data`, `paperless/media`, `paperless/scripts`
   - `configs.tar.gz` — `docker-compose.yaml`, `llama/presets.ini`, `homepage/config`

> [!NOTE]
> Large re-downloadable artifacts (`llama/models/*.gguf`, Docker images) and secret files (`.env`, `.env.passwords`, `openbao/unseal.keys`, `memd/secrets/*`) are intentionally excluded from plain rsync archives. Keep offline copies of `.env`, `.env.passwords`, `memd/secrets/*`, and OpenBao unseal keys in your password manager. Restored n8n credentials cannot be decrypted without the original `N8N_ENCRYPTION_KEY` from `.env`.

---

## Manual Execution & Verification

```bash
# Dry-run preview (no files written, no notification)
/data/homelab/scripts/homelab-backup.sh --dry-run --no-notify

# Immediate live backup + NAS sync
/data/homelab/scripts/homelab-backup.sh

# Inspect latest snapshots on NAS
ls -lh /mnt/nas-backups/homelab-backups/daily/
```

---

## Restore & Recovery Procedures

Set `SNAP` to the snapshot directory you want to restore (local or NAS):

```bash
SNAP="/mnt/nas-backups/homelab-backups/daily/<YYYYMMDD_HHMMSS>"
```

### 1. Restore a Single PostgreSQL Database (e.g., `paperless`, `authentik`, `gitea`, `openwebui`)

```bash
DB="paperless"
SERVICE="paperless"   # Stop dependent service(s) first (e.g., authentik-server authentik-worker)

docker compose stop "$SERVICE"

# Terminate active connections, recreate database, and restore
docker exec pgvector psql -U postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '${DB}' AND pid <> pg_backend_pid();"
docker exec pgvector psql -U postgres -c "DROP DATABASE IF EXISTS \"${DB}\";"
docker exec pgvector psql -U postgres -c "CREATE DATABASE \"${DB}\" OWNER \"${DB}\";"
gunzip -c "${SNAP}/postgres/${DB}.sql.gz" | docker exec -i pgvector psql -U postgres -d "${DB}" -v ON_ERROR_STOP=1

docker compose start "$SERVICE"
```

*(For `openwebui_knowledge`, set `OWNER "openwebui"` and ensure `CREATE EXTENSION IF NOT EXISTS vector;` before importing. For `memd`, follow the steps below instead. For `n8n`, follow the [n8n guide](n8n.md#restore).)*

**`memd`:** the extensions belong to `postgres` and the tables to `memd`, so create the extensions first, then restore as `memd` without the dump's extension comments (otherwise it stops with `must be owner of extension`):

```bash
(
set -euo pipefail
docker compose --profile ui stop memd-ui memd
docker exec pgvector psql -U postgres -v ON_ERROR_STOP=1 \
  -c 'DROP DATABASE IF EXISTS memd' \
  -c 'CREATE DATABASE memd OWNER memd TEMPLATE template0'
docker exec pgvector psql -U postgres -d memd -v ON_ERROR_STOP=1 \
  -c 'CREATE EXTENSION vector' -c 'CREATE EXTENSION pgcrypto'
gunzip -c "${SNAP}/postgres/memd.sql.gz" | sed '/^COMMENT ON EXTENSION /d' \
  | docker exec -i pgvector psql -U memd -d memd -v ON_ERROR_STOP=1
docker compose --profile ui up -d memd memd-ui
)
```

### 2. Restore Traefik TLS Certificates & ACME State

```bash
docker compose stop traefik
tar -C /data/homelab -xzf "${SNAP}/state/traefik.tar.gz"
chmod 600 /data/homelab/traefik/acme.json
docker compose up -d traefik
```

### 3. Restore OpenBao Raft Storage

```bash
docker compose stop openbao openbao-unseal
mv /data/homelab/openbao/data "/data/homelab/openbao/data.pre-restore.$(date +%s)"
tar -C /data/homelab -xzf "${SNAP}/state/openbao.tar.gz"
docker compose up -d openbao openbao-unseal
docker exec openbao bao status
```

### 4. Restore `memd`, Gitea, or Paperless State

```bash
# Example: Paperless media & data
docker compose stop paperless
tar -C /data/homelab -xzf "${SNAP}/state/paperless.tar.gz"
docker compose up -d paperless

# Example: Context Vault (memd) policy, local docs & filter
docker compose stop memd memd-fetch
tar -C /data/homelab -xzf "${SNAP}/state/memd.tar.gz"
# Restore memd/secrets/{api_token,db_password} from offline vault before starting
docker compose up -d memd-fetch memd

# Example: Gitea repositories & config
docker compose stop gitea
tar -C /data/homelab -xzf "${SNAP}/state/gitea.tar.gz"
docker compose up -d gitea
```

### 5. Full Bare-Metal Disaster Recovery

1. Clone the homelab repository into `/data/homelab` and restore `.env`, `.env.passwords`, `memd/secrets/*`, and `openbao/unseal.keys` from your offline secret vault.
2. Mount `/mnt/nas-backups` and extract all state archives from `${SNAP}/state/*.tar.gz` into `/data/homelab` (`chmod 600 traefik/acme.json`).
3. Start `pgvector` alone (`docker compose up -d pgvector`), wait until healthy, restore `globals.sql.gz`, then create and restore each database from `${SNAP}/postgres/*.sql.gz`.
4. Download GGUF models into `/data/homelab/llama/models/` and bring the full stack online (`docker compose up -d`).
