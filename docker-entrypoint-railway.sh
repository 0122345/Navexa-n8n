#!/bin/sh
# Railway assigns a dynamic $PORT and routes public traffic to whatever the
# container listens on; n8n itself reads N8N_PORT. Bridge the two here
# rather than hardcoding N8N_PORT, so the same image also runs unmodified
# outside Railway (falls back to n8n's own default port).
if [ -n "$PORT" ]; then
  export N8N_PORT="$PORT"
fi

# A fresh Railway Volume mounts root-owned, but this (hardened, package-
# manager-less) n8n image runs as the non-root `node` user — n8n crashed
# with EACCES writing /home/node/.n8n/config until the mount is chowned.
# Only root can chown it, so the Dockerfile keeps this entrypoint running
# as root (see `USER root` there) and drops to `node` here via busybox
# su (no su-exec/gosu in this image) once the volume is fixed up.
if [ "$(id -u)" = "0" ]; then
  chown -R node:node /home/node/.n8n
  # No -p: let busybox su set $HOME to node's (/home/node) — n8n resolves
  # its data dir from $HOME/.n8n, and root's own $HOME (/root) isn't
  # writable by node. Non-login su still inherits the rest of the
  # environment (our N8N_* exports), just not the identity-linked vars.
  exec su node -c '/docker-entrypoint.sh'
else
  exec /docker-entrypoint.sh "$@"
fi
