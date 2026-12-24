#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

API_HOST="${API_HOST:?Defina API_HOST com o IP publico/Elastic IP da EC2}"
API_DOMAIN="${API_DOMAIN:?Defina API_DOMAIN, ex.: api.seudominio.com}"

SSH_USER="${SSH_USER:-ubuntu}"
SSH_PORT="${SSH_PORT:-22}"
SSH_KEY="${SSH_KEY:-}"

SERVICE_NAME="${SERVICE_NAME:-winning-predictions}"
REMOTE_APP_DIR="${REMOTE_APP_DIR:-/opt/winning-predictions}"
REMOTE_ENV_FILE="${REMOTE_ENV_FILE:-/etc/winning-predictions/backend.env}"

JAR_PATH="${JAR_PATH:-${REPO_ROOT}/backend/target/guesses-0.0.1-SNAPSHOT.jar}"
SKIP_BUILD="${SKIP_BUILD:-0}"
ENABLE_TLS="${ENABLE_TLS:-0}"
LETSENCRYPT_EMAIL="${LETSENCRYPT_EMAIL:-}"
FORCE_NGINX_CONFIG="${FORCE_NGINX_CONFIG:-0}"

if [[ "${ENABLE_TLS}" == "1" && -z "${LETSENCRYPT_EMAIL}" ]]; then
  echo "LETSENCRYPT_EMAIL is required when ENABLE_TLS=1" >&2
  exit 1
fi

SSH_OPTS=(-o StrictHostKeyChecking=accept-new -p "${SSH_PORT}")
SCP_OPTS=(-o StrictHostKeyChecking=accept-new -P "${SSH_PORT}")

if [[ -n "${SSH_KEY}" ]]; then
  SSH_OPTS+=(-i "${SSH_KEY}")
  SCP_OPTS+=(-i "${SSH_KEY}")
fi

SSH_TARGET="${SSH_USER}@${API_HOST}"

if [[ "${SKIP_BUILD}" != "1" ]]; then
  echo "==> Building backend JAR..."
  (cd "${REPO_ROOT}/backend" && ./mvnw -q clean package -DskipTests)
fi

if [[ ! -f "${JAR_PATH}" ]]; then
  echo "JAR not found: ${JAR_PATH}" >&2
  exit 1
fi

echo "==> Copying files to ${SSH_TARGET}..."
scp "${SCP_OPTS[@]}" "${JAR_PATH}" "${SSH_TARGET}:/tmp/winning-predictions-app.jar"
scp "${SCP_OPTS[@]}" "${SCRIPT_DIR}/winning-predictions.service" "${SSH_TARGET}:/tmp/winning-predictions.service"
scp "${SCP_OPTS[@]}" "${SCRIPT_DIR}/nginx.conf.template" "${SSH_TARGET}:/tmp/winning-predictions-nginx.conf.template"

echo "==> Installing and restarting service..."
ssh "${SSH_OPTS[@]}" "${SSH_TARGET}" bash -s -- \
  "${API_DOMAIN}" \
  "${REMOTE_ENV_FILE}" \
  "${REMOTE_APP_DIR}" \
  "${SERVICE_NAME}" \
  "${ENABLE_TLS}" \
  "${LETSENCRYPT_EMAIL}" \
  "${FORCE_NGINX_CONFIG}" <<'REMOTE'
set -euo pipefail

API_DOMAIN="$1"
ENV_FILE="$2"
APP_DIR="$3"
SERVICE_NAME="$4"
ENABLE_TLS="$5"
LETSENCRYPT_EMAIL="$6"
FORCE_NGINX_CONFIG="$7"

if ! sudo test -f "${ENV_FILE}"; then
  echo "Environment file not found: ${ENV_FILE}" >&2
  echo "Create it from infra/backend/backend.env.example and fill the values first." >&2
  exit 1
fi

sudo install -o winning -g winning -m 644 /tmp/winning-predictions-app.jar "${APP_DIR}/app.jar.new"

if [[ -f "${APP_DIR}/app.jar" ]]; then
  sudo cp "${APP_DIR}/app.jar" "${APP_DIR}/app.jar.prev"
fi

sudo mv "${APP_DIR}/app.jar.new" "${APP_DIR}/app.jar"
sudo chown winning:winning "${APP_DIR}/app.jar"
sudo chmod 644 "${APP_DIR}/app.jar"

sudo install -o root -g root -m 644 /tmp/winning-predictions.service "/etc/systemd/system/${SERVICE_NAME}.service"
sudo systemctl daemon-reload
sudo systemctl enable "${SERVICE_NAME}"

if [[ ! -f /etc/nginx/sites-available/winning-predictions || "${FORCE_NGINX_CONFIG}" == "1" ]]; then
  sudo sed "s|__API_DOMAIN__|${API_DOMAIN}|g" /tmp/winning-predictions-nginx.conf.template \
    | sudo tee /etc/nginx/sites-available/winning-predictions >/dev/null
fi
sudo ln -sfn /etc/nginx/sites-available/winning-predictions /etc/nginx/sites-enabled/winning-predictions
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx

sudo systemctl restart "${SERVICE_NAME}"

if [[ "${ENABLE_TLS}" == "1" ]]; then
  sudo certbot --nginx -d "${API_DOMAIN}" --redirect --non-interactive --agree-tos -m "${LETSENCRYPT_EMAIL}"
fi

sudo systemctl --no-pager --full status "${SERVICE_NAME}" || true
REMOTE

echo "==> Deploy finished."
if [[ "${ENABLE_TLS}" == "1" ]]; then
  echo "Health check: https://${API_DOMAIN}/verify/health"
else
  echo "Health check: http://${API_DOMAIN}/verify/health"
fi
