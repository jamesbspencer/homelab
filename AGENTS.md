# Agent Guidelines for Spencer's Homelab Workspace

This file defines guidelines, rules, and architecture constraints that AI agents must follow when operating in the `/data/homelab` workspace.

---

## 🔍 System Context & Architecture

- **Services**:
  - **Traefik Reverse Proxy**: Single entry point for all HTTP/HTTPS traffic to the homelab (`traefik.spencer.lan`).
  - **Llama.cpp Server (`llama-server`)**: Multi-model Hybrid Mixture-of-Experts (MoE) router engine combining RTX 3060 12GB VRAM and host RAM/AVX-512 via `--n-cpu-moe` on internal port `8080` (supporting `qwen3.6-35b-a3b` and `qwen3-coder-30b-a3b` with dynamic on-demand presets).
  - **Llama.cpp Embeddings (`llama-embed`)**: Dedicated zero-VRAM text vector embedding runtime on internal port `8081` running `nomic-embed-text` with CPU AVX-512 acceleration.
  - **LiteLLM**: OpenAI-compatible LLM gateway (`ghcr.io/berriai/litellm`, pinned) on internal port `4000` (`llm.spencer.lan`), LAN-only via `lan-only@file` with Bearer keys (no Authentik ForwardAuth), routing to `llama-server` with a `litellm` database on `pgvector`, and exposing web search through the local Firecrawl (`/v1/search/firecrawl-search`) and a subset of `memd` MCP tools (`/memd/mcp`, only for keys granted `memd`; keep `require_key_mcp_access_defined: true`). n8n uses it for AI steps. Never enable its background health checks or poll `/health`, which would force `llama-server` model swaps.
  - **LiteLLM Lens (`lens`, `lens-clickhouse`)**: Request and agent tracing for LiteLLM on internal port `4318` (`lens.spencer.lan`, LAN-only via `lan-only@file`, own login, no Authentik ForwardAuth), stored in ClickHouse with 14-day retention. Keep `callback_settings.lens.turn_off_message_logging: true` (no prompt text) and keep `LENS_GATEWAY_API_BASE` / `LENS_GATEWAY_API_KEY` set: removing them lets LiteLLM give Lens an all-models key, whose analyses would force `llama-server` model swaps.
  - **n8n (`n8n`, `n8n-runners`)**: Workflow automation (`n8nio/n8n`, pinned by `N8N_VERSION`, which both images share) on internal port `5678` (`n8n.spencer.lan`, LAN-only via `lan-only@file`, own login, no Authentik ForwardAuth; `/metrics` is not routed), with an `n8n` database on `pgvector` and 14-day execution history. Never change `N8N_ENCRYPTION_KEY`. Workflow code runs in `n8n-runners`, which must stay only on the internal `n8n-runners` network. AI steps use LiteLLM with the `n8n` key, limited to `qwen3.6-35b-a3b`. The n8n Assistant runs code in `n8n-sandbox`, an unprivileged container holding a KVM virtual machine; never run its privileged runner directly on the host, and keep `n8n-sandbox` off every network except its own.
  - **Open WebUI**: Multi-model generative AI chat interface and conversational memory client on internal port `8080` (`chat.spencer.lan`, `ai.spencer.lan`) connected directly to `llama-server` and `llama-embed` (plus optional free cloud LLM connections), with unified pgvector database and Fernet (AES-128) valve encryption at rest.
  - **Knowledge Base Sync (`oikb`)**: Internal incremental SHA-256 Knowledge Base sync daemon and OpenAPI Tool Server on port `8080` (`ai` and `monitoring` networks) keeping Open WebUI Knowledge Bases synchronized with Gitea repositories (`vfw-docs` and `homelab-docs`), reporting errors to `ntfy` and metrics to Prometheus.
  - **Open Terminal**: Sandboxed remote shell and agent execution substrate for Open WebUI on internal port `8000` with persistent `/home/user` workspace, bearer token security, and pre-installed tools: OpenBao (`bao`, `openbao`, `vault`), GitHub CLI (`gh`), Gitea CLI (`gt`, `tea`, `gitea-cli`), SSH automation (`sshpass`, `expect`), and PDF tools (`poppler-utils`, `qpdf`, `ghostscript`, `pdfplumber`, `pymupdf`, `reportlab`, `pypdf`, `weasyprint`).
  - **Context Vault (`memd`)**: Self-hosted AI memory server (`ghcr.io/jamesbspencer/memd:v0.2.1`, `memd-fetch:v0.2.1`, and optional `ui`-profile `memd-ui:v0.2.1`) providing MCP Streamable HTTP (`/mcp`), JSON-RPC (`/api/rpc`), zero-VRAM offline CPU embeddings (`BAAI/bge-small-en-v1.5`), and SSRF-guarded URL/local-doc ingestion backed by the `memd` database on `pgvector`. Exposed over LAN HTTPS at `https://memd.spencer.lan` (`/mcp`, `/api/rpc` only; isolated `traefik-memd` net, `lan-only@file` IP allowlist, `memd-ratelimit@file`, Bearer auth, no Authentik ForwardAuth) and publicly at `https://${MEMD_PUBLIC_DOMAIN}` (same two paths only, Let's Encrypt, `memd-public-ratelimit@file`, entrypoint geoblock and CrowdSec, Bearer auth), bound to `127.0.0.1:7811` (and `127.0.0.1:7812` for `memd-ui`, which accepts only loopback `Host`/`Origin`; its LAN-only route `https://memd-ui.spencer.lan` rewrites both in Traefik and forwards RPC only when `Origin` is the UI itself; never give it a public route), and aliased as `memd-internal` on the `ai` network with `MEMD_EXTRA_ALLOWED_HOSTS=memd-internal:7811,memd.spencer.lan,memd.spencer.lan:443` plus the public domain.
  - **Knowledge Search**: Dedicated vector and full-text knowledge retrieval substrate and web UI on internal port `8000` (`knowledge.spencer.lan`, `rag.spencer.lan`) protected by Authentik ForwardAuth, providing hybrid RRF search, chunk inspection, and nearest-neighbor vector exploration across pgvector knowledge partitions.
  - **Firecrawl Stack**: Web scraping, crawling, and search cluster (`firecrawl`, `rabbitmq`, `nuq-postgres`, `playwright-service`) on internal port `3002`, plus `firecrawl-mcp` (pinned, internal port `3000`, `ai` network only, no client auth, so never expose it), which gives LiteLLM (`/firecrawl/mcp`, only for admins and keys granted `firecrawl`) and Open WebUI (`server:mcp:firecrawl`, all workspace models) `firecrawl_search` and `firecrawl_scrape`.
  - **SearXNG**: Privacy-respecting metasearch engine providing JSON search endpoints on internal port `8080`.
  - **Valkey**: High-performance in-memory key-value cache and rate limiter on internal port `6379`.
  - **CrowdSec & Traefik Bouncer**: Intrusion detection and prevention engine parsing Traefik access logs with in-memory stream mode enforcement via the Traefik bouncer plugin.
  - **Authentik**: Centralized identity provider, single sign-on (SSO), OIDC/SAML provider, and visual flow engine (`sso.spencer.lan`, `login.spencer.lan`) protecting internal dashboards via Traefik ForwardAuth Outpost.
  - **Dozzle**: Lightweight real-time container log viewer and streaming server (`logs.spencer.lan`, `dozzle.spencer.lan`) protected by Authentik ForwardAuth.
  - **ntfy**: Lightweight push notification gateway and alert broker on internal port `80` (`push.spencer.lan`, `ntfy.spencer.lan`) with dual-router Authentik ForwardAuth for Web UI and direct API/mobile bypass.
  - **OpenBao**: Open-source identity-based secrets and encryption management server on internal port `8200` (`vault.spencer.lan`, `openbao.spencer.lan`) with Raft transactional storage.
  - **Gitea**: Self-hosted lightweight Git platform and repository manager on internal port `3000` (`git.spencer.lan`, `gitea.spencer.lan`) with Git SSH on port `2222` and Authentik OIDC integration.
  - **Paperless-ngx**: Document management, OCR, and archival system with native AI on internal port `8000` (`paperless.spencer.lan`, `docs.spencer.lan`) backed by `gotenberg` (:3000), `tika` (:9998), dedicated GGUF embedding engine `llama-embed-minilm` (:8082, `all-MiniLM-L6-v2`), `llama-server` (:8080) for MoE metadata suggestions, and ntfy alerts.
  - **OtterWiki (`otterwiki-vfw`)**: Multi-instance Git-backed Markdown wiki (`redimp/otterwiki:2`, `otterwiki-<slug>` pattern) on internal port `80` (`vfw.wiki.spencer.lan`, `${OTTERWIKI_VFW_PUBLIC_DOMAIN}`) using native OtterWiki authentication (no Authentik ForwardAuth; `READ_ACCESS`/`WRITE_ACCESS`/`ATTACHMENT_ACCESS = 'REGISTERED'`), synced over SSH to Gitea (`jspencer/vfw`) via a dedicated deploy key (`GIT_REMOTE_PULL_*` / `GIT_REMOTE_PUSH_*`); state in `./otterwiki/<slug>/data`.
  - **Brother Scanner Ingestion (`brscan-skey`)**: Dedicated scan-key listener (`devzwf/brscan-skey:latest`) running in host network mode to receive physical "Scan to PC" button triggers over UDP port 54925 from Brother multifunction printers (e.g. `DCP-L2550DW`) and output scans directly to `./paperless/consume` for automated Paperless ingestion.
  - **Homepage**: Centralized homelab dashboard, service status monitor, and launch directory on internal port `3000` (`home.spencer.lan`, `homepage.spencer.lan`) protected by Authentik ForwardAuth.
  - **Glances**: Hardware telemetry, system performance, and NVIDIA GPU monitor on internal port `61208` (`glances.spencer.lan`, `stats.spencer.lan`) protected by Authentik ForwardAuth and feeding real-time GPU metrics into Homepage over the internal `ai` network.
  - **Observability Stack (`prometheus`, `grafana`, `node-exporter`, `nvidia-gpu-exporter`)**: Historical metrics collection (`30d` / `2GB` TSDB) scraping host resources, RTX 3060 GPU telemetry, Traefik, CrowdSec, `oikb`, and n8n, visualized in Grafana (`grafana.spencer.lan`, `metrics.spencer.lan`) behind Authentik ForwardAuth on the dedicated `monitoring` network.
  - **PostgreSQL Database (`pgvector`)**: Unified relational and vector database container configured on the isolated `db` network for Open WebUI (relational and dedicated `openwebui_knowledge` vector store), Knowledge Search, Authentik, Gitea, Paperless-ngx, Context Vault (`memd`), LiteLLM, and n8n.
- **Domain Suffix**: All services in this homelab are routed under the local `.spencer.lan` domain (e.g., `traefik.spencer.lan`, `sso.spencer.lan`, `login.spencer.lan`, `chat.spencer.lan`, `ai.spencer.lan`, `llm.spencer.lan`, `lens.spencer.lan`, `n8n.spencer.lan`, `memd.spencer.lan`, `memd-ui.spencer.lan`, `knowledge.spencer.lan`, `rag.spencer.lan`, `logs.spencer.lan`, `dozzle.spencer.lan`, `push.spencer.lan`, `ntfy.spencer.lan`, `vault.spencer.lan`, `openbao.spencer.lan`, `git.spencer.lan`, `gitea.spencer.lan`, `vfw.wiki.spencer.lan`, `paperless.spencer.lan`, `docs.spencer.lan`, `home.spencer.lan`, `homepage.spencer.lan`, `glances.spencer.lan`, `stats.spencer.lan`, `grafana.spencer.lan`, `metrics.spencer.lan`).
- **Networking**:
  - The Traefik container and proxied services requiring external web access (Open WebUI, Knowledge Search, Authentik Server, Dozzle, ntfy, OpenBao, Gitea, Paperless-ngx, OtterWiki, Homepage, Glances, Grafana, LiteLLM, Lens, n8n, `memd` API paths) as well as the CrowdSec Local API engine must belong to the bridge network named `net1`.
  - Internal AI communication (between Open WebUI, `oikb`, Open Terminal, Knowledge Search, `memd`, LiteLLM, llama-server, llama-embed, llama-embed-minilm, OpenBao, SearXNG, Firecrawl, `firecrawl-mcp`, ntfy, Gitea, Paperless-ngx, Homepage, Glances, n8n) occurs on the isolated bridge network named `ai`.
  - Database services (`pgvector`) are isolated on the dedicated bridge network named `db` and must **not** expose ports to the host or attach to the `ai` network. Any service needing database access must connect to the `db` network (Open WebUI, Knowledge Search, Authentik, Gitea, Paperless-ngx, `memd`, LiteLLM, n8n).
  - Cache services (Valkey, SearXNG, Firecrawl, Authentik sessions & queue, Gitea cache & queue, Paperless-ngx Celery task queue & cache) communicate on the dedicated bridge network named `redis`.
  - Internal backend services (`oikb`, Open Terminal, llama-server, llama-embed, llama-embed-minilm, Gotenberg, Tika, Firecrawl, `firecrawl-mcp`, SearXNG, Valkey, pgvector, `memd-fetch`) should **not** expose ports to the host or Traefik unless explicitly requested. Proxied web services let Traefik handle routing via container labels. (`memd` binds its host port to `127.0.0.1:7811` and exposes only `/mcp` and `/api/rpc` via Traefik on `traefik-memd`; `memd-ui` is LAN-only at `memd-ui.spencer.lan`, with its host port on `127.0.0.1:7812`.)
  - Isolated internal/egress bridges: `paperless-internal` (`internal: true`, Paperless ↔ Gotenberg/Tika), `memd-fetch-net` (`internal: true`, `memd` ↔ `memd-fetch`), `memd-egress` (`memd-fetch` outbound fetches without sharing `net1`), `traefik-memd` (`traefik` ↔ `memd` and `memd-ui` only), `lens-storage` (`internal: true`, `lens` ↔ `lens-clickhouse`), `n8n-runners` (`internal: true`, `n8n` ↔ `n8n-runners`), `n8n-sandbox` (`n8n` ↔ sandbox VM, outbound internet only), and `monitoring` (Prometheus/Grafana/exporters).
  - Hardware integration services (`brscan-skey`) require `network_mode: host` to receive physical UDP button broadcasts (port 54925) and SNMP device registration across the LAN.
- **Documentation**: Detailed architecture, configuration, and operational guides for every service reside in [`docs/`](file:///data/homelab/docs/README.md). Always update the corresponding service guide when adding or modifying service configurations. Legacy/retired stack guides reside in [`docs/archive/`](file:///data/homelab/docs/archive/open-webui-legacy-stack.md).

---

## 🛠️ Operational Rules & Safety Guidelines

### 1. Docker Compose & Configuration Changes
- Before applying edits to [`docker-compose.yaml`](file:///data/homelab/docker-compose.yaml), verify syntax validity. You can check config validity by running:
  ```bash
  docker compose config
  ```
- **Do not** modify ports `80` and `443` binding on the Traefik container, as they are reserved for the reverse proxy entrypoints. Keep them IPv4 only (`0.0.0.0:`), and keep masquerading off in the firewalld `docker` zone: either one hides client addresses and lets internet visitors pass `lan-only` (see [`docs/traefik.md`](file:///data/homelab/docs/traefik.md)).
- **GPU Resource Pass-through**: Do not remove or alter the `nvidia` GPU resource reservations block for the `llama-server` service without explicit user instructions, as hardware acceleration is required for local MoE inference.

### 2. Traefik Configurations
- **Static vs. Dynamic Configuration**:
  - **Static Configuration** is located in [`traefik/traefik.yml`](file:///data/homelab/traefik/traefik.yml). Edits to this file **require a restart** of the Traefik container:
    ```bash
    docker compose up -d --force-recreate traefik
    ```
  - **Dynamic Configuration** is located in [`traefik/dynamic.yml`](file:///data/homelab/traefik/dynamic.yml). The File Provider is configured with `watch: true`, so edits here are **automatically applied** by Traefik without requiring a restart.
- **Service Registration**:
  - Since `exposedByDefault` is set to `false` in `traefik.yml`, any container you want to expose via Traefik **must** include the label:
    ```yaml
    labels:
      - "traefik.enable=true"
    ```

### 3. TLS Certificates & ACME
- Wildcard certificates are stored in [`traefik/certs/cert.pem`](file:///data/homelab/traefik/certs/cert.pem) and [`traefik/certs/key.pem`](file:///data/homelab/traefik/certs/key.pem).
- If you configure Let's Encrypt (ACME), the ACME storage file `acme.json` **must** have its permissions set to `600` (read/write by owner only). If you recreate or touch this file, run:
  ```bash
  chmod 600 traefik/acme.json
  ```

### 4. Code Style & Formats
- Keep YAML documents formatted with **2-space indentations**.
- Retain comments in YAML files where they describe configuration logic.

### 5. Automated Command Execution & Safety
- **Read-Only / Non-Modifying Commands**: Gemini and AI agents are explicitly permitted to automatically propose and execute read-only, non-destructive commands without pausing or asking for interactive confirmation. This includes commands such as:
  - System and container status queries (`docker ps`, `docker inspect`, `docker logs`)
  - Network and endpoint testing (`curl`, `nc`, `ping`, HTTP status checks)
  - File viewing, diffing, and searching (`git status`, `git diff`, `grep`, `cat`, `find`)
  - Diagnostic and inspection scripts that do not alter state
- **State-Changing / Destructive Commands**: Any command that creates, destroys, modifies, or restarts services (e.g., `docker compose up -d`, `docker compose down`, `rm`, `kill`, schema migrations) should align with the current implementation plan or task scope.

### 6. Information Gathering & Inspection Hierarchy
- When researching service capabilities, schemas, environment variables, or debugging issues, agents **must prioritize information sources in the following order**:
  1. **Service APIs**: Query service REST/OpenAPI endpoints, discovery metadata, and health/introspection APIs.
  2. **Local Documentation**: Check workspace architecture and service guides in [`docs/`](file:///data/homelab/docs/README.md) and configuration files.
  3. **Online Documentation & Web Search**: Consult official product and vendor documentation (e.g., Open WebUI, Authentik, Traefik docs) via web search or public docs.
  4. **Container Code as Last Resort Only**: Do **not** inspect or grep through application code inside running containers (`docker exec ...`) unless APIs and documentation have been thoroughly exhausted.

### 7. Documentation Synchronization & Root Markdown Maintenance
- **Root Markdown Files Integrity**: Whenever adding, modifying, removing, or refactoring services, configurations, or architecture in `/data/homelab`, AI agents **must** keep the root markdown files up to date with recent changes:
  - [`README.md`](file:///data/homelab/README.md): Keep the service directory table, the Mermaid architecture diagram, the repository file tree, and operational health checks aligned with active services.
  - [`CHANGELOG.md`](file:///data/homelab/CHANGELOG.md): Record date-based entries (`[YYYY-MM-DD]`) detailing added, changed, deprecated, or removed services and configurations.
  - [`TODO.md`](file:///data/homelab/TODO.md): Check off completed initiatives and register newly identified maintenance tasks or roadmap items.
  - [`AGENTS.md`](file:///data/homelab/AGENTS.md): Keep the system context, service catalog, network boundaries, and operational rules synchronized.
  - [`docs/`](file:///data/homelab/docs/README.md): Update the corresponding service guide and ensure the `docs/README.md` index reflects all deployed components.

### 8. Strict Credential, Privacy & Network Sanitization (Zero-Leak Policy)
- **Zero-Leak Guarantee**: Never commit or stage real credentials, secrets, tokens, passwords, private keys, personally identifiable usernames (PII), or sensitive internal IP addresses to version control or code files.
- **Environment Parameterization**: Always enforce environment variables (`${VAR_NAME}`) and placeholder templates in `.env.example` (`your_secret_here`, `example.com`).
- **Pre-Commit Audit**:
  - Always execute pre-commit diff inspections (`git diff`, `git status`) to verify that no sensitive keys, private data, or real secrets have leaked into tracked files.
  - Ensure `.gitignore` explicitly excludes all local secret files (`.env`, `.env.passwords`, `.bws`, keys, certs, token caches, large binary weights, and runtime databases).
- **Network & Identity Privacy**:
  - Mask or parameterize specific internal IP addresses (e.g., replace `192.168.x.x` or specific private subnets with standardized domain aliases, localhost, or environment variables).
  - Strip personal machine usernames, absolute home paths with personal identifiers, and private account credentials from public code and commits.

