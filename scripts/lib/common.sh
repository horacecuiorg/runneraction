#!/usr/bin/env bash
# ============================================================
# scripts/lib/common.sh — 通用脚本库公共函数
#
# 被 scripts/vault_*.sh 等脚本 source 使用，提供：
#   - 统一日志/状态落盘（LOG_DIR/<脚本名>.log / .status）
#   - 统一 URL 规范化（自动补 https://）
#   - 统一 Cloudflare Access Service Token 请求头
#
# 约定：
#   LOG_DIR      日志目录（默认 ./logs）
#   CURL_TIMEOUT 单次 curl 超时秒数（默认 15）
# ============================================================

SCRIPT_NAME="${SCRIPT_NAME:-$(basename "$0" .sh)}"
LOG_DIR="${LOG_DIR:-logs}"
mkdir -p "${LOG_DIR}"
LOG_FILE="${LOG_DIR}/${SCRIPT_NAME}.log"
STATUS_FILE="${LOG_DIR}/${SCRIPT_NAME}.status"
: > "${LOG_FILE}"

log() { echo "$*" | tee -a "${LOG_FILE}"; }

# finish <SUCCESS|FAILED> — 写状态文件并返回对应退出码
finish() {
  echo "${1:-FAILED}" > "${STATUS_FILE}"
  [ "${1:-FAILED}" = "SUCCESS" ] && exit 0 || exit 1
}

# 把 hostname 或 URL 规范化为带 https:// 的地址
normalize_url() {
  local u="${1:-}"
  case "${u}" in
    http://*|https://*) echo "${u}" ;;
    "") echo "" ;;
    *) echo "https://${u}" ;;
  esac
}

# 构造 curl 基础参数（含 Cloudflare Access Service Token 头）
# 用法: curl_opts VAULT_SEC_ID VAULT_SECRET  → 结果放在数组 VAULT_CURL_OPTS
curl_opts() {
  local cid="${1:-}" csec="${2:-}"
  VAULT_CURL_OPTS=(-s --max-time "${CURL_TIMEOUT:-15}")
  if [ -n "${cid}" ] && [ -n "${csec}" ]; then
    VAULT_CURL_OPTS+=(-H "CF-Access-Client-Id: ${cid}" -H "CF-Access-Client-Secret: ${csec}")
  else
    log "[WARN] Cloudflare Access Service Token 未提供，请求可能被 403 拦截"
  fi
}
