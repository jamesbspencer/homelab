# Spencer's Homelab Reverse Proxy, LLM Runtime & AI Agent Stack

A production-grade, privacy-first local homelab environment orchestrating edge routing, local LLM inference, autonomous agents, metasearch, headless browser rendering, and web scraping with **Docker Compose**.

---

## 🧭 In-Depth Documentation Directory

Detailed architectural designs, configuration options, environment variables, and troubleshooting guides for each individual service are located in the [`docs/`](docs/README.md) directory:

| Service | Role | Ingress & Internal Endpoints | Detailed Guide |
|---|---|---|---|
| **Traefik** | Reverse proxy, SSL, Geoblock (US Only) & edge router | `:80`, `:443` (`https://traefik.spencer.lan`) | [Traefik Guide](docs/traefik.md) |
| **CrowdSec** | Intrusion detection & Traefik Bouncer plugin | `:8080` (Internal `net1` network) | [CrowdSec Guide](docs/crowdsec.md) |
| **Open WebUI** | Multi-model generative AI chat & memory client (Fernet valve encryption at rest) | `https://chat.spencer.lan` / `https://ai.spencer.lan` (:8080) | [Open WebUI Guide](docs/open-webui.md) |
| **Knowledge Base Sync (`oikb`)** | Incremental SHA-256 Knowledge Base sync daemon (Gitea + local docs) & OpenAPI tool server | `http://oikb:8080` (Internal `ai` & `monitoring` networks) | [oikb Guide](docs/oikb.md) |
| **Open Terminal** | Sandboxed remote shell & agent execution substrate (OpenBao, GitHub, Gitea CLIs, SSH automation & PDF tools) | `:8000` (Internal `ai` network) | [Open Terminal Guide](docs/open-terminal.md) |
| **Context Vault (`memd`)** | Persistent AI memory server, hybrid search & policy-checked URL fetcher (`memd`, `memd-fetch`, optional `memd-ui`) | `https://memd.spencer.lan` and `https://${MEMD_PUBLIC_DOMAIN}` (`/mcp`, `/api/rpc`), `127.0.0.1:7811`, `https://memd-ui.spencer.lan` (LAN-only, `ui` profile), `127.0.0.1:7812` | [Context Vault Guide](docs/context-vault.md) |
| **Llama.cpp Server** | Multi-Model Hybrid MoE Router (Qwen 3.6 35B & Qwen 3 Coder 30B, --n-cpu-moe GPU + RAM) | `:8080` (Internal `ai` network) | [Llama.cpp Guide](docs/llama-cpp.md) |
| **Llama.cpp Embed** | Zero-VRAM text embedding runtime (CPU AVX-512) | `:8081` (Internal `ai` network) | [Llama.cpp Guide](docs/llama-cpp.md#mounted-volumes--models) |
| **LiteLLM** | OpenAI-compatible LLM gateway for `llama-server` (virtual keys, spend tracking, Firecrawl web search, `memd` & `firecrawl` MCP gateway; intended for n8n AI steps) | `https://llm.spencer.lan` (:4000, LAN-only) | [LiteLLM Guide](docs/litellm.md) |
| **LiteLLM Lens** | Request and agent tracing for the LiteLLM gateway (no prompt text, 14-day retention), backed by `lens-clickhouse` | `https://lens.spencer.lan` (:4318, LAN-only) | [Lens Guide](docs/lens.md) |
| **n8n** | Workflow automation, with workflow code isolated in `n8n-runners` and Assistant code in the `n8n-sandbox` VM | `https://n8n.spencer.lan` (:5678, LAN-only) | [n8n Guide](docs/n8n.md) |
| **Knowledge Search** | Vector & full-text knowledge retrieval substrate and web UI | `https://knowledge.spencer.lan` / `https://rag.spencer.lan` (:8000) | [Knowledge Search Guide](docs/knowledge-search.md) |
| **pgvector** | Unified vector & relational DB (Open WebUI relational + knowledge, Authentik, Gitea, Paperless, `memd`) | `pgvector:5432` (Internal `db` network) | [pgvector Guide](docs/pgvector.md) |
| **Firecrawl Stack** | Web scraper, crawler, and search backend | `http://firecrawl:3002` (Internal `ai` network) | [Firecrawl Guide](docs/firecrawl.md) |
| **SearXNG** | Privacy-respecting metasearch engine | `http://searxng:8080` (Internal `ai` network) | [SearXNG Guide](docs/searxng.md) |
| **Valkey** | High-performance in-memory cache & rate limiter | `valkey:6379` (Internal `redis` network) | [Valkey Guide](docs/valkey.md) |
| **Authentik** | Centralized IAM, SSO, OIDC & Proxy Outposts | `https://sso.spencer.lan` / `https://login.spencer.lan` (:9000) | [Authentik Guide](docs/authentik.md) |
| **Dozzle** | Real-time container log viewer & streamer | `https://logs.spencer.lan` / `https://dozzle.spencer.lan` | [Dozzle Guide](docs/dozzle.md) |
| **ntfy** | Push notification gateway & system alerts | `https://push.spencer.lan` / `https://ntfy.spencer.lan` | [ntfy Guide](docs/ntfy.md) |
| **OpenBao** | Identity-based secrets & encryption management | `https://vault.spencer.lan` / `https://openbao.spencer.lan` (:8200) | [OpenBao Guide](docs/openbao.md) |
| **Gitea** | Self-hosted Git platform & issue tracker | `https://git.spencer.lan` / `https://gitea.spencer.lan`, `:2222` (SSH) | [Gitea Guide](docs/gitea.md) |
| **Paperless-ngx** | Document management, OCR, native AI & Brother scanner ingestion | `https://paperless.spencer.lan` (:8000), `${PAPERLESS_PUBLIC_DOMAIN}` | [Paperless Guide](docs/paperless.md) |
| **OtterWiki** | Multi-instance Git-backed Markdown wikis (`otterwiki-vfw`), native authentication | `https://vfw.wiki.spencer.lan`, `${OTTERWIKI_VFW_PUBLIC_DOMAIN}` (:80) | [OtterWiki Guide](docs/otterwiki.md) |
| **Homepage** | Centralized dashboard & service health monitor | `https://home.spencer.lan` / `https://homepage.spencer.lan` | [Homepage Guide](docs/homepage.md) |
| **Glances** | Hardware telemetry & NVIDIA GPU performance monitor | `https://glances.spencer.lan` / `https://stats.spencer.lan` (:61208) | [Glances Guide](docs/glances.md) |
| **Prometheus & Grafana** | Historical metrics TSDB, GPU/host exporters & dashboards | `https://grafana.spencer.lan` / `https://metrics.spencer.lan` (:3000) | [Monitoring Guide](docs/monitoring.md) |
| **Backup & Recovery** | Daily automated dumps, NAS replication & DR runbook | Host cron `02:00` | [Backup & Restore Runbook](docs/backup-restore.md) |
| *Legacy Stack* | *Archived / Retired Legacy Services* | *Reclaimed ~1.02 GB RAM* | [Legacy Stack Archive](docs/archive/open-webui-legacy-stack.md) |

---

## 🏗️ Architecture Overview

```mermaid
flowchart TB
    %% External Ingress & Security
    subgraph Edge ["🌐 Edge Ingress & Security"]
        Client([External & LAN Clients]) -->|HTTPS :443| Traefik[Traefik Reverse Proxy]
        Traefik <--> GeoPlugin[Geoblock Plugin\nUS Only & RFC1918]
        Traefik <--> BouncerPlugin[CrowdSec Bouncer\nStream Mode]
        Traefik -.->|Access Logs| CrowdSec[CrowdSec Security Engine]
        Traefik <-->|ForwardAuth| Authentik[Authentik Server\nIAM & Outpost :9000]
    end

    %% Exposed Ingress Routes (net1)
    subgraph Ingress ["🚪 Proxied Endpoints (net1)"]
        Traefik -->|sso / login| Authentik
        Traefik -->|chat / ai| OpenWebUI["Open WebUI :8080"]
        Traefik -->|knowledge / rag| KnowledgeSearchUI["Knowledge Search :8000"]
        Traefik -->|grafana / metrics| GrafanaUI["Grafana :3000"]
        Traefik -->|logs| DozzleUI["Dozzle :8080"]
        Traefik -->|push| Ntfy["ntfy :80"]
        Traefik -->|vault| OpenBaoUI["OpenBao :8200"]
        Traefik -->|git| GiteaUI["Gitea :3000"]
        Traefik -->|paperless / docs| PaperlessUI["Paperless-ngx :8000"]
        Traefik -->|"vfw.wiki"| OtterVFW["OtterWiki VFW :80"]
        Traefik -->|home| HomeUI["Homepage :3000"]
        Traefik -->|glances / stats| GlancesUI["Glances :61208"]
        Traefik -->|traefik| TraefikDash["Traefik :internal"]
        Traefik -->|"memd (/mcp, /api/rpc)"| Memd
        Traefik -->|"memd-ui (LAN-only)"| MemdUI
        Traefik -->|llm| LiteLLM
        Traefik -->|lens| Lens
        Traefik -->|n8n| N8N
    end

    %% AI Agent & Inference Layer
    subgraph AICore ["🧠 AI Agent & Inference Layer (ai)"]
        LlamaServer["llama-server Hybrid MoE\n(RTX 3060 12GB + RAM AVX-512 :8080)"]
        LlamaEmbed["llama-embed Zero-VRAM Embeddings\n(CPU nomic-embed-text :8081)"]
        OpenTerminal["Open Terminal Sandbox\n:8000 (Agent Shell & Files)"]
        OIKB["oikb Knowledge Base Sync\n:8080 (Gitea + Docs -> RAG)"]
        Memd["Context Vault (memd)\nmemd.spencer.lan / 127.0.0.1:7811"]
        MemdUI["memd-ui (profile: ui)\nmemd-ui.spencer.lan / 127.0.0.1:7812"]
        
        LiteLLM["LiteLLM Gateway :4000"]
        LiteLLM -->|/v1| LlamaServer
        Lens["LiteLLM Lens :4318\n(+ lens-clickhouse)"]
        LiteLLM -->|Request records| Lens
        N8N["n8n :5678\n(+ n8n-runners and n8n-sandbox VM, isolated)"]
        N8N -->|/v1| LiteLLM
        OpenWebUI -->|Direct Chat :8080/v1| LlamaServer
        OpenWebUI -->|Direct Embeddings :8081/v1| LlamaEmbed
        OpenWebUI -->|Remote Shell & Workspace| OpenTerminal
        OpenWebUI <-->|OpenAPI Tool & Sync API| OIKB
        OpenWebUI <-->|MCP & /api/rpc| Memd
        MemdUI -->|Read-Only RPC| Memd
        OpenWebUI -.->|Optional Free Cloud LLMs| CloudLLM[OpenRouter / Gemini / Groq / Cerebras]
    end

    %% Tools, Search & Scraping Cluster
    subgraph Tools ["🛠️ Tools, Search & Scraping Cluster"]
        SearXNG["SearXNG Metasearch\n:8080 (ai / redis)"]
        
        subgraph FirecrawlStack ["Firecrawl Scraping Cluster (:3002)"]
            Firecrawl["Firecrawl Engine"]
            FirecrawlMCP["Firecrawl MCP :3000"]
            Playwright["Playwright Service\n:3000"]
            RabbitMQ["RabbitMQ Broker\n:5672"]
            NuqPG[("NuQ-Postgres\n:5432")]
            Firecrawl --> Playwright
            Firecrawl --> RabbitMQ
            Firecrawl --> NuqPG
        end

        OpenWebUI -->|Web Search| SearXNG
        Firecrawl -->|Direct Search Backend| SearXNG
    end

    %% Data Plane & Storage
    subgraph DataPlane ["💾 Data & Caching Plane"]
        subgraph DBNet ["db Network"]
            PGVector[("pgvector Database\n(openwebui, openwebui_knowledge, authentik, gitea, paperless, memd, litellm & n8n)")]
        end
        subgraph FetchNet ["memd-fetch-net (internal) / memd-egress"]
            MemdFetch["memd-fetch :8080\n(SSRF Policy Fetcher)"]
        end
        subgraph CacheNet ["redis Network"]
            Valkey[("Valkey In-Memory Cache\n(Search Cache & Rate Limiting)")]
        end
    end

    OpenWebUI -->|Memory & Vectors| PGVector
    Memd -->|Vectors & Memories| PGVector
    LiteLLM -->|Keys & Spend| PGVector
    N8N -->|Workflows & Credentials| PGVector
    LiteLLM -->|/v2/search| Firecrawl
    LiteLLM -->|/mcp| FirecrawlMCP
    OpenWebUI -->|/mcp| FirecrawlMCP
    FirecrawlMCP --> Firecrawl
    LiteLLM -->|/mcp| Memd
    Memd -->|URL Fetch| MemdFetch
    SearXNG -->|Result Cache| Valkey
    Firecrawl -->|Rate Limiting| Valkey
```

---

## 📁 Repository Structure

```text
/data/homelab/
├── docker-compose.yaml      # Master multi-container Compose manifest
├── README.md                # Main system summary and quickstart
├── CHANGELOG.md             # Date-based record of environment changes
├── TODO.md                  # Homelab roadmap and upcoming initiatives
├── AGENTS.md                # Workspace operational guidelines for AI agents
├── .env                     # Local environment secrets and configuration
├── .env.example             # Template file with documentation of all variables
├── 0-projects/              # Architecture initiatives & research spikes (e.g. MoE)
├── crowdsec/                # CrowdSec intrusion detection configs & databases
│   ├── config/              # CrowdSec engine & log acquisition rules (acquis.d/)
│   └── data/                # SQLite event database and local intelligence store
├── docs/                    # Detailed service documentation
│   ├── README.md            # Documentation directory index
│   ├── authentik.md         # Authentik centralized IAM & SSO guide
│   ├── backup-restore.md    # Automated backup, NAS replication & DR runbook
│   ├── context-vault.md     # Context Vault (memd) AI memory server guide
│   ├── crowdsec.md          # CrowdSec security engine & Traefik bouncer guide
│   ├── dozzle.md            # Dozzle real-time container log viewer guide
│   ├── firecrawl.md         # Firecrawl architecture, queues & scraping
│   ├── gitea.md             # Gitea Git repository manager & issue tracker guide
│   ├── homepage.md          # Homepage service directory & health dashboard guide
│   ├── knowledge-search.md  # pgvector knowledge chunk search Web UI & API guide
│   ├── lens.md              # LiteLLM Lens tracing guide
│   ├── litellm.md           # LiteLLM gateway guide
│   ├── llama-cpp.md         # Llama.cpp MoE engine & zero-VRAM embeddings guide
│   ├── monitoring.md        # Prometheus, Grafana & GPU/host exporters guide
│   ├── n8n.md               # n8n workflow automation guide
│   ├── ntfy.md              # ntfy push notification gateway guide
│   ├── oikb.md              # Knowledge Base Sync (oikb) daemon & OpenAPI tool guide
│   ├── openbao.md           # OpenBao secrets & encryption management guide
│   ├── open-terminal.md     # Open Terminal agent execution sandbox guide
│   ├── open-webui.md        # Open WebUI generative chat & memory client guide
│   ├── otterwiki.md         # OtterWiki multi-instance wiki guide
│   ├── paperless.md         # Paperless-ngx document management, AI & Brother scanner guide
│   ├── pgvector.md          # Dedicated pgvector database for Open WebUI (core + knowledge), Authentik & Gitea
│   ├── searxng.md           # SearXNG configuration & JSON engine setup
│   ├── traefik.md           # Traefik reverse proxy, SSL & bouncer plugin
│   ├── valkey.md            # Valkey caching & healthcheck operations
│   └── archive/             # Archived service guides (litellm, hermes, hindsight, memlord)
├── authentik/               # Authentik configuration, media and templates
├── gitea/                   # Gitea repositories, git data and configs
├── homepage/                # Homepage service dashboard layout & configs
├── memd/                    # Context Vault (memd) policy, docs, filter & secrets
│   ├── docs/                # Read-only local documents mount (/docs:ro)
│   ├── fetch.yaml.example   # SSRF allowlist policy template
│   ├── integrations/        # Open WebUI memd_filter.py read/recall filter
│   └── secrets/             # Gitignored api_token & db_password (0400)
├── knowledge-search/        # pgvector Knowledge Search web application & API
│   ├── Dockerfile           # Python 3.12 slim application image recipe
│   ├── requirements.txt     # FastAPI, Uvicorn, asyncpg & httpx dependencies
│   ├── main.py              # Asynchronous search, RRF & vector retrieval service
│   └── static/              # Modern single-page web UI (HTML/JS/CSS)
├── lens/                    # LiteLLM Lens ClickHouse config (config/) and trace data (clickhouse/)
├── litellm/                 # LiteLLM gateway models, search & MCP config (config.yaml)
├── llama/                   # llama.cpp persistent model weights and router presets
│   ├── models/              # Downloaded GGUF weights (Qwen3.6, Qwen3 Coder, nomic-embed)
│   └── presets.ini          # Router presets defining context, offloading and GPU layers
├── momoe/                   # MoMoE hybrid MoE engine data, packs & entrypoint
│   ├── data/                # Downloaded GGUF weights, packs, configs and logs
│   └── docker-entrypoint.sh # Container startup orchestrator & CLI pass-through
├── n8n/                     # n8n runtime data (data/, gitignored) & Assistant sandbox VM (sandbox/)
├── ntfy/                    # ntfy notification cache & persistent alert store
├── nuq-postgres/            # NuQ PostgreSQL persistent crawl state database
├── oikb/                    # Open WebUI Knowledge Base Sync daemon config & history
│   ├── .oikb.yaml           # Declarative Gitea -> Open WebUI KB sync schedule
│   └── data/                # Persisted SQLite sync history (history.db, gitignored)
├── openbao/                 # OpenBao server configuration & Raft storage
│   ├── config/              # OpenBao server configuration (bao.hcl)
│   └── data/                # Persistent Raft transactional database
├── open-terminal/           # Open Terminal container configuration & workspace
│   ├── Dockerfile           # Custom image recipe embedding developer CLIs (bao, gh, gt, tea)
│   └── workspace/           # Persistent agent home directory (/home/user)
├── open-webui/              # Open WebUI runtime data, vectors and user uploads
├── otterwiki/               # OtterWiki per-instance data (otterwiki/<slug>/data, gitignored)
├── paperless/               # Paperless-ngx document storage, media, index and consume drop
│   ├── consume/             # Scan ingestion watch directory (fed by brscan-skey)
│   ├── data/                # Application database cache, index, and models
│   ├── export/              # Document exporter backup directory
│   ├── media/               # Archived PDF documents, originals and thumbnails
│   └── scripts/             # Post-consume automation scripts (ntfy alerts)
├── pgvector/                # Dedicated pgvector database data & init scripts
├── scripts/                 # Maintenance, notification & operational automation
├── searxng/                 # SearXNG configuration and cache directories
├── traefik/                 # Traefik static, dynamic, and TLS cert configurations
│   ├── certs/               # Wildcard SSL certificates (*.spencer.lan & *.wiki.spencer.lan)
│   ├── dynamic.yml          # Dynamic routers, TLS & bouncer middleware
│   ├── logs/                # Traefik JSON access log (read by CrowdSec)
│   ├── traefik.yml          # Static entrypoints, plugins & log declarations
│   └── crowdsec_bouncer_key # Protected secret key file for bouncer plugin
└── valkey/                  # Valkey snapshot persistence directory
```

---

## 🚀 Quick Start

### 1. Prerequisites
* **Docker & Docker Compose**: Compose v2 installed.
* **NVIDIA Container Toolkit**: Required for hardware GPU acceleration on `llama-server` and GPU telemetry.
* **Local DNS**: `*.spencer.lan` pointed to your host IP address.
* **TLS Certificates**: Wildcard certificates in `traefik/certs/cert.pem` and `traefik/certs/key.pem`.

### 2. Environment Setup
Copy the template and adjust passwords or API keys as needed:
```bash
cp .env.example .env
```

### 3. Start the Stack
```bash
docker compose up -d
```

### 4. Verify Service Health
```bash
docker compose ps
```

---

## 🧪 Operational Commands & Health Checks

### Check Traefik Routing
Navigate to `https://traefik.spencer.lan` or check logs:
```bash
docker compose logs -f traefik
```

### Test Llama.cpp MoE GPU Inference
```bash
docker compose exec llama-server curl -s http://localhost:8080/health
docker compose exec open-webui curl -s http://llama-server:8080/v1/models
nvidia-smi
```

### Test LiteLLM Gateway
```bash
curl -k https://llm.spencer.lan/health/readiness
curl -k https://lens.spencer.lan/health/ready
```

### Test n8n
```bash
curl -k https://n8n.spencer.lan/healthz/readiness
```

### Test Llama.cpp Embedding Service
```bash
docker compose exec llama-embed curl -s http://localhost:8081/health
docker compose exec open-webui curl -s http://llama-embed:8081/v1/models
```

### Test Internal Scraping (Firecrawl)
```bash
docker compose exec open-webui curl -s -X POST http://firecrawl:3002/v1/scrape \
  -H "Content-Type: application/json" \
  -d '{"url":"https://example.com"}'
```

### Test Internal Search (SearXNG)
```bash
docker compose exec open-webui curl -s "http://searxng:8080/search?q=docker&format=json"
```

### Test Database Readiness
```bash
docker compose exec pgvector pg_isready -U postgres -d postgres
```

### Test OpenBao Vault Status
```bash
docker compose exec openbao bao status
```
