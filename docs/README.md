# Spencer's Homelab - Service Documentation Index

This directory contains in-depth documentation, architecture designs, configuration references, and operational guides for all services deployed in the homelab stack.

---

## 📚 Service Documentation

| Service | Category | Ports & Access | Documentation |
|---|---|---|---|
| **Traefik** | Reverse Proxy & Ingress | `:80`, `:443` (Hosts `traefik.spencer.lan`) | [Traefik Guide](traefik.md) |
| **CrowdSec** | Intrusion Detection & Traefik Bouncer | `:8080` (Internal `net1` network) | [CrowdSec Guide](crowdsec.md) |
| **Open WebUI** | Multi-Model Generative AI Chat Interface | `chat.spencer.lan`, `ai.spencer.lan` (:8080) | [Open WebUI Guide](open-webui.md) |
| **Knowledge Base Sync (`oikb`)** | Incremental Open WebUI Knowledge Base Sync Daemon & OpenAPI Tool Server | `:8080` (Internal `ai` & `monitoring` networks) | [oikb Guide](oikb.md) |
| **Open Terminal** | Sandboxed Remote Shell & Agent Substrate (OpenBao, GitHub & Gitea CLIs pre-installed) | `:8000` (Internal `ai` network) | [Open Terminal Guide](open-terminal.md) |
| **Context Vault (`memd`)** | AI Memory Server, Hybrid Search & Policy-Checked URL Fetcher (`memd`, `memd-fetch`, optional `memd-ui`) | `https://memd.spencer.lan` and `https://${MEMD_PUBLIC_DOMAIN}` (`/mcp`, `/api/rpc`), `127.0.0.1:7811`, `https://memd-ui.spencer.lan` (LAN-only, `ui` profile), `127.0.0.1:7812` | [Context Vault Guide](context-vault.md) |
| **Llama.cpp Server** | Hybrid MoE LLM Engine (--n-cpu-moe GPU + RAM) | `:8080` (Internal `ai` network) | [Llama.cpp Guide](llama-cpp.md) |
| **Llama.cpp Embed** | Zero-VRAM Text Embeddings (CPU AVX-512) | `:8081` (Internal `ai` network) | [Llama.cpp Guide](llama-cpp.md#mounted-volumes--models) |
| **LiteLLM** | OpenAI-compatible LLM gateway for `llama-server` (virtual keys, spend tracking, Firecrawl web search, `memd` & `firecrawl` MCP gateway; intended for n8n AI steps) | `https://llm.spencer.lan` (:4000, LAN-only) | [LiteLLM Guide](litellm.md) |
| **LiteLLM Lens** | Request and agent tracing for the LiteLLM gateway (no prompt text, 14-day retention), backed by `lens-clickhouse` | `https://lens.spencer.lan` (:4318, LAN-only) | [Lens Guide](lens.md) |
| **n8n** | Workflow automation, with workflow code isolated in `n8n-runners` and Assistant code in the `n8n-sandbox` VM | `https://n8n.spencer.lan` (:5678, LAN-only) | [n8n Guide](n8n.md) |
| **Knowledge Search** | Vector & Full-Text Knowledge Chunk Retrieval Substrate | `knowledge.spencer.lan`, `rag.spencer.lan` (:8000) | [Knowledge Search Guide](knowledge-search.md) |
| **pgvector** | Unified Vector & Relational Database | `:5432` (Internal `db` network) | [pgvector Guide](pgvector.md) |
| **Firecrawl Stack** | Web Scraper, Crawler & Search | `:3002` (Internal `ai` & `redis` networks) | [Firecrawl Guide](firecrawl.md) |
| **SearXNG** | Metasearch Engine | `:8080` (Internal `ai` & `redis` networks) | [SearXNG Guide](searxng.md) |
| **Valkey** | In-Memory Cache & Rate Limiter | `:6379` (Internal `redis` network) | [Valkey Guide](valkey.md) |
| **Authentik** | Centralized IAM, SSO, OIDC & Outposts | `sso.spencer.lan`, `login.spencer.lan` (:9000) | [Authentik Guide](authentik.md) |
| **Dozzle** | Real-Time Container Log Viewer & Streamer | `logs.spencer.lan`, `dozzle.spencer.lan` (:8080) | [Dozzle Guide](dozzle.md) |
| **ntfy** | Push Notification Gateway & System Alerts | `push.spencer.lan`, `ntfy.spencer.lan`, `:80` | [ntfy Guide](ntfy.md) |
| **OpenBao** | Secrets & Encryption Management Service | `vault.spencer.lan`, `openbao.spencer.lan` (:8200) | [OpenBao Guide](openbao.md) |
| **Gitea** | Self-Hosted Git Platform & Issue Tracker | `git.spencer.lan`, `gitea.spencer.lan`, `:2222` (SSH) | [Gitea Guide](gitea.md) |
| **Paperless-ngx** | Document Management, OCR, AI & Hardware Scanner Ingestion | `paperless.spencer.lan`, `docs.spencer.lan` (:8000), `${PAPERLESS_PUBLIC_DOMAIN}`, `brscan-skey` | [Paperless Guide](paperless.md) |
| **OtterWiki** | Multi-instance Git-backed Markdown wikis (`otterwiki-vfw`) with native authentication | `vfw.wiki.spencer.lan`, `${OTTERWIKI_VFW_PUBLIC_DOMAIN}` (:80) | [OtterWiki Guide](otterwiki.md) |
| **Homepage** | Unified Homelab Dashboard & Service Directory | `home.spencer.lan`, `homepage.spencer.lan` (:3000) | [Homepage Guide](homepage.md) |
| **Glances** | Hardware Telemetry & GPU Performance Monitor | `glances.spencer.lan`, `stats.spencer.lan` (:61208) | [Glances Guide](glances.md) |
| **Prometheus & Grafana** | Historical Metrics TSDB, GPU/Host Exporters & Unified Dashboards | `grafana.spencer.lan`, `metrics.spencer.lan` (:3000), internal `:9090` | [Monitoring Guide](monitoring.md) |
| **Backup & Recovery** | Automated Daily Backups, Synology NAS Replication & Restore Runbook | Host cron `02:00`, `/mnt/nas-backups/homelab-backups` | [Backup & Restore Runbook](backup-restore.md) |
| *Retired Services* | *Archived Services Stack* | *Retired (ollama, momoe, omniroute, hindsight, memlord, hermes, legacy chat, database, agent vault, infisical)* | [Ollama](archive/ollama.md), [MoMoE](archive/momoe.md), [LiteLLM (2026)](archive/litellm.md), [OmniRoute](archive/omniroute.md), [Hindsight](archive/hindsight.md), [Memlord](archive/memlord.md), [Hermes Agent](archive/hermes.md), [Hermes Sandbox](archive/hermes-terminal-image/README.md), [Legacy Stack](archive/open-webui-legacy-stack.md), [Agent Vault](archive/agent-vault.md), [Infisical](archive/infisical.md) |

---

## 🌐 Network Topologies

1. **`net1`**: Traefik edge network connecting reverse proxy to exposed web services (Open WebUI, Knowledge Search, Authentik Server, Dozzle, ntfy, OpenBao, Gitea, Paperless-ngx, OtterWiki, Homepage, Glances, Grafana, LiteLLM, Lens, n8n, Traefik API).
2. **`traefik-memd`**: Dedicated bridge network shared exclusively by `traefik`, `memd` and `memd-ui` so `memd` does not share `net1` with header-trusting dashboards (`dozzle`, `grafana`).
2. **`ai`**: Private high-speed network for inter-service communication (Open WebUI, `oikb`, Open Terminal, Knowledge Search, `memd` (`memd-internal`), optional `memd-ui`, LiteLLM, llama-server, llama-embed, llama-embed-minilm, OpenBao, SearXNG, Firecrawl, `firecrawl-mcp`, ntfy, Gitea, Paperless-ngx, Homepage, Glances, n8n).
3. **`db`**: Isolated database network hosting PostgreSQL instances (`pgvector`). Any service needing vector or relational database access connects to `db` (Open WebUI, Knowledge Search, Authentik, Gitea, Paperless-ngx, `memd`, LiteLLM, n8n).
4. **`redis`**: Dedicated caching network shared between Valkey, SearXNG, Firecrawl, Authentik (sessions and task queue), Gitea (cache, session, and queue), and Paperless-ngx (Celery broker & cache).
5. **`paperless-internal`**: Isolated bridge network for Paperless conversion backends (`gotenberg:3000`, `tika:9998`).
6. **`memd-fetch-net`**: Isolated internal bridge network separating `memd` from `memd-fetch` (`memd-fetch-internal:8080`).
7. **`memd-egress`**: Dedicated outbound bridge network for `memd-fetch` so URL fetching does not share `net1` with control-plane services.
8. **`lens-storage`**: Isolated internal bridge network between `lens` and `lens-clickhouse`.
9. **`n8n-runners`**: Isolated internal bridge network between `n8n` and `n8n-runners`, which executes workflow code without access to the internet or other services.
10. **`n8n-sandbox`**: Bridge network between `n8n` and the Assistant's sandbox VM, which reaches the public internet but is blocked from private addresses.
11. **Host Networking**: Utilized by `brscan-skey` (`network_mode: host`) to receive physical Brother scanner UDP button push events (port 54925) and SNMP device communication across the LAN.
