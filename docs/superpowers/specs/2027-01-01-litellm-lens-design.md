# LiteLLM Lens: design

Status: approved 2027-01-01

**Intent:** see what agents and models do through the LiteLLM gateway (timing, tokens, cost, errors).

**Goals**
- Lens 0.15.0 and its ClickHouse run from the main `docker-compose.yaml` with pinned images.
- UI at `https://lens.spencer.lan` (LAN-only, Lens's own login) and in the LiteLLM sidebar.
- Traces are kept for 14 days.

**Non-goals:** rerouting Open WebUI or Paperless-ngx through LiteLLM; backing up traces.

**Anti-goals**
- Storing prompt or response text. Capture is turned off in `litellm/config.yaml`.
- Automatic analysis, which could force `llama-server` model swaps.

**Constraints**
- ClickHouse sits on its own internal network. Neither service publishes a host port.
- Secrets live in `.env`, with placeholders in `.env.example`.
- Keep upstream hardening: read-only filesystem, dropped capabilities, memory limits (2 GB Lens, 4 GB ClickHouse).
- `lens.spencer.lan` needs a DNS record, added by the owner.

**Approaches**
1. Services in the main compose file (chosen): same workflow, secrets and docs as everything else; upgrades are manual.
2. Official release bundle: easy upgrades, but a separate stack with its own `.env` and a localhost-only port.
3. Reusing `pgvector`: not possible, Lens requires ClickHouse.

**Done when:** a test request through LiteLLM appears in Lens without its text, and the docs are updated.
