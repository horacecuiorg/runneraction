#!/usr/bin/env bash
set -e

TELEGRAM_BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-}"
TELEGRAM_CHAT_ID="${TELEGRAM_CHAT_ID:-}"
MESSAGE="${1:-"Notification from GitHub Actions"}"
REPORT_FILE="${2:-}"

if [ -z "${TELEGRAM_BOT_TOKEN}" ] || [ -z "${TELEGRAM_CHAT_ID}" ]; then
  echo "[WARNING] Telegram token or chat ID is missing, skipping notification."
  exit 0
fi

echo "Sending text message to Telegram..."
curl -s --max-time 10 -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d "chat_id=${TELEGRAM_CHAT_ID}" \
  -d "text=${MESSAGE}" || true

if [ -n "${REPORT_FILE}" ] && [ -f "${REPORT_FILE}" ]; then
  echo "Sending document file ${REPORT_FILE} to Telegram..."
  curl -s --max-time 15 -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendDocument" \
    -F "chat_id=${TELEGRAM_CHAT_ID}" \
    -F "document=@${REPORT_FILE}" \
    -F "caption=📄 Detailed Report File" || true
fi

echo "Telegram notification completed."
