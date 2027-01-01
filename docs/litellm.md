# LiteLLM Proxy - LLM Gateway

LiteLLM provides an OpenAI-compatible gateway with virtual keys and spend tracking in front of `llama-server`. **No homelab service depends on it yet**: Open WebUI and Paperless-ngx still call `llama-server` directly.

## Overview

* **Container / Image**: `litellm`, `ghcr.io/berriai/litellm:${LITELLM_VERSION:-v1.116.0}` (pinned; review security advisories before changing it)
* **API**: `https://llm.spencer.lan/v1` (LAN) or `http://litellm:4000/v1` (`ai` network)
* **Admin UI**: `https://llm.spencer.lan/ui` (sign in with a named account; the master key cannot be used here because `disable_env_credential_login: true`)
* **Networks**: `net1` (Traefik), `ai` (`llama-server`, `firecrawl`), `db` (`pgvector`)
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
* This is search only: LiteLLM has no Firecrawl scrape or crawl provider, and models do not search automatically during chat.

## Environment

| Variable | Purpose |
|---|---|
| `LITELLM_MASTER_KEY` | Admin API key (not accepted for UI sign-in) |
| `LITELLM_SALT_KEY` | Encrypts credentials stored in the database. Do not change it after storing any; back it up with `.env` |
| `FIRECRAWL_API_KEY` | Required by LiteLLM's Firecrawl provider; the local Firecrawl does not check it (default `homelab-local`) |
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
