# n8n-navexa — Railway deployment image.
#
# Pinned to the exact n8n version the locally-running snapshot container
# (n8n-navexa-snapshot:preserve-2026-08-10) uses, so workflows/credentials
# exported from that container import cleanly here. Bump deliberately, not
# as a side effect of an unrelated change.
FROM n8nio/n8n:2.29.8

# n8n's data dir (workflows, credentials, execution history, config —
# including the encryption key file) lives here. Attach a Railway Volume
# at this path (Railway rejects a Dockerfile VOLUME instruction — "use
# Railway Volumes" — so this is done via `railway volume add`, not here)
# so it survives redeploys. This Dockerfile intentionally does NOT bake
# any workflow/credential data or encryption key into the image; those
# stay out of git the same way apps/compliance's n8n secrets do (see
# project memory "n8n Secrets Constraints"). Seed this volume once via
# `n8n export:workflow`/`export:credentials` + `import:*` — see README.md.

# Matches the running container's tuning flags (see `docker inspect
# n8n-navexa`). N8N_ENCRYPTION_KEY, N8N_HOST, WEBHOOK_URL, N8N_PROTOCOL are
# deploy-time secrets/config — set them as Railway service variables, never
# hardcoded here.
ENV N8N_SECURE_COOKIE=false \
    N8N_RUNNERS_ENABLED=true \
    N8N_BLOCK_ENV_ACCESS_IN_NODE=false \
    GENERIC_TIMEZONE=UTC

# Railway assigns a dynamic $PORT and expects the container to listen on
# it; n8n itself listens on N8N_PORT. Bridge the two at start time instead
# of hardcoding 5678, so this image works both on Railway and anywhere
# else PORT isn't set (falls back to n8n's own default).
#
# Stays USER root (unlike the base image, which sets USER node) because a
# fresh Railway Volume mounts root-owned — the entrypoint chowns it, then
# drops to `node` itself before exec'ing n8n. See docker-entrypoint-railway.sh.
USER root
COPY docker-entrypoint-railway.sh /docker-entrypoint-railway.sh
RUN chmod +x /docker-entrypoint-railway.sh

ENTRYPOINT ["/docker-entrypoint-railway.sh"]
