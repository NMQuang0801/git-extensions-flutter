#!/usr/bin/env bash
# BOUNDARY: Telegram notify after CI build. Secrets come from env, never from repo.
# Required: TELEGRAM_BOT_TOKEN, TELEGRAM_CHAT_ID
set -euo pipefail

if [[ -z "${TELEGRAM_BOT_TOKEN:-}" || -z "${TELEGRAM_CHAT_ID:-}" ]]; then
  echo "Skip Telegram notify: TELEGRAM_BOT_TOKEN / TELEGRAM_CHAT_ID not set"
  exit 0
fi

PLATFORM="${PLATFORM:-unknown}"
STATUS="${STATUS:-unknown}"
RUN_URL="${RUN_URL:-}"
DOWNLOAD_URL="${DOWNLOAD_URL:-}"
FILE_PATH="${FILE_PATH:-}"
COMMIT_SHA="${GITHUB_SHA:-}"
SHORT_SHA="${COMMIT_SHA:0:7}"

TEXT=$(cat <<EOF
Git Extensions Flutter — ${PLATFORM} build: ${STATUS}
Repo: ${GITHUB_REPOSITORY:-}
Ref: ${GITHUB_REF_NAME:-} (${SHORT_SHA})
Run: ${RUN_URL}
Download: ${DOWNLOAD_URL}
EOF
)

curl -sS -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d "chat_id=${TELEGRAM_CHAT_ID}" \
  --data-urlencode "text=${TEXT}" \
  -d "disable_web_page_preview=false" >/tmp/tg-msg.json

if [[ "${STATUS}" == "success" && -n "${FILE_PATH}" && -f "${FILE_PATH}" ]]; then
  curl -sS -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendDocument" \
    -F "chat_id=${TELEGRAM_CHAT_ID}" \
    -F "document=@${FILE_PATH}" \
    -F "caption=${PLATFORM} build file" >/tmp/tg-doc.json
fi

echo "Telegram notify done (${PLATFORM} / ${STATUS})"
