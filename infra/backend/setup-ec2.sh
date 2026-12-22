#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "This script must be run as root (sudo)." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

apt-get -o DPkg::Lock::Timeout=120 update -y
apt-get -o DPkg::Lock::Timeout=120 install -y --no-install-recommends \
  openjdk-21-jre-headless \
  nginx \
  certbot \
  python3-certbot-nginx \
  postgresql-client \
  curl \
  ca-certificates

if ! id -u winning >/dev/null 2>&1; then
  useradd --system --user-group --home /opt/winning-predictions --shell /usr/sbin/nologin winning
fi

install -d -o winning -g winning -m 750 /opt/winning-predictions
install -d -o root -g root -m 750 /etc/winning-predictions

systemctl enable nginx
systemctl start nginx

echo "EC2 bootstrap completed."
