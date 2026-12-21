# 📋 Spencer's Homelab Roadmap & Todo

This file tracks upcoming features, architectural improvements, and exploration initiatives for the homelab.

---

## 🎯 Active Initiatives & Roadmap

### 1. 💾 Automated Backup & Disaster Recovery Pipeline
- [x] **Automated `pgvector` Backups**: Implemented [`scripts/homelab-backup.sh`](scripts/homelab-backup.sh) executing daily (`0 2 * * *`) transactional dumps (`pg_dumpall --globals-only` + per-database `pg_dump`: `authentik`, `gitea`, `openwebui`, `openwebui_knowledge`, `paperless`) and critical service state archives with 7 daily / 4 weekly retention rotation.
- [ ] **Encrypted State Archiving**: Snapshot critical runtime volumes (`./authentik/media`, `./traefik/certs`, `./pgvector/data`, `./omniroute/data`) using encrypted backup utilities (e.g., Restic or Borg).
- [x] **Local NAS Replication**: Configured on-demand SMB/CIFS systemd automount (`/mnt/nas-backups` → `//nas.spencer.lan/share1`) with root-only credentials (`/etc/nas-backup.creds`) and automated `rsync` mirroring in [`scripts/homelab-backup.sh`](scripts/homelab-backup.sh) (`BACKUP_NAS_DEST=/mnt/nas-backups/homelab-backups`).
- [x] **Restore & Recovery Runbook**: Documented step-by-step restoration procedures for PostgreSQL databases, Traefik TLS/ACME, OpenBao Raft, OmniRoute, Gitea, Paperless, and full bare-metal recovery in [`docs/backup-restore.md`](docs/backup-restore.md).

---

### 2. 📲 Self-Hosted Push Notifications & System Alerts (ntfy)
- [x] **Backup Event Dispatch**: Wired automated daily backups in [`scripts/homelab-backup.sh`](scripts/homelab-backup.sh) to dispatch completion and failure alerts via [`scripts/notify.sh`](scripts/notify.sh) to the `ntfy` `backups` topic.
- [x] **Proactive Health Watchdog**: Deployed [`scripts/homelab-watchdog.sh`](scripts/homelab-watchdog.sh) (`*/15 * * * *`) with stateful deduplication and recovery alerts to `ntfy` (`alerts` topic) for disk thresholds (80%/90%), exited/unhealthy/OOM containers, OpenBao seal state, `brscan-skey` FD leaks, and GPU thermals.

---

### 3. 🛑 OmniRoute AI Gateway (Decommissioned 2026-12-11)
- [x] **OmniRoute Gateway Deployment & Decoupling**: Deployed `omniroute` to replace LiteLLM, then decoupled Open WebUI directly to `llama-server:8080/v1` and `llama-embed:8081/v1`.
- [x] **Decommission & Archival**: Archived `./omniroute/data` to `archives/omniroute-backup-20261211.tar.gz`, stopped and removed container/image, removed Traefik router (`llm.spencer.lan`) and Homepage tile, moved `docs/omniroute.md` to `docs/archive/omniroute.md`, and transitioned to direct Open WebUI cloud connections (OpenRouter `:free`, Gemini, Groq, Cerebras) alongside local `llama-server`.

---

### 4. 🛑 Hermes Agent Decommissioning & Workload Migration
- [x] **Decommission Hermes Agent Container**: Stopped and removed `nousresearch/hermes-agent:latest` container from `docker-compose.yaml`, freeing host ports `9119`, `8642`, `8765`, and eliminating the `/var/run/docker.sock` privilege exposure.
- [x] **Cron & Task Migration**: Migrated `pgvector-maintenance.sh` from Hermes internal scheduler to host crontab (`0 3 * * 0 /data/homelab/scripts/pgvector-maintenance.sh`), verified dry-run and ntfy notifications.
- [x] **Data Archival & Storage Reclamation**: Created timestamped compressed archive `archives/hermes-backup-20261107.tar.gz`, pruned untracked runtime cruft (`state.db`, caches, lockfiles), and deleted local Docker execution sandbox images (`hermes-terminal:latest`).
- [x] **Ingress, SSO & Homepage Clean-up**: Unregistered Traefik routers (`${HERMES_PUBLIC_DOMAIN}`, `hermes-api.spencer.lan`, `mcp.spencer.lan`), decommissioned Authentik OIDC integration, and removed tiles from Homepage.
- [x] **Documentation & Architecture Synchronization**: Archived `docs/hermes.md` to `docs/archive/hermes.md`, moved `hermes-terminal-image/` to `docs/archive/hermes-terminal-image/`, and updated `README.md`, `AGENTS.md`, and service guides.

---

### 5. 📈 NVIDIA GPU & System Telemetry
- [x] **Glances GPU Telemetry & Homepage Widget**: Deployed `glances` container (`ubuntu-latest-full`) with full NVIDIA GPU passthrough on `ai` and `net1` networks, exposing live RTX 3060 load, VRAM, and temperature directly on Homepage (`https://home.spencer.lan`) via `gpu:nvidia0`.
- [x] **NVIDIA GPU & Host Exporters**: Deployed `nvidia-gpu-exporter` (`2.2.0`) and `node-exporter` (`v1.13.1`) on the dedicated `monitoring` network exposing RTX 3060 VRAM, utilization, thermals, power draw, and host CPU/RAM/disk metrics.
- [x] **Service Metrics Ingestion**: Deployed `prometheus` (`v3.17.0`, 30d/2GB TSDB) scraping `node-exporter`, `nvidia-gpu-exporter`, Traefik (`:8080/metrics`), and CrowdSec (`:6060/metrics`).
- [x] **Unified Homelab Grafana Dashboard**: Deployed `grafana` (`13.4.0`) at `https://grafana.spencer.lan` behind Authentik ForwardAuth SSO with auto-provisioned Prometheus datasource and unified `Homelab Overview` dashboard, plus Homepage tile.

---

### 6. 🎙️ Fully Offline Voice & Speech AI Stack (Piper & Faster-Whisper)
- [ ] **Local Text-to-Speech (Piper)**: Deploy a containerized Piper TTS server on the `ai` network for low-latency neural speech generation.
- [ ] **Local Speech-to-Text (Faster-Whisper)**: Deploy a GPU-accelerated Whisper endpoint on the `ai` network for local speech transcription.
- [ ] **Open WebUI Voice Integration**: Route Open WebUI's voice and audio tools to local Piper and Whisper endpoints instead of cloud APIs.

---

### 7. 🛑 Memlord & Hindsight Decommissioning & Memory Consolidation
- [x] **Consolidate Memories into Open WebUI**: Imported 400+ procedural rules and conversational memory units from Memlord and Hindsight into Open WebUI's native PostgreSQL memory store (`openwebui` database on pgvector).
- [x] **Database Dumps & Archival**: Generated full compressed SQL dumps for both `hindsight` (1.1 MB) and `memlord` (686 KB) under `archives/` before dropping databases from pgvector.
- [x] **Decommission Containers & Purge Images**: Stopped and removed `hindsight` and `memlord` containers, removed Traefik routers (`hindsight.spencer.lan`, `memlord.spencer.lan`), deleted downloaded ONNX models (`model.onnx`, 450 MB), and purged container images, reclaiming ~7 GB of storage.
- [x] **Configuration & Maintenance Updates**: Removed `HINDSIGHT_*` and `MEMLORD_*` keys from `.env` and `.env.example`, updated `scripts/pgvector-maintenance.sh` to vacuum active databases (`openwebui`, `litellm`, `authentik`, `gitea`), and archived documentation to `docs/archive/`.
- [x] **Workspace Archival & Skill Purge**: Removed obsolete `memlord/` runtime directory and `.agents/skills/memlord/` skill from git and workspace; preserved all configuration assets, dumps, and skills in `archives/deprecated-services/memlord/`.

---

### 8. ⚡ Llama.cpp MoE Expert Offloading & Zero-VRAM Embeddings (Replacing Ollama & MoMoE)
- [x] **Architecture Research & Candidate Selection**: Explored Strata, aflin/momoe, KTransformers, and llama.cpp `--n-cpu-moe` for running 30B–35B MoE models across RTX 3060 12GB VRAM and 64GB DDR4 host memory.
- [x] **Container Deployment & Build Optimization**: Deployed `llama-server` (`ghcr.io/ggml-org/llama.cpp:server-cuda`) with `--n-cpu-moe 20`, `--flash-attn on`, `--cache-type-k q8_0 --cache-type-v q8_0`, dedicating 100% of the RTX 3060's 12 GB VRAM to active attention and shared layers while offloading inactive expert weights to host RAM (55 tok/s throughput).
- [x] **Zero-VRAM CPU Embedding Companion**: Deployed `llama-embed` (`ghcr.io/ggml-org/llama.cpp:server-cuda`) on the internal `ai` network (`:8081`) running `nomic-embed-text` with CPU AVX-512 acceleration, freeing GPU memory completely from background embedding tasks.
- [x] **Direct Open WebUI Pipeline & OmniRoute Decoupling**: Connected Open WebUI directly to `llama-server:8080/v1` for chat and `llama-embed:8081/v1` for embeddings, unblocking startup dependencies while keeping OmniRoute preserved as a standalone router.
- [x] **Multi-Agent Code Review & Documentation**: Conducted security, systems, routing, and standards audit; updated `AGENTS.md`, `README.md`, `docs/llama-cpp.md`, archived legacy docs to `docs/archive/`, and updated Homepage dashboard.

---

### 9. 🔐 Centralized Secret & Encryption Management (OpenBao)
- [x] **Deploy OpenBao Vault**: Deployed Linux Foundation OpenBao (`openbao/openbao:latest`, v2.7.2) with persistent Raft integrated transactional storage.
- [x] **Internal Traefik Routing**: Configured secure internal-only routing under `https://vault.spencer.lan` and `https://openbao.spencer.lan` with wildcard TLS certificate and no public exposure.
- [x] **Isolated Networking & Privilege Posture**: Attached to `net1` for Traefik ingress and `ai` for internal agent/service access; configured drop-root initialization running as unprivileged `openbao` user.
- [x] **Observability & Health Monitoring**: Added custom healthcheck with uninitialized/sealed tolerance; integrated OpenBao into Homepage dashboard under `Core Infrastructure`.
- [x] **Documentation & Runbooks**: Authored comprehensive guide in [`docs/openbao.md`](file:///data/homelab/docs/openbao.md) with Web UI / CLI initialization, unsealing, snapshot backups, and operational commands.

---

### 10. 💬 Open WebUI Restoration & Cross-AI Memory Synchronization
- [x] **Upstream Release Deployment**: Deployed latest `ghcr.io/open-webui/open-webui:main` (v0.13.0+) on `net1`, `ai`, and `db` networks.
- [x] **Unified PostgreSQL & pgvector Integration**: Connected to shared `pgvector` container with dedicated `openwebui` database/user, eliminating standalone DB containers.
- [x] **Embedding Offload to LiteLLM**: Configured `RAG_EMBEDDING_ENGINE=openai` pointing to LiteLLM's `nomic-embed-text` endpoint, freeing ~1 GB of container RAM.
- [x] **Dual Model Providers & Grounding**: Integrated LiteLLM Proxy (exposing hybrid MoMoE 64k and local Ollama) plus SearXNG search grounding.
- [x] **Cross-AI Memory Import**: Migrated 400+ persistent procedural knowledge and conversational memory units from Memlord and Hindsight into Open WebUI.
- [x] **Traefik Ingress & Homepage**: Configured dual routing on `chat.spencer.lan` and `ai.spencer.lan` with CrowdSec bouncer, and registered under "AI & Agents" in Homepage.
- [x] **Valve Encryption at Rest**: Enforced `ENABLE_VALVE_ENCRYPTION=True` using Fernet (AES-128) derived from `OPENWEBUI_SECRET_KEY` to secure tool/function configurations, plugin API keys, and user secrets at rest in PostgreSQL.

---

### 11. 💻 Open Terminal Agent Execution Substrate (Open WebUI)
- [x] **Container Deployment & Network Integration**: Deployed `open-terminal` (`ghcr.io/open-webui/open-terminal:latest`) on the isolated `ai` network with 2 GB memory cap and healthchecks.
- [x] **Workspace Storage & Permission Architecture**: Created persistent bind mount `./open-terminal/workspace` to `/home/user` with UID:GID 1000 permissions and zero git leakage.
- [x] **Security Hardening**: Enforced bearer token authentication via `OPEN_TERMINAL_API_KEY` across `.env`, `.env.passwords`, and `.env.example`; eliminated host port exposure and Docker socket passthrough.
- [x] **Multi-Phase Function Testing**: Execute container health probe, inter-service API auth verification, filesystem persistence probe, and Open WebUI end-to-end tool-calling test.
- [x] **OpenBao CLI Integration**: Built custom image recipe (`open-terminal/Dockerfile`) packaging `bao` CLI and symlink aliases (`openbao`, `vault`) from `openbao/openbao:latest`, configured `BAO_ADDR` and `VAULT_ADDR` targeting `http://openbao:8200` on the `ai` network, and enabled bash completion.
- [x] **Developer VCS Tooling Integration (GitHub & Gitea)**: Packaged official GitHub CLI (`gh` v2.103.3) and dual Gitea CLIs (modern `gt` v0.1.0 and classic `tea` v0.16.0 with `gitea-cli` symlink), configured system-wide auto-completions, and pre-configured default `GITEA_INSTANCE_URL=http://gitea:3000` over the internal `ai` network.
- [x] **Documentation Synchronization**: Authored [`docs/open-terminal.md`](file:///data/homelab/docs/open-terminal.md), updated [`README.md`](file:///data/homelab/README.md), [`AGENTS.md`](file:///data/homelab/AGENTS.md), and [`docs/README.md`](file:///data/homelab/docs/README.md).

---

### 12. 🔎 pgvector Knowledge Retrieval & Chunk Exploration Substrate
- [x] **Knowledge Search Web UI & Retrieval Engine**: Deployed `knowledge-search` container (`homelab/knowledge-search:latest`) on port `8000` (`https://knowledge.spencer.lan`, `https://rag.spencer.lan`).
- [x] **Multi-Mode Search Pipeline**: Implemented Hybrid Search (Reciprocal Rank Fusion - RRF), Dense Vector Cosine Similarity (nomic-embed-text zero-padded to 1536 dims), Sparse Full-Text GIN Search, and Cosine Nearest Neighbors (`/api/similar`).
- [x] **Metadata & Partition Resolution**: Integrated auto-enrichment linking collection UUIDs to human-readable names from `openwebui.knowledge` and `openwebui.file`.
- [x] **Homepage & Traefik Integration**: Registered Traefik routers with wildcard TLS and created a service tile with live status widget on Homepage.

---

### 13. 🧠 Multi-Model MoE Router & Dedicated VS Code Clean Workspace Model
- [x] **Qwen 3 Coder 30B MoE Download**: Downloaded `Qwen3-Coder-30B-A3B-Instruct-IQ4_XS.gguf` (16.3 GB) to `./llama/models`.
- [x] **Llama.cpp Router Mode**: Migrated `llama-server` to `--models-preset /presets.ini` with `--models-max 1` dynamic LRU switching for zero VRAM collision between 35B and 30B MoE weights.
- [x] **Hardware Layer Offloading**: Configured `--n-cpu-moe 20` for Qwen 3.6 35B and `--n-cpu-moe 24` for Qwen 3 Coder 30B, with 64k unified context.
- [x] **VS Code Clean Workspace Model**: Provisioned `vscode-coder` and `vscode` models in Open WebUI with no tools, no memories, no knowledge retrieval, and no web search for clean IDE integrations.
- [x] **OmniRoute Context Limits**: Enforced 65,536 token context window in OmniRoute SQLite `model_context_overrides`.

---

### 14. 📄 Paperless-ngx Document Management & Native AI Archival System
- [x] **Stack Deployment (PostgreSQL + Tika + Gotenberg)**: Deployed `paperless-ngx` (`ghcr.io/paperless-ngx/paperless-ngx:latest`), `gotenberg` (v8.38), and `tika` (v3.3.1.0) on `net1`, `db`, `redis`, `ai`, and isolated `paperless-internal` networks.

---

### 15. 🔄 Automated Open WebUI Knowledge Base Sync (`oikb`) & Google Drive Integration
- [x] **Google Drive MCP & Attachment Picker**: Configured OAuth 2.1 static credentials for the Google Drive MCP connector (`server:mcp:googledrive`) and enabled the native Google Picker API attachment picker (`ENABLE_GOOGLE_DRIVE_INTEGRATION`, `GOOGLE_DRIVE_CLIENT_ID`, `GOOGLE_DRIVE_API_KEY`).
- [x] **Dedicated `ai/homelab-docs` Gitea Repo**: Created private `ai/homelab-docs` repository in Gitea and seeded it with homelab Markdown documentation (`README.md`, `AGENTS.md`, `CHANGELOG.md`, `TODO.md`, `docs/`).
- [x] **Internal `oikb` Daemon Deployment**: Deployed `ghcr.io/open-webui/oikb:latest` on `ai` and `monitoring` networks with a dedicated read-only Gitea token (`oikb-readonly`) syncing `vfw-docs` (`gitea:${OIKB_VFW_GITEA_REPO}`, `15m`) and `homelab-docs` (`gitea:ai/homelab-docs`, `1h`), plus `ntfy` failure alerts and Prometheus metrics (`oikb:8080/metrics`).
- [x] **OpenAPI Tool Server & Model Tuning**: Registered `server:oikb` in Open WebUI, attached it to `vfw` and `qwen`, and tuned the `vfw` workspace model for VFW Post 776 governance, SOP drafting, and native tool calling.
- [x] **Unified Database & Task Broker**: Integrated with shared `pgvector` container (PostgreSQL 16) with dedicated `paperless` role/database and Valkey DB 4 for Celery worker queues.
- [x] **Native AI with Llama Embeddings (GGUF)**: Deployed dedicated `llama-embed-minilm` container serving `all-MiniLM-L6-v2-Q8_0.gguf` on port 8082 (`--embedding --pooling mean`) for zero-VRAM dense vector embeddings, and wired `llama-server` (`qwen3.6-35b-a3b` MoE) for automated metadata suggestions and document chat.
- [x] **Traefik Ingress & Native Authentication**: Configured routing on `paperless.spencer.lan` and `docs.spencer.lan` with native Paperless-ngx Django authentication and API tokens (no Authentik proxy auth).
- [x] **Ecosystem Integrations & Documentation**: Implemented post-consumption ntfy push alert hook (`scripts/post-consume-ntfy.sh`), Homepage service tile, and comprehensive service guide in [`docs/paperless.md`](file:///data/homelab/docs/paperless.md).
- [x] **Brother Hardware Scanner Ingestion (`brscan-skey`)**: Deployed `devzwf/brscan-skey:latest` with `network_mode: host` to ingest scans directly from physical Brother DCP-L2550DW multifunction printer via UDP button events (port 54925) into `./paperless/consume` with atomic writes.
- [x] **Public WAN Ingress & Let's Encrypt TLS**: Exposed Paperless on `https://${PAPERLESS_PUBLIC_DOMAIN}` with automated Let's Encrypt HTTP-01 challenge, configured Django allowed hosts and trusted CSRF origins, and created public Porkbun CNAME record.

---

### 16. 📖 OtterWiki Multi-Instance Wikis (`otterwiki-vfw`)
- [x] **Container, Traefik routers (LAN + public), Homepage tile, backups & docs** ([`docs/otterwiki.md`](docs/otterwiki.md)).
- [x] **Native Auth**: Removed `otterwiki-vfw` from Authentik ForwardAuth and switched to native OtterWiki authentication (`REGISTERED` access). *(Optional: delete unused `otterwiki-vfw` / `otterwiki-vfw-lan` apps, providers, and `OtterWiki Proxy Headers` scope mapping in the Authentik Admin UI.)*
- [x] **LAN TLS**: separate self-signed `*.wiki.spencer.lan` cert (`traefik/certs/wiki-cert.pem`, gitignored) registered in `traefik/dynamic.yml`; clients must trust it.
- [x] **LAN DNS**: Added `vfw.wiki.spencer.lan` domain entry in OpenWrt `dhcp` and reloaded `dnsmasq`.
- [x] **Public DNS**: Porkbun `CNAME` record created (`vfw.wiki` -> root domain) and Let's Encrypt certificate issued via Traefik HTTP-01.
- [x] **Gitea Repository Sync**: Cloned `jspencer/vfw` into `otterwiki/vfw/data/repository` and configured native `GIT_REMOTE_PULL_*` / `GIT_REMOTE_PUSH_*` over SSH (`ssh://git@gitea:22/jspencer/vfw.git`) using a dedicated read/write deploy key (`otterwiki-vfw`).
- [x] **Home Page & Case Sensitivity**: Set `HOME_PAGE = 'README'` (in `settings.cfg` and `db.sqlite` `preferences`) and `RETAIN_PAGE_NAME_CASE = True` in `settings.cfg` so `README.md` and mixed-case files from `jspencer/vfw` resolve properly.
