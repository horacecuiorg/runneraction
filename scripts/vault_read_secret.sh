#!/usr/bin/env bash
# vault_read_secret.sh — 读取 Vault KV2 Secret（只打印 key 名，不打印 value）
#
# 用法:
#   ./scripts/vault_read_secret.sh [kv/data/<path>]
# 环境变量:
#   VAULT_EXT_URL      Vault 外部域名 / URL
#   VAULT_SEC_ID       Cloudflare Access Service Token ClientID（可选）
#   VAULT_SECRET       Cloudflare Access Service Token ClientSecret（可选）
#   VAULT_SECRET_PATH  要读取的路径（默认 kv/data/logswrite；位置参数可覆盖）
#   VAULT_TOKEN_FILE   由 vault_jwt_login.sh 写入的 token 文件
# 产出:
#   $LOG_DIR/<脚本名>.log / .status
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/common.sh"

CURL_TIMEOUT="${CURL_TIMEOUT:-15}"
VAULT_EXT_URL="$(normalize_url "${VAULT_EXT_URL:-}")"
VAULT_SECRET_PATH="${1:-${VAULT_SECRET_PATH:-kv/data/logswrite}}"
VAULT_TOKEN_FILE="${VAULT_TOKEN_FILE:-${LOG_DIR}/.vault_token}"

log "=== Vault Read Secret ==="
log "Time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
log "Path: ${VAULT_SECRET_PATH}"

if [ -z "${VAULT_EXT_URL}" ]; then
  log "[ERROR] VAULT_EXT_URL is empty"
  log "RESULT=FAILED reason=missing_VAULT_EXT_URL"
  finish FAILED
fi

if [ ! -s "${VAULT_TOKEN_FILE}" ]; then
  log "[ERROR] token file missing or empty: ${VAULT_TOKEN_FILE} (vault_jwt_login.sh 未成功?)"
  log "RESULT=FAILED reason=missing_token"
  finish FAILED
fi
TOKEN=$(cat "${VAULT_TOKEN_FILE}")

curl_opts "${VAULT_SEC_ID:-}" "${VAULT_SECRET:-}"

SECRET_RES=$(curl "${VAULT_CURL_OPTS[@]}" -X GET \
  -H "X-Vault-Token: ${TOKEN}" \
  "${VAULT_EXT_URL}/v1/${VAULT_SECRET_PATH}") || SECRET_RES=""

SECRET_KEYS=$(echo "${SECRET_RES}" | jq -r '.data.data | keys | join(", ")' 2>/dev/null || echo "")

if [ -z "${SECRET_KEYS}" ] || [ "${SECRET_KEYS}" = "null" ]; then
  log "[ERROR] secret read failed or empty"
  log "Response (first 400 chars): $(echo "${SECRET_RES}" | head -c 400)"
  log "RESULT=FAILED reason=read_failed"
  finish FAILED
fi

KEY_COUNT=$(echo "${SECRET_RES}" | jq -r '.data.data | keys | length' 2>/dev/null || echo "?")
log "Read OK: ${KEY_COUNT} key(s) found"
log "Keys (values NOT printed): ${SECRET_KEYS}"

log "RESULT=SUCCESS"
finish SUCCESS
