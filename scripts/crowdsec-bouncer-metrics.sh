#!/usr/bin/env bash
#
# crowdsec-bouncer-metrics.sh - Export CrowdSec bouncer drop counts to Prometheus
#
# CrowdSec keeps these counts only in its own database, not on its /metrics
# endpoint. This writes them to a file that node-exporter's textfile collector
# reads. The value is a gauge: CrowdSec deletes usage metrics after 7 days, so
# it can go down.
#
# Runs from the host crontab every 5 minutes.
#
set -euo pipefail

OUT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/prometheus/textfile"
OUT="${OUT_DIR}/crowdsec_bouncer.prom"
TMP="${OUT}.$$"

mkdir -p "$OUT_DIR"
# On failure, remove the old file so Grafana shows no data instead of a stale count
trap 'rm -f "$TMP" "$OUT"; echo "[$(date "+%Y-%m-%d %H:%M:%S")] CrowdSec bouncer metrics export failed" >&2' ERR

json=$(docker exec crowdsec cscli metrics show bouncers -o json)
{
    echo '# HELP crowdsec_bouncer_dropped_requests Requests dropped by the bouncer, over the last 7 days.'
    echo '# TYPE crowdsec_bouncer_dropped_requests gauge'
    jq -r '(.bouncers // {}) | to_entries[]
        | "crowdsec_bouncer_dropped_requests{bouncer=\"\(.key)\"} \([.value[].dropped.request // 0] | add // 0)"' <<<"$json"
} > "$TMP"
chmod 644 "$TMP"
mv "$TMP" "$OUT"
