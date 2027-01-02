# Context Vault (`memd`)

Self-hosted AI memory server ([`jamesbspencer/context-vault`](https://github.com/jamesbspencer/context-vault)) deployed at release **`v0.2.1`**. Provides versioned, typed, hybrid-searchable memories and ingested web/local documents across Open WebUI and MCP/RPC coding assistants.

---

## Services & Images

| Container | Image | Role | Binding / Networks |
| :--- | :--- | :--- | :--- |
| `memd` | `ghcr.io/jamesbspencer/memd:v0.2.1` | MCP Streamable HTTP (`/mcp`), JSON-RPC (`/api/rpc`), local ONNX CPU embeddings (`BAAI/bge-small-en-v1.5`, zero VRAM, offline) | `https://memd.spencer.lan` (`/mcp`, `/api/rpc`); `127.0.0.1:7811:7811`; `traefik-memd`, `db`, `memd-fetch-net`, `ai` (alias `memd-internal`) |
| `memd-fetch` | `ghcr.io/jamesbspencer/memd-fetch:v0.2.1` | Policy-checked URL fetcher & Markdown/PDF extractor (`trafilatura`, `pypdf`) | internal `:8080`; `memd-fetch-net` (alias `memd-fetch-internal`), `memd-egress` |
| `memd-ui` *(profile `ui`)* | `ghcr.io/jamesbspencer/memd-ui:v0.2.1` | Optional read-only audit web UI proxying read-only RPC ops | `https://memd-ui.spencer.lan` (LAN-only); `127.0.0.1:7812:8080`; `ai`, `traefik-memd` |

All three containers run as non-root `${PUID:-1000}:${PGID:-1000}` with `read_only: true`, `cap_drop: [ALL]`, `no-new-privileges:true`, and bounded `tmpfs` mounts.

---

## Storage & Secrets

- **PostgreSQL**: Reuses the existing `pgvector` container (database `memd`, owner `memd`, extensions `vector` and `pgcrypto`). Schema migrations (`001_init.sql`–`013_link_relations.sql`) run automatically at `memd` startup under an advisory lock.
- **File-based secrets** (gitignored under `memd/secrets/`, mode `0400`):
  - `memd/secrets/api_token` — Bearer token for `/mcp`, `/api/rpc`, and `memd-ui`. Since `v0.2.0` it authenticates as the **bootstrap admin** (full read/write; rows with no owner belong to it). No additional users, teams, or per-client tokens are configured.
  - `memd/secrets/db_password` — Password for the `memd` PostgreSQL role (mirrored in `MEMD_POSTGRES_PASSWORD` inside `.env`).
- **Fetch policy**: `memd/fetch.yaml` (gitignored, mode `0640`; template in [`memd/fetch.yaml.example`](../memd/fetch.yaml.example)). Blocks loopback, link-local, metadata, and private/Docker CIDRs by default; explicitly allowlists unauthenticated Gitea LAN hosts (`git.spencer.lan`, `gitea.spencer.lan`). Authentik ForwardAuth and login-gated UIs (`knowledge`, `rag`, `home`, `docs`, `paperless`, `vfw.wiki`) are intentionally excluded and should be ingested via `memd_ingest_local` (`/docs:ro`) or `oikb`. `memd-fetch` mounts a combined CA bundle (`memd/ca-bundle.crt`, gitignored) via `SSL_CERT_FILE` so Traefik's self-signed wildcard certificates verify cleanly. Changes require restarting `memd-fetch`.
- **Environment variables**: `MEMD_IMAGE_PREFIX`, `MEMD_VERSION` (`v0.2.1`), `MEMD_POSTGRES_DB`/`_USER`/`_PASSWORD`, `MEMD_PUBLIC_DOMAIN`, `MEMD_EXTRA_ALLOWED_HOSTS` (`memd-internal:7811,memd.spencer.lan,memd.spencer.lan:443`, plus the public domain with and without `:443`), `MEMD_HOOK_MIN_SIM_MEMORY` (`0.68`), `MEMD_HOOK_MIN_SIM_DOC` (`0.78`).
- **Trust & split-brain notes**: Recalled content is injected by `memd_filter.py` as `role: "system"`; only ingest trusted documents and keep `ENABLE_SIGNUP=False` in Open WebUI. Open WebUI's native `ENABLE_MEMORIES=True` remains separate from `memd` (cross-client memories live in `memd`, while `oikb`/`knowledge-search` handle Gitea KBs).
- **Local read-only documents**: `memd/docs/` mounted at `/docs:ro` for `memd_ingest_local`, `memd_ingest_repo`, and `memd_ingest_wiki` (all three require an admin token).

---

## Read-Only Web UI (`memd-ui`)

`memd-ui` is enabled with the `ui` Compose profile:

```bash
docker compose --profile ui up -d memd-ui
```

Open `https://memd-ui.spencer.lan` from the LAN and log in with the token from `memd/secrets/api_token`. This needs a `memd-ui.spencer.lan` entry in LAN DNS (OpenWrt `dnsmasq`). The route uses `lan-only@file` and `memd-ratelimit@file`, without Authentik. Do not add a public route.

`memd-ui` itself accepts only **loopback `Host` headers** and matching loopback `Origin` headers on `POST /api/rpc` (returning `421` / `403` otherwise). Traefik rewrites both headers, and forwards `POST /api/rpc` only when the browser's `Origin` is `https://memd-ui.spencer.lan`, so other sites still cannot call it.

It also works locally at `http://127.0.0.1:7812`, or through SSH port forwarding:

```bash
ssh -L 7812:127.0.0.1:7812 <host>
```

---

## Open WebUI Integration

1. **MCP Streamable HTTP Tool Server**: Registered in Open WebUI under ID `memd`:
   - URL: `http://memd-internal:7811/mcp`
   - Auth: Bearer token (`memd/secrets/api_token`)
   - Header: `X-Memd-Client: open-webui`
   - Requires `MEMD_EXTRA_ALLOWED_HOSTS` to include `memd-internal:7811` (and `memd.spencer.lan,memd.spencer.lan:443` for LAN HTTPS clients) to pass DNS-rebinding checks.
2. **Read/Recall Filter Function**: Source stored at `memd/integrations/openwebui/memd_filter.py` and installed in Open WebUI as `memd_memory_filter` (active, non-global by default) with encrypted valves pointing to `http://memd-internal:7811/api/rpc`. Toggle **Global** on in **Admin → Functions** or attach per-model as needed.

---

## LiteLLM MCP Gateway

[LiteLLM](litellm.md#context-vault-memory-mcp) exposes a subset of `memd` tools at `https://llm.spencer.lan/memd/mcp` to LiteLLM keys granted `memd`. It connects to `http://memd-internal:7811/mcp` with the bootstrap admin token and the header `X-Memd-Client: litellm`.

When rotating `memd/secrets/api_token`, also update `MEMD_API_TOKEN` in `.env` and run `docker compose up -d --no-deps litellm`.

---

## Remote / LAN Antigravity CLI Access

Traefik exposes **only** `/mcp` and `/api/rpc` at `https://memd.spencer.lan` over the isolated `traefik-memd` bridge network (protected by `lan-only@file` IP allowlist, `memd-ratelimit@file`, TLS, and Bearer auth; **no** Authentik ForwardAuth; `memd-ui` has its own LAN-only route).

Prerequisites on the remote client:
1. **LAN DNS**: Ensure `memd.spencer.lan` resolves to the homelab host IP (add an A record on your LAN DNS / OpenWrt `dnsmasq` if not already present).
2. **Self-signed TLS trust**: `*.spencer.lan` uses Traefik's self-signed wildcard certificate (`traefik/certs/cert.pem`). Copy and trust `cert.pem` on the remote host (e.g. `/usr/local/share/ca-certificates/` + `update-ca-certificates`, macOS Keychain, or `NODE_EXTRA_CA_CERTS` / `SSL_CERT_FILE`).
3. **No trailing slash / headless clients**: Use `https://memd.spencer.lan/mcp` (without a trailing slash — `/mcp/` is not routed). Browser/webview clients that send `Origin: https://memd.spencer.lan` will be rejected (`403`) by `memd`'s origin check; headless MCP CLI clients work without `Origin`.

Configure Antigravity's `mcp_config.json` (e.g. `~/.gemini/config/mcp_config.json` or `.agents/mcp_config.json`):

```json
{
  "mcpServers": {
    "memd": {
      "serverUrl": "https://memd.spencer.lan/mcp",
      "headers": {
        "Authorization": "Bearer <token from memd/secrets/api_token>",
        "X-Memd-Client": "antigravity"
      }
    }
  }
}
```

---

## Public Internet Access

Traefik also routes `/mcp` and `/api/rpc` at `https://${MEMD_PUBLIC_DOMAIN}` (router `memd-public`). Nothing else is public, including `memd-ui`.

- **Authentication**: the Bearer token is the only login, and it is the bootstrap admin (full read/write). Rotate `memd/secrets/api_token` if it may have leaked.
- **Traefik protection**: `memd-public-ratelimit@file` (120 requests per minute per IP, burst 60), plus the `websecure` entrypoint's geoblock (US only) and CrowdSec.
- **TLS**: Let's Encrypt HTTP-01. The public DNS record (Porkbun `CNAME` to the root domain) must exist before `memd` is recreated with this route.
- **Host check**: the public domain must be listed in `MEMD_EXTRA_ALLOWED_HOSTS`.
- **Clients**: use the Antigravity configuration above with `https://${MEMD_PUBLIC_DOMAIN}/mcp`. No certificate trust step is needed.

To turn public access off, remove the `memd-public` router labels and run `docker compose up -d --no-deps memd`.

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

### Rolling back to `v0.1.3`

Migrations `010`–`013` change the `inbox` and `session_injections` keys, so changing `MEMD_VERSION` alone is not enough: `v0.1.3` cannot write to the transcript inbox on the new schema. Restore a pre-upgrade `memd` database dump together with the old image tag. Memories saved after the upgrade are lost. Follow the [upgrade plan's rollback steps](https://github.com/jamesbspencer/homelab/blob/1d557360b74446f5b9a76b0e7c5b23b6a8d98fd5/docs/superpowers/plans/2027-01-01-memd-v0.2.0-upgrade.md#rollback), which use `backups/pre-memd-v0.2.0/memd.dump`. If that file is gone, use nightly snapshot `20270101_020001` or earlier with the `memd` steps in [Backup & Restore](backup-restore.md).

Backups are automated via [`scripts/homelab-backup.sh`](../scripts/homelab-backup.sh), which dumps the `memd` database from `pgvector` and archives `memd/fetch.yaml`, `memd/docs`, and `memd/integrations`. **`memd/secrets/` is intentionally excluded** (matching `.env`); keep offline copies of `api_token` and `db_password` so restored Open WebUI valves continue to authenticate without `401` errors. On an existing `pgvector/data` cluster, `01-init-databases.sh` does not re-run—provision manually using `TEMPLATE template0` and enable `vector` + `pgcrypto`.
