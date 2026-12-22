#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="$(cd "${SCRIPT_DIR}/../../mobile" && pwd)"

IOS_EAS_PROFILE="${IOS_EAS_PROFILE:-production}"

if ! command -v eas >/dev/null 2>&1; then
  echo "eas-cli not found. Install with: npm install -g eas-cli" >&2
  exit 1
fi

echo "==> Building iOS IPA with EAS profile: ${IOS_EAS_PROFILE}"
cd "${MOBILE_DIR}"
eas build --platform ios --profile "${IOS_EAS_PROFILE}" --non-interactive
