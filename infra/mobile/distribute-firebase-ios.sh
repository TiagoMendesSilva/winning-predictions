#!/usr/bin/env bash
set -euo pipefail

IPA_PATH="${IPA_PATH:?Defina IPA_PATH com o caminho do IPA Ad Hoc}"
FIREBASE_IOS_APP_ID="${FIREBASE_IOS_APP_ID:?Defina FIREBASE_IOS_APP_ID com o App ID iOS do Firebase}"
TESTER_GROUPS="${TESTER_GROUPS:-testers}"
RELEASE_NOTES="${RELEASE_NOTES:-Build $(date +%Y-%m-%d)}"

if ! command -v firebase >/dev/null 2>&1; then
  echo "firebase CLI not found. Install with: npm install -g firebase-tools" >&2
  exit 1
fi

if [[ ! -f "${IPA_PATH}" ]]; then
  echo "IPA not found: ${IPA_PATH}" >&2
  exit 1
fi

firebase appdistribution:distribute "${IPA_PATH}" \
  --app "${FIREBASE_IOS_APP_ID}" \
  --groups "${TESTER_GROUPS}" \
  --release-notes "${RELEASE_NOTES}"
