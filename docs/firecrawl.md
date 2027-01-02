# Firecrawl Scraping & Crawling Engine

Firecrawl is an open-source web scraping, crawling, and search engine converting websites and web pages into clean, LLM-ready markdown data.

---

## 🎯 Overview & Architecture

* **Role**: Primary extraction, scraping, and crawling backend for Open WebUI, Antigravity, and homelab AI tools.
* **Architecture**: Multi-process unified container backed by RabbitMQ, NuQ-Postgres, Playwright, and Valkey.
* **Internal Port**: `3002` (Strictly internal on `ai` and `redis` networks)

```mermaid
graph TD
    Clients[Open WebUI / Antigravity] -->|POST /v1/scrape<br/>POST /v1/crawl| Firecrawl[Firecrawl :3002]
    LiteLLM[LiteLLM] -->|POST /v2/search| Firecrawl
    LiteLLM -->|/mcp| FirecrawlMCP[firecrawl-mcp :3000]
    Clients -->|/mcp, Open WebUI| FirecrawlMCP
    FirecrawlMCP -->|Search & scrape| Firecrawl
    
    subgraph Firecrawl Stack
        Firecrawl -->|Playwright Engine| Playwright[Playwright Service :3000]
        Firecrawl -->|Queue Broker| RabbitMQ[RabbitMQ :5672]
        Firecrawl -->|Queue Persistence| NuqPostgres[(NuQ-Postgres :5432)]
        Firecrawl -->|Rate Limit Store| Valkey[(Valkey :6379)]
        Firecrawl -->|Search Backend| SearXNG[SearXNG :8080]
    end
```

---

## 🧩 Component Breakdown

| Container / Service | Image | Role |
|---|---|---|
| `firecrawl` | `ghcr.io/firecrawl/firecrawl:latest` | Unified container running API, main worker, extract worker, and reconcilers |
| `firecrawl-mcp` | `ghcr.io/firecrawl/firecrawl-mcp-server` (pinned) | MCP server giving LiteLLM and Open WebUI chats search and scrape tools |
| `rabbitmq` | `rabbitmq:3-management` | Real-time AMQP message broker for task dispatching |
| `nuq-postgres` | `ghcr.io/firecrawl/nuq-postgres:latest` | Dedicated PostgreSQL instance housing NuQ queue schema and job history |
| `playwright-service` | `ghcr.io/firecrawl/playwright-service:latest` | Headless Chromium browser rendering engine |
| `valkey` | `docker.io/valkey/valkey:9-alpine` | Redis-compatible session and rate-limit cache |

---

## ⚙️ Environment Variables

| Variable | Reference / Value | Purpose |
|---|---|---|
| `PORT` | `3002` | Internal HTTP API port |
| `REDIS_URL` | `redis://valkey:6379` | Valkey caching endpoint |
| `PLAYWRIGHT_MICROSERVICE_URL` | `http://playwright-service:3000/scrape` | Headless browser scraper endpoint |
| `NUQ_RABBITMQ_URL` | `amqp://rabbitmq:5672` | RabbitMQ broker connection |
| `POSTGRES_HOST` | `nuq-postgres` | NuQ database host |
| `FIRECRAWL_POSTGRES_USER` | `${FIRECRAWL_POSTGRES_USER}` | NuQ database username |
| `FIRECRAWL_POSTGRES_PASSWORD` | `${FIRECRAWL_POSTGRES_PASSWORD}` | NuQ database password |
| `SEARXNG_ENDPOINT` | `http://searxng:8080` | Direct search backend |
| `USE_DB_AUTHENTICATION` | `false` | Internal authentication toggle |
| `NUM_WORKERS_PER_QUEUE` | `4` | Worker concurrency per queue |
| `CRAWL_CONCURRENT_REQUESTS` | `10` | Maximum simultaneous browser crawls |

---
## 📁 Mounted Volumes

| Service | Host Path | Container Path | Purpose |
|---|---|---|---|
| `nuq-postgres` | `./nuq-postgres` | `/var/lib/postgresql/data` | Persists crawl queue tables and job state |



---

## 🔌 MCP Server (`firecrawl-mcp`)

Serves Firecrawl's tools over MCP Streamable HTTP at `http://firecrawl-mcp:3000/mcp` on the `ai` network. Its clients are [LiteLLM](litellm.md#web-search-in-chat-firecrawl-mcp) and [Open WebUI](open-webui.md); both expose only `firecrawl_search` and `firecrawl_scrape`.

* The endpoint has no client authentication. Do not publish a port or add a Traefik route; LiteLLM and Open WebUI check user access.
* Keep `FIRECRAWL_API_URL` set. Without it, the server uses the Firecrawl cloud API.
* `FIRECRAWL_MCP_ALLOWED_HOSTS` must list the hostname clients connect to; other `Host` headers get `403`.
* Upgrade by changing `FIRECRAWL_MCP_VERSION` in `.env`, then `docker compose up -d --no-deps firecrawl-mcp`.

---

## 🛠️ API Testing Commands

### 1. Direct Scrape
```bash
docker compose exec open-webui curl -s -X POST http://firecrawl:3002/v1/scrape \
  -H "Content-Type: application/json" \
  -d '{"url":"https://example.com"}'
```

### 2. Standalone Search via SearXNG Backend
```bash
docker compose exec open-webui curl -s -X POST http://firecrawl:3002/v1/search \
  -H "Content-Type: application/json" \
  -d '{"query":"homelab"}'
```
