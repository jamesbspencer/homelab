# Knowledge Base Sync (`oikb`) — Automated Open WebUI RAG Synchronization

**Knowledge Base Sync (`oikb`)** ([Docs](https://docs.openwebui.com/ecosystem/knowledge-base-sync/)) is the official Open WebUI companion daemon that keeps Open WebUI Knowledge Bases incrementally synchronized with external sources of truth using SHA-256 diffing (`/api/v1/knowledge/{id}/sync/diff` and `/sync/cleanup`).

---

## 🎯 Architecture & Configuration

* **Container Name**: `oikb`
* **Image**: `ghcr.io/open-webui/oikb:${OIKB_VERSION:-latest}`
* **Internal Port**: `8080` (no host ports exposed; internal-only)
* **Networks**:
  * `ai`: Talks to `http://open-webui:8080`, `http://gitea:3000`, and `http://ntfy/alerts`; exposes its OpenAPI Tool Server spec at `http://oikb:8080/openapi.json` to Open WebUI models.
  * `monitoring`: Exposes Prometheus metrics at `http://oikb:8080/metrics`.
* **Configuration**: [`oikb/.oikb.yaml`](file:///data/homelab/oikb/.oikb.yaml) (mounted read-only at `/config/.oikb.yaml`; all secrets injected via `${VAR}` interpolation).
* **Persistence**: `./oikb/data` mounted at `/home/appuser/.oikb` (gitignored; stores `history.db` SQLite sync history).
* **Zero Host Repo Mounts**: Both knowledge bases sync directly from Gitea over the internal `ai` network (`http://gitea:3000`) using a dedicated read-only (`read:repository`) Gitea token—no host workspace directories are mounted into the container.

---

## 🔄 Configured Sync Sources

| Alias | Source | Target Knowledge Base | Schedule | Notes |
|---|---|---|---|---|
| `vfw-docs` | `gitea:${OIKB_VFW_GITEA_REPO}` (`http://gitea:3000`) | `${OIKB_KB_VFW_ID}` (`VFW`) | `15m` | `**/*.md` only; authenticated via dedicated `read:repository` Gitea token |
| `homelab-docs` | `gitea:${OIKB_HOMELAB_GITEA_REPO}` (`http://gitea:3000`) | `${OIKB_KB_HOMELAB_ID}` (`homelab-docs`) | `1h` | `**/*.md` only from Gitea's `ai/homelab-docs` repository |

On sync failure, `oikb` posts an alert to `http://ntfy/alerts`.

---

## 🛠️ Open WebUI OpenAPI Tool Server Integration

`oikb` is registered in Open WebUI's External Tool Servers as `server:oikb` (**Knowledge Base Sync**):
* **URL**: `http://oikb:8080` (`openapi.json`)
* **Auth**: Bearer token (`${OIKB_API_KEY}`)
* **Attached Models**: `vfw`, `qwen`

In chat, you can ask the model to trigger an on-demand re-sync, run a dry run, or inspect recent sync status and history without leaving Open WebUI.

---

## ⚙️ Environment Variables

All credentials are stored in OpenBao (`kv/openwebui/oikb`) and `.env` (gitignored):

```bash
OIKB_VERSION=latest
OIKB_API_KEY=your_oikb_bearer_api_key_here
OIKB_OPENWEBUI_API_KEY=sk-your_openwebui_api_key_here
OIKB_GITEA_TOKEN=your_readonly_gitea_access_token_here
OIKB_KB_HOMELAB_ID=your_homelab_docs_kb_uuid_here
OIKB_KB_VFW_ID=your_vfw_kb_uuid_here
OIKB_VFW_GITEA_REPO=owner/repo
OIKB_HOMELAB_GITEA_REPO=ai/homelab-docs
```

---

## 🔍 Operations & Troubleshooting

```bash
# Check daemon health and last sync stats
docker exec oikb python3 -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8080/health').read().decode())"

# View structured JSON logs
docker logs --tail 50 oikb

# View Prometheus metrics
docker exec oikb python3 -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8080/metrics').read().decode())"
```
