# Context Vault (`memd`)

Self-hosted AI memory server ([`jamesbspencer/context-vault`](https://github.com/jamesbspencer/context-vault)) deployed at release **`v0.1.2`**. Provides versioned, typed, hybrid-searchable memories and ingested web/local documents across Open WebUI and MCP/RPC coding assistants.

---

## Services & Images

| Container | Image | Role | Binding / Networks |
| :--- | :--- | :--- | :--- |
| `memd` | `ghcr.io/jamesbspencer/memd:v0.1.2` | MCP Streamable HTTP (`/mcp`), JSON-RPC (`/api/rpc`), local ONNX CPU embeddings (`BAAI/bge-small-en-v1.5`, zero VRAM, offline) | `127.0.0.1:7811:7811`; `db`, `memd-fetch-net`, `ai` (alias `memd-internal`) |
| `memd-fetch` | `ghcr.io/jamesbspencer/memd-fetch:v0.1.2` | Policy-checked URL fetcher & Markdown/PDF extractor (`trafilatura`, `pypdf`) | internal `:8080`; `memd-fetch-net` (alias `memd-fetch-internal`), `memd-egress` |
| `memd-ui` *(profile `ui`)* | `ghcr.io/jamesbspencer/memd-ui:v0.1.2` | Optional read-only audit web UI proxying read-only RPC ops | `127.0.0.1:7812:8080`; `ai` |

All three containers run as non-root `${PUID:-1000}:${PGID:-1000}` with `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and bounded `tmpfs` mounts.

---

## Storage & Secrets

- **PostgreSQL**: Reuses the existing `pgvector` container (database `memd`, owner `memd`, extensions `vector` and `pgcrypto`). Schema migrations (`001_init.sql`–`009_memory_expires_at.sql`) run automatically at `memd` startup under an advisory lock.
- **File-based secrets** (gitignored under `memd/secrets/`, mode `0400`):
  - `memd/secrets/api_token` — Bearer token for `/mcp`, `/api/rpc`, and `memd-ui`.
  - `memd/secrets/db_password` — Password for the `memd` PostgreSQL role (mirrored in `MEMD_POSTGRES_PASSWORD` inside `.env`).
- **Fetch policy**: `memd/fetch.yaml` (gitignored, mode `0640`; template in [`memd/fetch.yaml.example`](../memd/fetch.yaml.example)). Blocks loopback, link-local, metadata, and private/Docker CIDRs by default; explicitly allowlists unauthenticated Gitea LAN hosts (`git.spencer.lan`, `gitea.spencer.lan`). Authentik ForwardAuth and login-gated UIs (`knowledge`, `rag`, `home`, `docs`, `paperless`, `vfw.wiki`) are intentionally excluded and should be ingested via `memd_ingest_local` (`/docs:ro`) or `oikb`. `memd-fetch` mounts a combined CA bundle (`memd/ca-bundle.crt`, gitignored) via `SSL_CERT_FILE` so Traefik's self-signed wildcard certificates verify cleanly. Changes require restarting `memd-fetch`.
- **Environment variables**: `MEMD_IMAGE_PREFIX`, `MEMD_VERSION` (`v0.1.2`), `MEMD_POSTGRES_DB`/`_USER`/`_PASSWORD`, `MEMD_EXTRA_ALLOWED_HOSTS` (`memd-internal:7811`), `MEMD_HOOK_MIN_SIM_MEMORY` (`0.68`), `MEMD_HOOK_MIN_SIM_DOC` (`0.78`).
- **Trust & split-brain notes**: Recalled content is injected by `memd_filter.py` as `role: "system"`; only ingest trusted documents and keep `ENABLE_SIGNUP=False` in Open WebUI. Open WebUI's native `ENABLE_MEMORIES=True` remains separate from `memd` (cross-client memories live in `memd`, while `oikb`/`knowledge-search` handle Gitea KBs).
- **Local read-only documents**: `memd/docs/` mounted at `/docs:ro` for `memd_ingest_local`.

---

## Loopback-Only `memd-ui`

`memd-ui` is enabled with the `ui` Compose profile:

```bash
docker compose --profile ui up -d memd-ui
```

By design, `memd-ui` enforces **loopback `Host` headers** (`127.0.0.1`, `localhost`, `[::1]`) and same-host/port loopback `Origin` headers on `POST /api/rpc` (returning `421` / `403` otherwise). Do **not** route it directly through Traefik; access it locally at `http://127.0.0.1:7812` or via SSH port forwarding:

```bash
ssh -L 7812:127.0.0.1:7812 <host>
```

---

## Open WebUI Integration

1. **MCP Streamable HTTP Tool Server**: Registered in Open WebUI under ID `memd`:
   - URL: `http://memd-internal:7811/mcp`
   - Auth: Bearer token (`memd/secrets/api_token`)
   - Header: `X-Memd-Client: open-webui`
   - Requires `MEMD_EXTRA_ALLOWED_HOSTS=memd-internal:7811` on `memd` to pass DNS-rebinding checks.
2. **Read/Recall Filter Function**: Source stored at `memd/integrations/openwebui/memd_filter.py` and installed in Open WebUI as `memd_memory_filter` (active, non-global by default) with encrypted valves pointing to `http://memd-internal:7811/api/rpc`. Toggle **Global** on in **Admin → Functions** or attach per-model as needed.

---

## Operations & Verification

```bash
# Health check
curl -sf http://127.0.0.1:7811/healthz

# Authenticated RPC stats (keeps token out of process arguments)
curl -sf -X POST http://127.0.0.1:7811/api/rpc \
  -H @<(printf 'Authorization: Bearer %s\n' "$(cat /data/homelab/memd/secrets/api_token)") \
  -H 'Content-Type: application/json' \
  -d '{"op":"stats"}'

# Upgrade
docker compose --profile ui pull memd memd-fetch memd-ui
docker compose up -d memd-fetch memd
docker compose --profile ui up -d memd-ui
```

Backups are automated via [`scripts/homelab-backup.sh`](../scripts/homelab-backup.sh), which dumps the `memd` database from `pgvector` and archives `memd/fetch.yaml`, `memd/docs`, and `memd/integrations`. **`memd/secrets/` is intentionally excluded** (matching `.env`); keep offline copies of `api_token` and `db_password` so restored Open WebUI valves continue to authenticate without `401` errors. On an existing `pgvector/data` cluster, `01-init-databases.sh` does not re-run—provision manually using `TEMPLATE template0` and enable `vector` + `pgcrypto`.
