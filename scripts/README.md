# scripts/ — 通用脚本库

本目录是 **可被任意仓库复用的通用脚本库**（被 GitHub Actions workflow 调用，也可本地直接执行）。
在 workflow 中先 `actions/checkout` 本仓库，再 `chmod +x` 后调用脚本即可。

## 约定（Conventions）

- 命名：`<领域>_<动作>.sh`，不含流程序号（如 step1/step2），便于在任意流程中组合复用。
- 配置：全部通过**环境变量**传入；常用参数支持位置参数覆盖。
- 日志：`LOG_DIR`（默认 `./logs`），每个脚本自动写 `$LOG_DIR/<脚本名>.log` 与 `$LOG_DIR/<脚本名>.status`（`SUCCESS` / `FAILED`）。
- 退出码：`0` 成功，非 `0` 失败；失败原因写在日志 `RESULT=FAILED reason=...` 行。
- 容错：所有网络请求带 `--max-time`，缺变量/缺文件先校验再请求，不打印密钥明文。
- 公共函数：`scripts/lib/common.sh`（日志/状态、URL 规范化、CF Access 请求头）。

## Vault 系列

| 脚本 | 作用 | 关键环境变量 | 位置参数 |
|---|---|---|---|
| `vault_health_check.sh` | 探活 `/v1/sys/health`，校验 HTTP 200 + `sealed=false` | `VAULT_EXT_URL`, `VAULT_SEC_ID`, `VAULT_SECRET` | — |
| `vault_jwt_login.sh` | GitHub OIDC JWT（`audience=vault-ci`）→ `/v1/auth/jwt/login` → token 落盘 | `VAULT_EXT_URL`, `VAULT_ROLE`(默认 `github-runneraction`), `VAULT_TOKEN_FILE`, `VAULT_JWT_AUDIENCE` | `[role]` |
| `vault_read_secret.sh` | 用 token 读 KV2 路径，**只打印 key 名** | `VAULT_EXT_URL`, `VAULT_SECRET_PATH`(默认 `kv/data/logswrite`), `VAULT_TOKEN_FILE` | `[kv/data/<path>]` |
| `vault_report.sh` | 汇总各脚本日志与状态 → 摘要 + 完整报告 | `REPORT_SCRIPTS`(空格分隔脚本名列表), `REPORT_TITLE` | — |

> `VAULT_SEC_ID` / `VAULT_SECRET` 是 **Cloudflare Access Service Token**（Vault 外部域名在 Cloudflare Access 保护之后），
> 所有请求需带 `CF-Access-Client-Id` / `CF-Access-Client-Secret` 头，`lib/common.sh` 的 `curl_opts` 已统一处理。

### 组合示例（workflow 片段）

```yaml
permissions:
  id-token: write   # vault_jwt_login.sh 取 OIDC JWT 必需
  contents: read
steps:
  - uses: actions/checkout@<sha>
  - run: |
      ./scripts/vault_health_check.sh
      ./scripts/vault_jwt_login.sh
      ./scripts/vault_read_secret.sh
      ./scripts/vault_report.sh
```

## 通用工具

| 脚本 | 作用 | 环境变量 |
|---|---|---|
| `telegram_notify.sh` | 发 Telegram 文本消息 + 可选文档（`telegram_notify.sh "<message>" [file]`） | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
