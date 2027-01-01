# LiteLLM Lens Implementation Plan

**Goal:** Run Lens 0.15.0 beside the LiteLLM gateway, without storing prompt text.

**Architecture:** `lens` (on `net1` and `lens-storage`) and `lens-clickhouse` (on the internal `lens-storage` network only). LiteLLM reaches Lens at `http://lens:4318`; browsers use `https://lens.spencer.lan`.

**Spec:** [`../specs/2027-01-01-litellm-lens-design.md`](../specs/2027-01-01-litellm-lens-design.md)

## Global constraints

- Pin images by digest. No host ports. Secrets only in `.env`.
- `callback_settings.lens.turn_off_message_logging: true` locks text capture off.
- `LENS_GATEWAY_API_KEY` defaults to the unusable value `analysis-disabled`. Because Lens then counts as configured, LiteLLM does not auto-create an all-models key.
- Changes stay uncommitted until the owner asks.

## Task 1: Lens and ClickHouse

- [x] Add `lens/config/{keeper,logging}.xml` from the release; ignore `lens/clickhouse/`
- [x] Generate secrets in `.env`; add placeholders to `.env.example`
- [x] Add both services and the `lens-storage` network; `docker compose config -q` passes
- [x] Start them; `/health/ready` returns 200 through Traefik

## Task 2: Gateway connection

- [x] Add the four Lens variables and the capture setting to LiteLLM; recreate only `litellm`; save the collection default (`PUT /lens/collection`, `everyone`), without which nothing is sent
- [x] `GET /lens/service` reports `connected: true` and `storage_ready: true`

## Task 3: Verify

- [x] A chat request containing a unique marker is recorded in ClickHouse, and the marker is absent from every table
- [x] The same check for an OTLP trace sent through the gateway. Result: text is kept. The setting covers only records LiteLLM creates; documented in `docs/lens.md`
- [x] No `lens-models-*` key exists, and Lens lists 0 analysis models

## Task 4: Documentation

- [x] `docs/lens.md`, `docs/litellm.md`, `docs/README.md`, `README.md`, `AGENTS.md`, `CHANGELOG.md`, Homepage tile
