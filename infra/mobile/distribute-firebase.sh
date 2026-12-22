#!/usr/bin/env bash
set -euo pipefail

APK_PATH="${APK_PATH:?Defina APK_PATH com o caminho do APK}"
FIREBASE_APP_ID="${FIREBASE_APP_ID:-1:121656480060:android:b25f900477434cd8cece39}"
TESTER_GROUPS="${TESTER_GROUPS:-testers}"
RELEASE_NOTES="${RELEASE_NOTES:-Build $(date +%Y-%m-%d)}"

if ! command -v firebase >/dev/null 2>&1; then
  echo "firebase CLI not found. Install with: npm install -g firebase-tools" >&2
  exit 1
fi

if [[ ! -f "${APK_PATH}" ]]; then
  echo "APK not found: ${APK_PATH}" >&2
  exit 1
fi

firebase appdistribution:distribute "${APK_PATH}" \
  --app "${FIREBASE_APP_ID}" \
  --groups "${TESTER_GROUPS}" \
  --release-notes "${RELEASE_NOTES}"
