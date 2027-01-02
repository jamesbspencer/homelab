# Observability Stack — Prometheus, Grafana & Hardware Exporters

This guide documents the unified metrics and visualization stack providing historical telemetry for the RTX 3060 GPU, host system resources, Traefik ingress, and CrowdSec threat activity.

---

## Architecture & Topology

```mermaid
flowchart LR
    Browser["Browser (LAN)"] -->|"HTTPS :443 (grafana.spencer.lan)"| Traefik["Traefik + Authentik ForwardAuth"]
    Traefik -->|"X-authentik-* headers"| Grafana["Grafana 13.4 (:3000)"]
    Grafana -->|"PromQL"| Prom["Prometheus v3.17 (:9090, 30d / 2GB TSDB)"]
    Prom -->|"monitoring :9100"| Node["node-exporter"]
    Prom -->|"monitoring :9835"| GPU["nvidia-gpu-exporter (RTX 3060)"]
    Prom -->|"net1 :8080"| Traefik
    Prom -->|"net1 :6060"| CrowdSec["CrowdSec LAPI"]
    Prom -->|"monitoring :8080"| OIKB["oikb Knowledge Base Sync"]
    Prom -->|"ai :5678"| N8N["n8n"]
```

| Service | Image | Network(s) | Port | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **Grafana** | `grafana/grafana:13.4.0` | `net1`, `monitoring` | `:3000` (`grafana.spencer.lan`, `metrics.spencer.lan`) | Unified dashboards with Authentik ForwardAuth auto-login |
| **Prometheus** | `prom/prometheus:v3.17.0` | `monitoring`, `net1`, `ai` | `:9090` (internal) | Time-series metrics scraper & 30d / 2 GB TSDB |
| **Node Exporter** | `prom/node-exporter:v1.13.1` | `monitoring` | `:9100` (internal) | Host CPU, RAM, load, disk usage, and network metrics |
| **NVIDIA GPU Exporter** | `utkuozdemir/nvidia_gpu_exporter:2.2.0` | `monitoring` | `:9835` (internal) | RTX 3060 VRAM, utilization, temperature, and power draw |

---

## Provisioning & Dashboards

- **Prometheus config**: [`prometheus/prometheus.yml`](../prometheus/prometheus.yml) (15s scrape interval across `prometheus`, `node-exporter`, `nvidia-gpu`, `traefik`, `crowdsec`, `oikb`, `n8n`).
- **Grafana datasource**: [`grafana/provisioning/datasources/prometheus.yml`](../grafana/provisioning/datasources/prometheus.yml) (auto-provisioned default Prometheus datasource).
- **Pre-built dashboard**: [`grafana/provisioning/dashboards/json/homelab-overview.json`](../grafana/provisioning/dashboards/json/homelab-overview.json) — **Homelab Overview** (RTX 3060 temp/VRAM/power/utilization, host CPU/RAM/disk usage across `/`, `/var`, `/var/log`, `/data`, CrowdSec active bans, dropped requests and alerts, Traefik request rate & HTTP status codes).
- **CrowdSec dropped requests**: CrowdSec does not publish these on `/metrics`, so [`scripts/crowdsec-bouncer-metrics.sh`](../scripts/crowdsec-bouncer-metrics.sh) writes them to `prometheus/textfile/`, which `node-exporter` reads. It needs this host crontab entry:
  ```cron
  */5 * * * * /data/homelab/scripts/crowdsec-bouncer-metrics.sh >> /data/homelab/backups/crowdsec-metrics.log 2>&1
  ```
  Both CrowdSec 7-day totals are rolling, because CrowdSec deletes older records.
- **SSO integration**: Grafana runs with `GF_AUTH_PROXY_ENABLED=true` trusting Authentik ForwardAuth headers (`X-authentik-username`, `X-authentik-email`, `X-authentik-name`) via the `Grafana` application bound to `authentik Embedded Outpost`.

---

## Operations

```bash
# Hot-reload Prometheus config without restarting
docker exec prometheus wget -qO- --post-data="" http://127.0.0.1:9090/-/reload

# Inspect active scrape targets
docker exec prometheus wget -qO- http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[] | {job: .labels.job, health}'
```

> [!TIP]
> Ensure your local LAN DNS resolves `grafana.spencer.lan` and `metrics.spencer.lan` to your homelab host IP.
