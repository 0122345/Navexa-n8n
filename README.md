# n8n-navexa — Railway deployment

Deploys the Navexa permit-automation n8n instance as a Docker image on
Railway. The locally-running `n8n-navexa` container is a `docker commit`
snapshot with every workflow/credential baked into its filesystem (no
external volume) — this setup instead keeps that data in a Railway Volume
and the image itself secret-free, matching how this project already keeps
n8n secrets out of git (see project memory "n8n Secrets Constraints").

## One-time setup

1. **Install and log in to the Railway CLI** (interactive browser login —
   run this yourself, not something that can be scripted):
   ```
   npm install -g @railway/cli
   railway login
   ```

2. **Create the project and link this directory:**
   ```
   cd Navexa-n8n
   railway init          # or `railway link` if the project already exists
   ```

3. **Create a persistent volume** mounted at `/home/node/.n8n` (Dashboard →
   service → Volumes → New Volume → mount path `/home/node/.n8n`, or
   `railway volume create` from the CLI). Without this, every redeploy
   wipes all workflows/credentials/execution history.

4. **Set the required service variables** (Dashboard → Variables, or
   `railway variables set KEY=value`) — see `.env.example` for the list.
   `N8N_ENCRYPTION_KEY` must match the key already in use locally:
   ```
   docker exec n8n-navexa cat /home/node/.n8n/config
   ```
   (prints `{"encryptionKey": "..."}` — copy that value, don't commit it
   anywhere).

5. **Deploy:**
   ```
   railway up
   ```

6. **Generate a public domain** (Settings → Networking → Generate Domain),
   then set `N8N_HOST` / `WEBHOOK_URL` to it and redeploy — n8n bakes the
   webhook base URL into every workflow's webhook node, so this has to be
   the *final* domain before any webhook-triggered workflow is tested.

## Migrating the existing local workflows/credentials

The Railway instance starts empty. To bring over what's already
live-tested in the local `n8n-navexa` container, export from it and import
into the Railway one — this keeps credentials encrypted in transit and
never puts them in a file that could get committed:

```
# From the local n8n-navexa container:
docker exec n8n-navexa n8n export:workflow --all --output=/tmp/workflows.json
docker exec n8n-navexa n8n export:credentials --all --decrypted=false --output=/tmp/credentials.json
docker cp n8n-navexa:/tmp/workflows.json ./workflows.json
docker cp n8n-navexa:/tmp/credentials.json ./credentials.json

# Into the Railway service (same encryption key from step 4 above, so the
# credentials decrypt correctly once imported):
railway run n8n import:workflow --input=./workflows.json
railway run n8n import:credentials --input=./credentials.json

# Then delete the local export files — they contain encrypted credential
# blobs, not plaintext, but there's no reason to keep them on disk either.
rm workflows.json credentials.json
```

## Notes

- `numReplicas` must stay `1` (see `railway.json`) — this instance uses
  SQLite, which doesn't support multiple n8n processes against the same
  database file (n8n's queue/multi-main mode needs Postgres + Redis,
  neither of which this setup runs).
- `docker-entrypoint-railway.sh` bridges Railway's dynamic `$PORT` to
  n8n's `N8N_PORT` — don't hardcode a port anywhere else.
