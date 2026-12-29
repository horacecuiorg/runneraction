#!/usr/bin/env bash
# vault_health_check.sh — Vault 心跳探活（经 Cloudflare Access 外部域名）
#
# 环境变量:
#   VAULT_EXT_URL    Vault 外部域名 / URL（可省略 https://）
#   VAULT_SEC_ID     Cloudflare Access Service Token ClientID（可选）
#   VAULT_SECRET     Cloudflare Access Service Token ClientSecret（可选）
#   LOG_DIR          日志目录（默认 ./logs）
# 产出:
#   $LOG_DIR/<脚本名>.log / .status / .health.json
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/common.sh"

CURL_TIMEOUT="${CURL_TIMEOUT:-10}"
VAULT_EXT_URL="$(normalize_url "${VAULT_EXT_URL:-}")"

log "=== Vault Health Check ==="
log "Time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"

if [ -z "${VAULT_EXT_URL}" ]; then
  log "[ERROR] VAULT_EXT_URL is empty"
  log "RESULT=FAILED reason=missing_VAULT_EXT_URL"
  finish FAILED
fi
log "Vault URL: ${VAULT_EXT_URL}"

curl_opts "${VAULT_SEC_ID:-}" "${VAULT_SECRET:-}"

BODY="${LOG_DIR}/${SCRIPT_NAME}.health.json"
HTTP_CODE=$(curl "${VAULT_CURL_OPTS[@]}" -o "${BODY}" -w "%{http_code}" \
  "${VAULT_EXT_URL}/v1/sys/health") || HTTP_CODE="${HTTP_CODE:-000}"
log "HTTP_STATUS=${HTTP_CODE}"

if [ "${HTTP_CODE}" != "200" ]; then
  log "[ERROR] health endpoint returned HTTP ${HTTP_CODE}"
  log "Body (first 300 chars): $(head -c 300 "${BODY}" 2>/dev/null | tr '\n' ' ')"
  log "RESULT=FAILED reason=http_${HTTP_CODE}"
  finish FAILED
fi

# 注意: jq 中 false // "x" 会得到 "x"，不能直接用 // 默认值
SEALED=$(jq -r 'if has("sealed") then (.sealed|tostring) else "unknown" end' "${BODY}" 2>/dev/null || echo "unknown")
VERSION=$(jq -r '.version // "unknown"' "${BODY}" 2>/dev/null || echo "unknown")
log "vault_version=${VERSION} sealed=${SEALED}"

if [ "${SEALED}" != "false" ]; then
  log "[ERROR] Vault is sealed (sealed=${SEALED})"
  log "RESULT=FAILED reason=vault_sealed"
  finish FAILED
fi

log "RESULT=SUCCESS"
finish SUCCESS
