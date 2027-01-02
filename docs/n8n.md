# n8n - Workflow Automation

n8n runs scheduled and triggered workflows that connect homelab services and outside APIs.

## Overview

* **Containers**: `n8n` (`n8nio/n8n`) and `n8n-runners` (`n8nio/runners`). Both use `N8N_VERSION`, because their versions must match. `n8n-sandbox` runs the Assistant's sandbox VM.
* **UI**: `https://n8n.spencer.lan` (:5678)
* **Access**: `lan-only@file` plus the n8n login. No Authentik ForwardAuth (single sign-on is a paid n8n feature), no public route and no host ports. Traefik does not route `/metrics`.
* **Networks**: `net1` (Traefik), `ai` (LiteLLM, ntfy, Prometheus and other services), `db` (`pgvector`), `n8n-runners` (internal) and `n8n-sandbox`
* **Limits**: 2 GB RAM for n8n; 1 GB RAM and 2 CPUs for the runner; 7 GB RAM and 4 CPUs for the sandbox VM
* **Execution history**: 14 days or 10,000 executions, whichever comes first
* **Storage**: the `n8n` database, plus `./n8n/data` (not in Git)

> [!WARNING]
> Never change `N8N_ENCRYPTION_KEY`. It protects every credential saved in n8n. Keep a copy in your password manager: a restored database is not usable without it.

## Workflow code is isolated

JavaScript and Python from Code nodes run in `n8n-runners`, which can reach only n8n. Code cannot call the internet, databases or other services. Fetch data with an HTTP Request node or a service's own node, then pass it to the Code node.

## Assistant sandbox

The n8n Assistant writes and runs code to build workflows. It does this in the [n8n sandbox service](https://github.com/n8n-io/n8n-sandbox-service), which runs inside a small Ubuntu VM in the `n8n-sandbox` container.

The VM is there for safety. The service's runner needs a privileged container, which n8n describes as equivalent to root on the host, and the alternative (Sysbox) does not support this host's Ubuntu version. In the VM, code that escapes its sandbox is still separated from the host and its containers. It could, however, turn off the VM's own firewall and then reach the LAN over the network, so the VM is a strong second barrier and not a guarantee. The `n8n-sandbox` container itself is unprivileged and only uses `/dev/kvm`.

* **Access**: only `n8n` shares the `n8n-sandbox` network, and the API needs `N8N_SANDBOX_API_KEY`. There are no host ports or Traefik route.
* **Outbound**: public internet only. Both the sandbox service and the VM's firewall block private addresses.
* **Files**: [`n8n/sandbox/`](../n8n/sandbox/) holds the image and the VM's configuration. The VM disk is in `n8n/sandbox/data/` (not in Git, not backed up, grows to 40 GB at most).

The first start takes about two minutes. To check it:

```bash
docker logs n8n-sandbox 2>&1 | grep sandbox-firewall   # expect OK
docker exec n8n wget -qO- http://n8n-sandbox:8080/healthz
```

To upgrade, set `N8N_SANDBOX_VERSION` in `.env` and run `docker compose up -d --build n8n-sandbox`. The VM applies the change on start. To reset it completely, stop the container, delete `disk.qcow2` and `secrets.env` from `n8n/sandbox/data/`, and start it again; nothing in it needs keeping.

## Calling other services

Workflows use container names on the `ai` network:

| Service | URL | Notes |
|---|---|---|
| LiteLLM | `http://litellm:4000/v1` | Send the `n8n` LiteLLM key as `Authorization: Bearer <key>`. It allows only `qwen3.6-35b-a3b`, the model Paperless-ngx uses, which avoids extra model swaps |
| ntfy | `http://ntfy/<topic>` | POST the message as the raw body |

Use the HTTP Request node for LiteLLM, with a timeout of about 300 seconds to allow for model loading. Create the key as described in the [LiteLLM guide](litellm.md#operations).

The saved credential `LiteLLM (n8n key)` holds this key and can only be sent to the host `litellm`.

## Failure alerts

The workflow `Error alerts to ntfy` posts failures to the ntfy topic `alerts`, with a link to the failed execution. n8n has no instance-wide default, so select it in each new workflow under **Settings > Error Workflow**. It reports only production runs, not manual test runs.

## Settings stored in the database

These are set in the n8n UI, not in Compose. A database restore brings them back; a fresh install does not:

* The `LiteLLM (n8n key)` credential and the `Error alerts to ntfy` workflow
* The n8n Assistant connections: `qwen3.6-35b-a3b` for the model and SearXNG for web search. Keep the model API format on **chat**: with `auto`, n8n calls the LiteLLM Responses API and every reply fails with `Type validation failed`
* AI model training on instance data: off

## Webhooks

Production webhook URLs start with `https://n8n.spencer.lan/webhook/` and work only on the LAN. Any LAN device can call a published webhook, so turn on authentication in the Webhook node.

## Environment

| Variable | Purpose |
|---|---|
| `N8N_VERSION` | Tag for both images |
| `N8N_ENCRYPTION_KEY` | Protects saved credentials |
| `N8N_RUNNERS_AUTH_TOKEN` | Shared by `n8n` and `n8n-runners` |
| `N8N_SANDBOX_VERSION` / `N8N_SANDBOX_API_KEY` | Sandbox service release, and the key n8n uses to call it |
| `KVM_GID` | Group that owns `/dev/kvm` on the host (`stat -c %g /dev/kvm`) |
| `N8N_POSTGRES_DB` / `_USER` / `_PASSWORD` | Dedicated `n8n` database and role on `pgvector` |
| `TIMEZONE` | Timezone for schedules (default `America/New_York`) |

## Operations

```bash
# Health, including the database connection
curl -k https://n8n.spencer.lan/healthz/readiness

# Logs
docker logs --tail 100 n8n
docker logs --tail 100 n8n-runners
```

### Upgrade

Read the [release notes](https://github.com/n8n-io/n8n/releases), run [`homelab-backup.sh`](../scripts/homelab-backup.sh), and set `N8N_VERSION` in `.env`. Then:

```bash
docker compose pull n8n n8n-runners && docker compose up -d --no-deps n8n n8n-runners
```

Database changes made by an upgrade may not be reversible, so roll back by restoring the backup as well as the old version.

### Restore

1. Put the original `N8N_ENCRYPTION_KEY` in `.env`.
2. Restore the `n8n` database, using a snapshot chosen as in the [backup guide](backup-restore.md#restore--recovery-procedures):

   ```bash
   docker compose stop n8n n8n-runners
   docker exec pgvector psql -U postgres -v ON_ERROR_STOP=1 \
     -c 'DROP DATABASE IF EXISTS n8n' \
     -c 'CREATE DATABASE n8n OWNER n8n TEMPLATE template0'
   gunzip -c "${SNAP}/postgres/n8n.sql.gz" | docker exec -i pgvector psql -q -U n8n -d n8n -v ON_ERROR_STOP=1
   ```

3. If the snapshot has `state/n8n.tar.gz`, extract it into `/data/homelab`.
4. Start n8n: `docker compose up -d --no-deps n8n n8n-runners`
5. If the log reports mismatching encryption keys, `n8n/data/config` holds a different key from `.env`. Stop n8n, move that file aside, and start n8n again with the original key.

On a rebuilt `pgvector` volume, the init script does not create the `n8n` role. Create it with the password from `.env` before step 2.
