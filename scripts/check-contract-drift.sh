#!/usr/bin/env bash
#
# 校验「服务端实现派生出的契约」与「已提交的契约文件」一致 —— 契约漂移的检出。
#
# 用法（仓库根，CI 与本地均可用）：
#   ./scripts/check-contract-drift.sh [jar 路径]
#
# 不传 jar 就取 pandora_server/target/server-*.jar —— 即打包阶段刚产出的那个。
#
# 判据：离线起 jar → 取 /v3/api-docs → 与 pandora_server/openapi.json 逐键比对。
#       有差异即失败，并列出差异。差异的读法见 scripts/contract-diff.dart。
#
# 【为什么离线起（不连数据库）】
#   本校验只关心契约。若它连不上库就起不来，就等于给 CI 加了一个 MySQL 依赖，
#   而那个库里没有本校验需要的任何信息。故显式关掉 Flyway、把 ddl-auto 从
#   validate 改掉、并让数据源连不上也不阻塞启动 —— 应用照常注册全部接口，
#   /v3/api-docs 与连库时逐键相同（已实测：与本机连库实例、与部署目标取到的
#   契约一致）。
#
# 【为什么在部署之前】
#   部署前失败 = 部署目标上仍是上一版可用容器，契约对不上的构建不会被推上去。
#   也刻意不从部署目标取契约来比 —— 那就只能在部署之后才跑了。
#
# 【端口】
#   用 18999 而非 8080：不碰开发时常用的端口。若该端口已有服务在听，
#   宁可失败也不与它比对 —— 否则校验的可能压根不是本次构建的契约。
#
# 见 openspec/specs/api-contract/ 的「契约链路纳入持续集成」。

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${REPO_ROOT}"

PORT="${CONTRACT_CHECK_PORT:-18999}"
BASE="http://127.0.0.1:${PORT}"
CONTRACT="pandora_server/openapi.json"
MAX_WAIT=90

# ── 前置：jar、java、curl、dart ────────────────────────────────
JAR="${1:-}"
if [ -z "${JAR}" ]; then
  JAR="$(ls -1 pandora_server/target/server-*.jar 2>/dev/null | grep -v '\.original$' | head -1 || true)"
fi
if [ -z "${JAR}" ] || [ ! -f "${JAR}" ]; then
  echo "!! 找不到可执行 jar（${JAR:-未指定}）—— 请先打包服务端，或把 jar 路径作为参数传入。" >&2
  exit 2
fi

if [ -n "${JAVA_HOME:-}" ] && [ -x "${JAVA_HOME}/bin/java" ]; then
  JAVA_BIN="${JAVA_HOME}/bin/java"
else
  JAVA_BIN=java
fi
command -v "${JAVA_BIN}" >/dev/null 2>&1 || {
  echo "!! 找不到 java（试过：${JAVA_BIN}）—— 起服务取契约需要 JDK。" >&2
  exit 2
}

command -v curl >/dev/null 2>&1 || {
  echo "!! 找不到 curl —— 取契约要用它。" >&2
  exit 2
}

# 比对器是 Dart 脚本（CI 镜像里没有 python，也没有 jq，但 Flutter 一定在）。
DART_BIN="${DART_BIN:-}"
if [ -z "${DART_BIN}" ]; then
  if command -v dart >/dev/null 2>&1; then
    DART_BIN=dart
  elif command -v flutter >/dev/null 2>&1; then
    # CI 镜像里 flutter 与 dart 同目录（/opt/flutter/bin）
    DART_BIN="$(dirname "$(command -v flutter)")/dart"
  fi
fi
if [ -z "${DART_BIN}" ] || ! command -v "${DART_BIN}" >/dev/null 2>&1; then
  echo "!! 找不到 dart —— 比对器是 scripts/contract-diff.dart。" >&2
  echo "   用 DART_BIN 指定完整路径，或把 Flutter 加入 PATH。" >&2
  exit 2
fi

LOG="$(mktemp)"
DOC="$(mktemp)"
APP_PID=""

cleanup() {
  if [ -n "${APP_PID}" ] && kill -0 "${APP_PID}" 2>/dev/null; then
    kill "${APP_PID}" 2>/dev/null || true
    wait "${APP_PID}" 2>/dev/null || true
  fi
  rm -f "${LOG}" "${DOC}"
}
trap cleanup EXIT

# ── 端口不能已被占用 ──────────────────────────────────────────
# --noproxy '*'：CI 容器里配了 http_proxy，不禁用的话连 127.0.0.1 也会走代理。
# --max-time   ：本机若有个连不上库的同端口实例，健康检查会挂住不回 ——
#                没有超时的 curl 会把整条校验永远吊在那里（已踩过）。
if curl -sf --max-time 3 --noproxy '*' -o /dev/null "${BASE}/actuator/health" 2>/dev/null; then
  echo "!! 端口 ${PORT} 上已有服务在响应 —— 本校验要自己起一个实例，不借用别人的：" >&2
  echo "   请先停掉它，或用 CONTRACT_CHECK_PORT 换一个端口。" >&2
  exit 2
fi

# ── 离线启动 ─────────────────────────────────────────────────
echo "==> 离线启动服务以取契约（端口 ${PORT}，不连数据库）"
"${JAVA_BIN}" -jar "${JAR}" \
  --server.port="${PORT}" \
  --server.ssl.enabled=false \
  --spring.flyway.enabled=false \
  --spring.jpa.hibernate.ddl-auto=none \
  --spring.jpa.database-platform=org.hibernate.dialect.MySQLDialect \
  --spring.jpa.properties.hibernate.boot.allow_jdbc_metadata_access=false \
  --spring.datasource.hikari.initialization-fail-timeout=-1 \
  --logging.level.root=INFO >> "${LOG}" 2>&1 &
APP_PID=$!

# ── 等就绪并取契约 ────────────────────────────────────────────
# 探的是 /v3/api-docs 本身，而不是 /actuator/health —— 两个原因：
#   ① 本校验要的就是它，取到即就绪，不必先问另一个端点；
#   ② 数据源连不上时健康检查是 DOWN（HTTP 503），拿它当就绪信号会永远等不到，
#      而契约与数据库无关，该端点照常 200。这也让「离线起」这条路径真正自洽。
# 每次请求都带 --max-time：没有它，一个不应答的请求就能把整条校验永远吊住
# （本机实测：同端口的旧实例让人等了几分钟，脚本既没进展也没失败）。
echo "==> 等待就绪并取契约（最多 ${MAX_WAIT}s）"
READY=0
for i in $(seq 1 "${MAX_WAIT}"); do
  if curl -sf --max-time 10 --noproxy '*' "${BASE}/v3/api-docs" -o "${DOC}" 2>/dev/null; then
    echo "    就绪（${i}s）"
    READY=1
    break
  fi
  if ! kill -0 "${APP_PID}" 2>/dev/null; then
    echo "!! 服务已退出，日志尾部：" >&2
    tail -40 "${LOG}" >&2
    exit 1
  fi
  sleep 1
done
if [ "${READY}" -ne 1 ]; then
  echo "!! ${MAX_WAIT}s 内没取到契约，日志尾部：" >&2
  tail -40 "${LOG}" >&2
  exit 1
fi

echo "==> 与已提交的契约（${CONTRACT}）比对"
set +e
"${DART_BIN}" "${REPO_ROOT}/scripts/contract-diff.dart" "${DOC}" "${CONTRACT}"
RC=$?
set -e

case "${RC}" in
  0)
    exit 0
    ;;
  1)
    echo "   处置：重新导出契约并提交 —— pandora_server/scripts/export-openapi.sh" >&2
    echo "   见 openspec/specs/api-contract/ 的「契约漂移被检出」。" >&2
    exit 1
    ;;
  *)
    echo "!! 比对器自身出错（退出码 ${RC}）—— 这不是契约漂移，是校验工具坏了。" >&2
    exit 1
    ;;
esac
