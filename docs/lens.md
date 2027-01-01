# LiteLLM Lens - Request & Agent Tracing

Lens records what passes through the [LiteLLM gateway](litellm.md): model, timing, tokens, cost, and errors for each request and MCP tool call. It does not see Open WebUI or Paperless-ngx, which call `llama-server` directly.

## Overview

* **Containers**: `lens` (`ghcr.io/berriai/lens:0.15.0`) and `lens-clickhouse` (ClickHouse 26.9), both pinned by digest
* **UI**: the **Lens** page in the LiteLLM dashboard, or `https://lens.spencer.lan/ui/` (sign in with LiteLLM, or with `LENS_ADMIN_TOKEN`)
* **Networks**: `net1` (Traefik, LiteLLM) and `lens-storage` (internal, Lens to ClickHouse only). No host ports.
* **Access**: `lan-only@file` plus the Lens login. No Authentik ForwardAuth.
* **Limits**: 2 GB RAM for Lens, 4 GB for ClickHouse; no GPU
* **Retention**: 14 days (`AGENT_TRACING_RETENTION_DAYS`)
* **Storage**: `./lens/clickhouse` (not in Git and not in the nightly backup)

## Prompt text is not stored

`callback_settings.lens.turn_off_message_logging: true` in [`litellm/config.yaml`](../litellm/config.yaml) keeps prompts, responses, tool arguments, and error text out of the records LiteLLM sends. It also locks the switch in the Lens UI.

> [!WARNING]
> This does not cover traces that an agent uploads itself to `/v1/traces` (for example, the Claude Code or Codex Lens plugins). Lens stores their text as sent, including through the gateway. Turn off content capture in the agent before connecting it.

## Analysis is off

Lens can run daily analyses on gateway models, which could force `llama-server` model swaps. To prevent this, `LENS_GATEWAY_API_KEY` defaults to the unusable value `analysis-disabled`.

* **Settings > Model gateway** therefore shows an HTTP 401 error, and the `lens` log warns that it has no gateway models. Both are expected.
* Do not remove `LENS_GATEWAY_API_BASE` or `LENS_GATEWAY_API_KEY` from [`docker-compose.yaml`](../docker-compose.yaml). Without them, LiteLLM creates a key to all models for Lens the first time an admin opens it.
* To enable analysis, set `LENS_GATEWAY_API_KEY` in `.env` to a LiteLLM key limited to one model, then run `docker compose up -d --no-deps lens`.

## Collection default

LiteLLM sends nothing until a collection default is saved. It is set to `everyone` and stored in the `litellm` database, not in a config file. If that database is rebuilt, set it again:

```bash
curl -k -X PUT https://llm.spencer.lan/lens/collection \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" -H 'Content-Type: application/json' \
  -d '{"mode": "everyone"}'
```

Use `paused` to stop collection.

## Environment

| Variable | Purpose |
|---|---|
| `LENS_ADMIN_TOKEN` | Administrator sign-in at `lens.spencer.lan` |
| `LENS_CLICKHOUSE_PASSWORD` | Lens to ClickHouse |
| `LITELLM_LENS_SERVICE_TOKEN` | LiteLLM to Lens; used by both services |
| `LENS_GATEWAY_SECRET` | Signs the user identity LiteLLM passes to Lens; used by both services |
| `LENS_GATEWAY_API_KEY` | Optional; enables analysis (see above) |

## Operations

```bash
# Health
curl -k https://lens.spencer.lan/health/ready

# Gateway connection: expect connected, storage_ready and credentials_ready to be true
curl -k https://llm.spencer.lan/lens/service -H "Authorization: Bearer $LITELLM_MASTER_KEY"

# Confirm text capture is locked off: expect message_content false, content_locked true
curl -k https://llm.spencer.lan/lens/collection -H "Authorization: Bearer $LITELLM_MASTER_KEY"
```

`lens.spencer.lan` resolves through a `dnsmasq` entry on the OpenWrt router (`dhcp` config), like the other `.spencer.lan` names.

If Lens is down, model requests continue and trace records may be lost.

To upgrade, change the image tag and digest in [`docker-compose.yaml`](../docker-compose.yaml), compare the release's `compose.yaml` and `keeper.xml` with [`lens/config/`](../lens/config/), and recreate both containers. Read the [upgrade guide](https://docs.litellm.ai/docs/proxy/lens/deployment/upgrades) first.
