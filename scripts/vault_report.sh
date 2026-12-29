#!/usr/bin/env bash
# vault_report.sh — 汇总各脚本 *.log / *.status，生成 Telegram 摘要 + 完整报告
#
# 用法:
#   REPORT_SCRIPTS="vault_health_check vault_jwt_login vault_read_secret" ./scripts/vault_report.sh
# 环境变量:
#   LOG_DIR         日志目录（默认 ./logs）
#   REPORT_SCRIPTS  按顺序参与汇总的脚本名列表（空格分隔）
#   REPORT_TITLE    报告标题（默认 Vault Test Report）
# 产出:
#   $LOG_DIR/summary.txt            单行摘要（%0A 换行，可直接给 telegram_notify.sh）
#   $LOG_DIR/vault_test_report.txt  完整报告（含每步日志）
set -uo pipefail

LOG_DIR="${LOG_DIR:-logs}"
mkdir -p "${LOG_DIR}"
REPORT_TITLE="${REPORT_TITLE:-Vault Test Report}"
REPORT_SCRIPTS="${REPORT_SCRIPTS:-vault_health_check vault_jwt_login vault_read_secret}"
SUMMARY_FILE="${LOG_DIR}/summary.txt"
REPORT_FILE="${LOG_DIR}/vault_test_report.txt"

status_of() {
  local f="${LOG_DIR}/$1.status"
  if [ -f "${f}" ]; then cat "${f}"; else echo "SKIPPED"; fi
}

OVERALL="SUCCESS"
for s in ${REPORT_SCRIPTS}; do
  [ "$(status_of "$s")" = "SUCCESS" ] || OVERALL="FAILED"
done

# --- Telegram 摘要（单行，%0A 换行） ---
{
  printf "🔔 %s: %s%%0A" "${REPORT_TITLE}" "${OVERALL}"
  for s in ${REPORT_SCRIPTS}; do
    printf -- "- %s: %s%%0A" "$s" "$(status_of "$s")"
  done
  printf -- "- Time(UTC): %s" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "${SUMMARY_FILE}"

# --- 完整报告 ---
{
  echo "=== ${REPORT_TITLE} ==="
  echo "Timestamp (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Overall: ${OVERALL}"
  for s in ${REPORT_SCRIPTS}; do
    printf -- "- %-22s : %s\n" "$s" "$(status_of "$s")"
  done
  echo ""
  for s in ${REPORT_SCRIPTS}; do
    echo "---------------- ${s}.log ----------------"
    if [ -f "${LOG_DIR}/${s}.log" ]; then
      cat "${LOG_DIR}/${s}.log"
    else
      echo "(no log - script not executed)"
    fi
    echo ""
  done
} > "${REPORT_FILE}"

echo "Report written: ${REPORT_FILE} ($(wc -c < "${REPORT_FILE}") bytes)"
echo "Summary: $(cat "${SUMMARY_FILE}")"
exit 0
