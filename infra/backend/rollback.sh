#!/usr/bin/env bash
set -euo pipefail

API_HOST="${API_HOST:?Defina API_HOST com o IP publico/Elastic IP da EC2}"

SSH_USER="${SSH_USER:-ubuntu}"
SSH_PORT="${SSH_PORT:-22}"
SSH_KEY="${SSH_KEY:-}"

SERVICE_NAME="${SERVICE_NAME:-winning-predictions}"
REMOTE_APP_DIR="${REMOTE_APP_DIR:-/opt/winning-predictions}"

SSH_OPTS=(-o StrictHostKeyChecking=accept-new -p "${SSH_PORT}")
if [[ -n "${SSH_KEY}" ]]; then
  SSH_OPTS+=(-i "${SSH_KEY}")
fi

SSH_TARGET="${SSH_USER}@${API_HOST}"

echo "==> Rolling back ${SERVICE_NAME} on ${SSH_TARGET}..."
ssh "${SSH_OPTS[@]}" "${SSH_TARGET}" bash -s -- "${REMOTE_APP_DIR}" "${SERVICE_NAME}" <<'REMOTE'
set -euo pipefail

APP_DIR="$1"
SERVICE_NAME="$2"

if [[ ! -f "${APP_DIR}/app.jar.prev" ]]; then
  echo "No previous JAR found at ${APP_DIR}/app.jar.prev" >&2
  exit 1
fi

sudo cp "${APP_DIR}/app.jar.prev" "${APP_DIR}/app.jar"
sudo chown winning:winning "${APP_DIR}/app.jar"
sudo chmod 644 "${APP_DIR}/app.jar"
sudo systemctl restart "${SERVICE_NAME}"
sudo systemctl --no-pager --full status "${SERVICE_NAME}" || true
REMOTE

echo "==> Rollback finished."
