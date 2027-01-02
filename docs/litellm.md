# LiteLLM Proxy - LLM Gateway

LiteLLM provides an OpenAI-compatible gateway with virtual keys and spend tracking in front of `llama-server`. **No homelab service depends on it yet**: Open WebUI and Paperless-ngx still call `llama-server` directly.

## Overview

* **Container / Image**: `litellm`, `ghcr.io/berriai/litellm:${LITELLM_VERSION:-v1.116.0}` (pinned; review security advisories before changing it)
* **API**: `https://llm.spencer.lan/v1` (LAN) or `http://litellm:4000/v1` (`ai` network)
* **Admin UI**: `https://llm.spencer.lan/ui` (sign in with a named account; the master key cannot be used here because `disable_env_credential_login: true`)
* **Networks**: `net1` (Traefik), `ai` (`llama-server`, `firecrawl`, `memd`), `db` (`pgvector`)
* **Access**: `lan-only@file` IP allowlist plus LiteLLM Bearer keys. No Authentik ForwardAuth, no public route and no host port.

## Models

Defined in [`litellm/config.yaml`](../litellm/config.yaml), which must match the presets in [`llama/presets.ini`](../llama/presets.ini):

| Model | Backend |
|---|---|
| `qwen3.6-35b-a3b` | `http://llama-server:8080/v1` |
| `qwen3-coder-30b-a3b` | `http://llama-server:8080/v1` |

> [!WARNING]
> `llama-server` keeps one model loaded (`--models-max 1`), so requesting the other model swaps it out for every client, including Open WebUI and Paperless-ngx. Do not enable `background_health_checks` or poll `/health`: both send real completions to each model. Use `/health/readiness`.

Models are managed in the config file (`store_model_in_db: false`). Prompt and response text is not stored in spend logs (`store_prompts_in_spend_logs: false`).

## Web Search

The `firecrawl-search` tool (`search_tools` in [`litellm/config.yaml`](../litellm/config.yaml)) sends searches to the self-hosted [Firecrawl](firecrawl.md) stack:

```bash
curl -k https://llm.spencer.lan/v1/search/firecrawl-search \
  -H "Authorization: Bearer $LITELLM_API_KEY" -H 'Content-Type: application/json' \
  -d '{"query": "traefik docs", "max_results": 3}'
```

* Keep `api_base: http://firecrawl:3002/v2` set. Without it, LiteLLM calls the Firecrawl cloud API.
* Each result's `snippet` holds the scraped page as markdown by default, so responses can be long. Limit them with `max_results`.
* Every key can use the tool unless its `object_permission.search_tools` list restricts it.
* This endpoint is for direct API calls. Models do not use it during chat; for that, use the Firecrawl MCP server below.

## Web Search in Chat (Firecrawl MCP)

[`firecrawl-mcp`](firecrawl.md#mcp-server-firecrawl-mcp) is registered in `mcp_servers` as `firecrawl`, limited to `firecrawl_search` and `firecrawl_scrape`. Models can call both tools during a chat.

* **Chat page** (`/ui/chat`): select `firecrawl` as an MCP server for the conversation. Without it, the model answers from training data only.
* **API clients**: add this to the `tools` of a `/v1/responses` request:

  ```json
  {"type": "mcp", "server_label": "firecrawl", "server_url": "litellm_proxy/mcp/firecrawl", "require_approval": "never"}
  ```

* **MCP clients**: connect to `https://llm.spencer.lan/firecrawl/mcp` with a LiteLLM key.
* **Access**: proxy admins can use it. Other keys need a grant, either `"object_permission": {"mcp_servers": ["firecrawl"]}` on the key or an access group containing the server attached to the key (`"access_group_ids": ["<id>"]`). `Team1`'s group includes `firecrawl` and `memd`, but team membership alone is not enough: `require_key_mcp_access_defined` stops keys from inheriting team MCP access, so attach the group to each key.
* **Response size**: search returns short excerpts, but a scraped page is returned in full and can use much of the 65,536-token context.

## Context Vault Memory (MCP)

LiteLLM's MCP gateway exposes [Context Vault (`memd`)](context-vault.md) at `https://llm.spencer.lan/memd/mcp` (`mcp_servers` in [`litellm/config.yaml`](../litellm/config.yaml)). Clients use a LiteLLM key and never see the `memd` token.

Keys have no MCP access by default (`require_key_mcp_access_defined: true`). Grant `memd` when creating a key:

```bash
curl -k https://llm.spencer.lan/key/generate \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" -H 'Content-Type: application/json' \
  -d '{"key_alias": "my-client", "models": ["qwen3-coder-30b-a3b"], "object_permission": {"mcp_servers": ["memd"]}}'
```

Then point an MCP client at it:

```json
{
  "mcpServers": {
    "memd": {
      "url": "https://llm.spencer.lan/memd/mcp",
      "headers": { "Authorization": "Bearer <litellm key>" }
    }
  }
}
```

* **Tools**: `memd_search`, `memd_get`, `memd_neighbors`, `memd_list`, `memd_save`, `memd_update`, `memd_forget`, `memd_doc_search`, `memd_doc_get`, `memd_doc_list`. Names are listed with a `memd-` prefix (`memd-memd_search`). Other tools, including ingestion, require connecting to `memd` directly.
* **Shared identity**: LiteLLM uses the `memd` admin token, so every granted key reads and edits the same memories. Keep `allowed_tools` an explicit list so that new `memd` tools are not exposed by an upgrade.
* **Logging**: LiteLLM records tool arguments, including search queries and the text of saved memories, in `LiteLLM_SpendLogs` metadata. `store_prompts_in_spend_logs: false` does not prevent this. Tool results are not stored.
* **Not automatic**: models do not recall memories during chat unless the client uses the MCP tools.

## Tracing (Lens)

LiteLLM sends a record of each request to [Lens](lens.md) (`LITELLM_LENS_*` and `LENS_GATEWAY_SECRET` in [`docker-compose.yaml`](../docker-compose.yaml)). Keep `callback_settings.lens.turn_off_message_logging: true`, which leaves out prompt and response text.

## Environment

| Variable | Purpose |
|---|---|
| `LITELLM_MASTER_KEY` | Admin API key (not accepted for UI sign-in) |
| `LITELLM_SALT_KEY` | Encrypts credentials stored in the database. Do not change it after storing any; back it up with `.env` |
| `FIRECRAWL_API_KEY` | Required by LiteLLM's Firecrawl provider; the local Firecrawl does not check it (default `homelab-local`) |
| `MEMD_API_TOKEN` | `memd` Bearer token; must match `memd/secrets/api_token` |
| `LITELLM_POSTGRES_DB` / `_USER` / `_PASSWORD` | Dedicated `litellm` database and role on `pgvector` |

## Operations

```bash
# Apply config.yaml changes
docker compose restart litellm

# Upgrade: set LITELLM_VERSION in .env, then
docker compose pull litellm && docker compose up -d --no-deps litellm

# Health
curl -k https://llm.spencer.lan/health/readiness

# Create a client key instead of sharing the master key
curl -k https://llm.spencer.lan/key/generate \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" -H 'Content-Type: application/json' \
  -d '{"key_alias": "my-client", "models": ["qwen3-coder-30b-a3b"]}'
```

### Recover Admin UI access

Use the master key to set a temporary password, which must be changed at the next sign-in. Find the `user_id` with `GET /user/list`.

```bash
curl -k https://llm.spencer.lan/user/update \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" -H 'Content-Type: application/json' \
  -d '{"user_id": "<user_id>", "password": "<temporary_password>"}'
```

The `litellm` database is included in the daily [`homelab-backup.sh`](../scripts/homelab-backup.sh) dumps, and [`pgvector-maintenance.sh`](../scripts/pgvector-maintenance.sh) prunes old spend logs.

On a rebuilt `pgvector` volume, the init script does not create this database because `LITELLM_*` is not passed to the `pgvector` container. Create the role and database manually (use `TEMPLATE template0`) or restore them from backup.

The November 2026 deployment is described in the [archived guide](archive/litellm.md). Its data was not restored.
