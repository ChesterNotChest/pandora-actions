#!/usr/bin/env bash
#
# 导出 OpenAPI 契约到 openapi.json。
#
# 契约由控制器代码派生 —— 本脚本只是把它取下来存档，绝不手工维护第二份定义。
# 导出的 openapi.json 需要提交版本库，这样接口变更能在代码评审中被看见。
#
# 用法（Git Bash / WSL / Linux）：
#   ./scripts/export-openapi.sh
#
# 前置：数据库可用（见 README 的环境变量一节）。
#
# 见 openspec/changes/bootstrap-scaffold/design.md 决策 D6。

set -euo pipefail

PORT="${SERVER_PORT:-8080}"
BASE_URL="http://localhost:${PORT}"
CONTRACT_URL="${BASE_URL}/v3/api-docs"
OUTPUT="openapi.json"
LOG="target/openapi-export.log"
MAX_WAIT=120

cd "$(dirname "$0")/.."

# ⚠️ 不在这里起服务：
#   原实现用 `mvnw spring-boot:run` 起一个临时实例，但那个生命周期会跑
#   test-compile，而增量编译在重编 PermissionService 时会先删掉上次生成的
#   合成类 $1 又不重建它 —— 结果是服务起来了、接口却在首次调用时抛
#   NoClassDefFoundError: PermissionService$1。契约导出恰好会碰遍所有接口，
#   于是每一次导出都撞上它。
#
#   改为：本机已有服务在跑就直接取（开发时的常态，改完接口热重启即可）；
#   否则构建 jar 再跑，绕开 spring-boot:run 的生命周期。
if curl -sf -o /dev/null "${BASE_URL}/actuator/health" 2>/dev/null; then
  echo "==> 复用已在运行的服务（${BASE_URL}）"
  APP_PID=""
else
  echo "==> 构建可执行 jar（日志：${LOG}）"
  mkdir -p target
  # maven.test.skip：跳过测试的编译与执行。契约导出不需要测试，
  # 而 surefire 在离线环境下可能缺依赖，平白挡住导出。
  ./mvnw -B package -Dmaven.test.skip=true >> "${LOG}" 2>&1

  JAR="$(ls -1 target/server-*.jar | grep -v '\.original$' | head -1)"
  if [ -z "${JAR}" ]; then
    echo "!! 没找到可执行 jar，构建输出尾部：" >&2
    tail -40 "${LOG}" >&2
    exit 1
  fi

  echo "==> 启动服务（${JAR}）"
  java -jar "${JAR}" >> "${LOG}" 2>&1 &
  APP_PID=$!
fi

cleanup() {
  if [ -n "${APP_PID}" ] && kill -0 "${APP_PID}" 2>/dev/null; then
    echo "==> 停止服务"
    kill "${APP_PID}" 2>/dev/null || true
    wait "${APP_PID}" 2>/dev/null || true
  fi
}
trap cleanup EXIT

echo "==> 等待服务就绪（最多 ${MAX_WAIT}s）"
for i in $(seq 1 "${MAX_WAIT}"); do
  if curl -sf -o /dev/null "${BASE_URL}/actuator/health" 2>/dev/null; then
    echo "    就绪（${i}s）"
    break
  fi
  if [ -n "${APP_PID}" ] && ! kill -0 "${APP_PID}" 2>/dev/null; then
    echo "!! 服务已退出，日志尾部：" >&2
    tail -40 "${LOG}" >&2
    exit 1
  fi
  sleep 1
  if [ "${i}" -eq "${MAX_WAIT}" ]; then
    echo "!! 等待超时，日志尾部：" >&2
    tail -40 "${LOG}" >&2
    exit 1
  fi
done

echo "==> 拉取契约"
curl -sf "${CONTRACT_URL}" -o "${OUTPUT}.tmp"

# 后处理：让契约变更在 git diff 中可读，并剔除环境相关的字段。
# 若本机有 python 则处理，没有则原样保存（契约本身仍是有效的）。
if command -v python >/dev/null 2>&1; then
  python - "${OUTPUT}.tmp" "${OUTPUT}" <<'PY'
import json, sys

src, dst = sys.argv[1], sys.argv[2]
with open(src, encoding='utf-8') as f:
    spec = json.load(f)

# 剔除 servers。
# springdoc 默认把「当前请求的地址」写进契约，开发机上即为
# http://localhost:8080。契约要提交进版本库并用于生成两端客户端，
# 固化开发机地址会让生成的客户端指向错误目标。
# 服务端地址由部署环境决定，客户端应在运行时配置 baseUrl。
# 注：此处删除是确定性的。CI 侧由 scripts/check-contract-drift.sh 取
#     /v3/api-docs 后与已提交的契约比对，比对器（scripts/contract-diff.dart）
#     同样剔除 servers 再逐键对照，因此这一段不会在 CI 里被报成契约漂移。
spec.pop('servers', None)

with open(dst, 'w', encoding='utf-8') as f:
    json.dump(spec, f, ensure_ascii=False, indent=2, sort_keys=True)
PY
  rm -f "${OUTPUT}.tmp"
else
  mv "${OUTPUT}.tmp" "${OUTPUT}"
  echo "    提示：未找到 python，契约未美化、servers 未剔除"
fi

echo "==> 已导出：${OUTPUT}"
echo "    接口数：$(python -c "import json;print(len(json.load(open('${OUTPUT}',encoding='utf-8')).get('paths',{})))" 2>/dev/null || echo '?')"
