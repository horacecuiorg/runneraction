#!/usr/bin/env bash
# vault_jwt_login.sh — 用 GitHub OIDC JWT 登录 Vault，换取 client token
#
# 用法:
#   VAULT_EXT_URL=... VAULT_SEC_ID=... VAULT_SECRET=... ./scripts/vault_jwt_login.sh [role]
# 环境变量:
#   VAULT_EXT_URL      Vault 外部域名 / URL
#   VAULT_SEC_ID       Cloudflare Access Service Token ClientID（可选）
#   VAULT_SECRET       Cloudflare Access Service Token ClientSecret（可选）
#   VAULT_ROLE         JWT 角色名（默认 github-runneraction；位置参数可覆盖）
#   VAULT_JWT_AUDIENCE OIDC audience（默认 vault-ci）
#   VAULT_JWT          已获取的 JWT（不传则向 ACTIONS_ID_TOKEN_* 申请）
#   VAULT_TOKEN_FILE   token 落盘路径（默认 $LOG_DIR/.vault_token）
# 产出:
#   $LOG_DIR/<脚本名>.log / .status、token 文件（600 权限，不打印内容）
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/lib/common.sh"

CURL_TIMEOUT="${CURL_TIMEOUT:-15}"
VAULT_EXT_URL="$(normalize_url "${VAULT_EXT_URL:-}")"
VAULT_ROLE="${1:-${VAULT_ROLE:-github-runneraction}}"
VAULT_JWT_AUDIENCE="${VAULT_JWT_AUDIENCE:-vault-ci}"
VAULT_TOKEN_FILE="${VAULT_TOKEN_FILE:-${LOG_DIR}/.vault_token}"

log "=== Vault JWT Login ==="
log "Time: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
log "Role: ${VAULT_ROLE} (audience: ${VAULT_JWT_AUDIENCE})"

if [ -z "${VAULT_EXT_URL}" ]; then
  log "[ERROR] VAULT_EXT_URL is empty"
  log "RESULT=FAILED reason=missing_VAULT_EXT_URL"
  finish FAILED
fi

curl_opts "${VAULT_SEC_ID:-}" "${VAULT_SECRET:-}"

# --- 1) 获取 GitHub OIDC JWT ---
if [ -n "${VAULT_JWT:-}" ]; then
  log "OIDC JWT: provided via env"
else
  if [ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ] || [ -z "${ACTIONS_ID_TOKEN_REQUEST_TOKEN:-}" ]; then
    log "[ERROR] ACTIONS_ID_TOKEN_REQUEST_URL/TOKEN missing (workflow needs permissions: id-token: write)"
    log "RESULT=FAILED reason=missing_oidc_env"
    finish FAILED
  fi
  VAULT_JWT=$(curl -s --max-time 10 \
    -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
    "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=${VAULT_JWT_AUDIENCE}" | jq -r '.value // empty')
fi

if [ -z "${VAULT_JWT}" ] || [ "${VAULT_JWT}" = "null" ]; then
  log "[ERROR] failed to acquire GitHub OIDC JWT (audience=${VAULT_JWT_AUDIENCE})"
  log "RESULT=FAILED reason=jwt_request_failed"
  finish FAILED
fi
log "OIDC JWT acquired (${#VAULT_JWT} chars)"

# --- 2) Vault JWT login ---
LOGIN_PAYLOAD=$(jq -n --arg jwt "${VAULT_JWT}" --arg role "${VAULT_ROLE}" \
  '{jwt: $jwt, role: $role}')

LOGIN_RES=$(curl "${VAULT_CURL_OPTS[@]}" -X POST \
  -H "Content-Type: application/json" \
  -d "${LOGIN_PAYLOAD}" \
  "${VAULT_EXT_URL}/v1/auth/jwt/login") || LOGIN_RES=""

CLIENT_TOKEN=$(echo "${LOGIN_RES}" | jq -r '.auth.client_token // empty' 2>/dev/null || echo "")

if [ -z "${CLIENT_TOKEN}" ] || [ "${CLIENT_TOKEN}" = "null" ]; then
  log "[ERROR] Vault JWT login failed"
  log "Response (first 400 chars): $(echo "${LOGIN_RES}" | head -c 400)"
  log "RESULT=FAILED reason=login_failed"
  finish FAILED
fi

POLICIES=$(echo "${LOGIN_RES}" | jq -r '.auth.policies // [] | join(", ")' 2>/dev/null || echo "unknown")
TTL=$(echo "${LOGIN_RES}" | jq -r '.auth.lease_duration // "unknown"' 2>/dev/null || echo "unknown")
log "Vault token obtained (length ${#CLIENT_TOKEN}, ttl: ${TTL}s, policies: ${POLICIES})"

# --- 3) 保存 token（不写日志） ---
umask 077
printf '%s' "${CLIENT_TOKEN}" > "${VAULT_TOKEN_FILE}"
log "Token stored at ${VAULT_TOKEN_FILE} (value not printed)"

log "RESULT=SUCCESS"
finish SUCCESS
