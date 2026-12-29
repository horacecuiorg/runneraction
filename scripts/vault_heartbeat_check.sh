#!/usr/bin/env bash
set -e

VAULT_EXT_URL="${VAULT_EXT_URL:-}"
VAULT_SEC_ID="${VAULT_SEC_ID:-}"
VAULT_SECRET="${VAULT_SECRET:-}"

echo "=== Step 1: Vault Heartbeat Check ==="
echo "Vault External URL: ${VAULT_EXT_URL}"
if [ -z "${VAULT_EXT_URL}" ]; then
  echo "[ERROR] VAULT_EXT_URL is not set."
  exit 1
fi

HEALTH_RESPONSE=$(curl -s --max-time 10 -o /dev/null -w "%{http_code}" "${VAULT_EXT_URL}/v1/sys/health" || echo "000")
echo "Vault Health HTTP Status: ${HEALTH_RESPONSE}"

echo "=== Step 2: AppRole Login / Token Generation ==="
LOGIN_PAYLOAD=$(jq -n \
  --arg role_id "${VAULT_SEC_ID}" \
  --arg secret_id "${VAULT_SECRET}" \
  '{role_id: $role_id, secret_id: $secret_id}')

LOGIN_RES=$(curl -s --max-time 15 -X POST \
  -H "Content-Type: application/json" \
  -d "${LOGIN_PAYLOAD}" \
  "${VAULT_EXT_URL}/v1/auth/approle/login" || echo "failed")

CLIENT_TOKEN=$(echo "${LOGIN_RES}" | jq -r '.auth.client_token // empty' 2>/dev/null || echo "")

if [ -n "${CLIENT_TOKEN}" ] && [ "${CLIENT_TOKEN}" != "null" ]; then
  echo "AppRole Login Status: SUCCESS"
else
  echo "AppRole Login Status: FAILED"
  echo "Response: ${LOGIN_RES}"
  echo "VAULT_STATUS=CHECK FAILED (Health: ${HEALTH_RESPONSE}, Login: FAILED)"
  exit 2
fi

echo "=== Step 3: Test Reading a Secret from Vault ==="
SECRET_RES=$(curl -s --max-time 15 -X GET \
  -H "X-Vault-Token: ${CLIENT_TOKEN}" \
  "${VAULT_EXT_URL}/v1/kv/data/cloudflare/ServiceToken/vault" || echo "failed")

SECRET_KEYS=$(echo "${SECRET_RES}" | jq -r '.data.data | keys | join(", ")' 2>/dev/null || echo "none")

if [ -n "${SECRET_KEYS}" ] && [ "${SECRET_KEYS}" != "null" ] && [ "${SECRET_KEYS}" != "none" ]; then
  echo "Read Secret Status: SUCCESS"
  echo "Available Keys: ${SECRET_KEYS}"
  echo "VAULT_STATUS=SUCCESS (Health: ${HEALTH_RESPONSE}, Login: OK, Read Secret: OK [Keys: ${SECRET_KEYS}])"
  exit 0
else
  echo "Read Secret Status: FAILED or Empty"
  echo "Response: ${SECRET_RES}"
  echo "VAULT_STATUS=CHECK FAILED (Health: ${HEALTH_RESPONSE}, Login: OK, Read Secret: FAILED)"
  exit 3
fi
