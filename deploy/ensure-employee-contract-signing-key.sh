#!/usr/bin/env bash
# ───────────────────────────────────────────────────────────────
# 劳动合同上传凭据密钥：首次生成、持久复用。
#
# 部署初始化在分发配置、启动实例之前调用；两个入口共用本脚本：
#   - deploy/deploy-dev.sh → /opt/pandora/dev.env
#   - Jenkinsfile 生产部署 → $DEPLOY_DIR/ai.env
#
# 规则（backend--employee-contract / 上传凭据密钥首次生成并持久复用）：
#   - 字段非空且合法（≥32 字节、无空白）时原样保留，不覆盖；
#   - 缺失时追加；已存在空行时原位替换该行，不保留空行、不重复追加；
#   - 生成 32 字节密码学随机数（Base64 文本），其它配置行不动；
#   - 首次写入用 flock 互斥、临时文件原子替换，权限 600；
#   - 非空但非法、文件不可读/不可写时明确失败，不静默覆盖；
#   - 不把密钥打印到 stdout/stderr 或日志。
# ───────────────────────────────────────────────────────────────
set -Eeuo pipefail
umask 077

KEY_NAME=EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY

is_valid_key() {
  local value=$1
  [[ -n $value ]] || return 1
  [[ ${#value} -ge 32 ]] || return 1
  [[ $value != *[[:space:]]* ]]
}

read_key() {
  local env_file=$1
  grep -E "^${KEY_NAME}=" "$env_file" 2>/dev/null | tail -n1 | cut -d= -f2- || true
}

write_key() {
  local env_file=$1 value=$2 tmp
  tmp=$(mktemp "${env_file}.XXXXXX")
  chmod 600 "$tmp"
  awk -v key="$KEY_NAME" -v val="$value" '
    $0 ~ "^" key "=" { print key "=" val; seen = 1; next }
    { print }
    END { if (!seen) print key "=" val }
  ' "$env_file" > "$tmp"
  mv -f "$tmp" "$env_file"
  chmod 600 "$env_file"
}

ensure_employee_contract_signing_key() {
  local env_file=${1:?usage: ensure_employee_contract_signing_key <env-file>}
  [[ -f $env_file ]] || { echo "env file not found: $env_file" >&2; return 1; }
  [[ -r $env_file && -w $env_file ]] || { echo "env file not readable/writable: $env_file" >&2; return 1; }

  local existing
  existing=$(read_key "$env_file")

  if is_valid_key "$existing"; then
    return 0
  fi
  if [[ -n $existing ]]; then
    echo "${KEY_NAME} is present but invalid in ${env_file}; refusing to overwrite" >&2
    return 1
  fi

  # 并发首次初始化只保留一个最终生效值；flock 在所有部署目标（Linux）可用。
  local lock_file
  lock_file="${env_file}.employee-contract.lock"
  if ! command -v flock >/dev/null 2>&1; then
    echo "flock is required for first-time signing key initialization" >&2
    return 1
  fi
  exec 9>"$lock_file"
  flock 9

  # 锁后重读：并发者可能已写入同一值（含原位替换空行的情况）。
  existing=$(read_key "$env_file")
  if is_valid_key "$existing"; then
    return 0
  fi
  if [[ -n $existing ]]; then
    echo "${KEY_NAME} invalid under lock" >&2
    return 1
  fi

  local key
  key=$(openssl rand -base64 32 | tr -d '\r\n')
  is_valid_key "$key" || { echo "failed to generate signing key" >&2; return 1; }
  write_key "$env_file" "$key"
  echo "${KEY_NAME} generated and persisted in ${env_file}" >&2
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  ensure_employee_contract_signing_key "${1:-}"
fi
