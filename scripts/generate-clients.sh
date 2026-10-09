#!/usr/bin/env bash
#
# 从 OpenAPI 契约生成 API 客户端代码。
#
# 流程：
#   pandora_server/openapi.json      ← 契约的唯一真相来源（已提交版本库）
#            │ 拷贝
#            ▼
#   pandora_actions/openapi/openapi.json
#            │ build_runner
#            ▼
#   pandora_actions/lib/core/api/generated/    ← 生成的客户端（不手工修改）
#
# 用法（Git Bash / WSL / Linux）：
#   ./scripts/generate-clients.sh
#
# 若 flutter 不在 PATH 上：
#   FLUTTER_BIN=/e/flutter/bin/flutter ./scripts/generate-clients.sh
#
# 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 决策 D6。

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONTRACT_SRC="${REPO_ROOT}/pandora_server/openapi.json"
CLIENT_DIR="${REPO_ROOT}/pandora_actions"
CONTRACT_DST="${CLIENT_DIR}/openapi/openapi.json"
GENERATED_DIR="${CLIENT_DIR}/lib/core/api/generated"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
if ! command -v "${FLUTTER_BIN}" >/dev/null 2>&1; then
  echo "!! 找不到 flutter（试过：${FLUTTER_BIN}）" >&2
  echo "   请将它加入 PATH，或用 FLUTTER_BIN 环境变量指定完整路径。" >&2
  exit 1
fi

if [ ! -f "${CONTRACT_SRC}" ]; then
  echo "!! 契约不存在：${CONTRACT_SRC}" >&2
  echo "   请先运行 pandora_server/scripts/export-openapi.sh 导出契约。" >&2
  exit 1
fi

echo "==> 同步契约到客户端工程"
mkdir -p "$(dirname "${CONTRACT_DST}")"
cp "${CONTRACT_SRC}" "${CONTRACT_DST}"

echo "==> 生成 API 客户端"
cd "${CLIENT_DIR}"
"${FLUTTER_BIN}" pub get >/dev/null
dart run build_runner build --delete-conflicting-outputs

if [ ! -d "${GENERATED_DIR}" ] || [ -z "$(ls -A "${GENERATED_DIR}" 2>/dev/null)" ]; then
  echo "!! 生成目录为空：${GENERATED_DIR}" >&2
  echo "   检查 build.yaml 的 input_folder / output_folder 配置。" >&2
  exit 1
fi

echo "==> 完成。生成的文件："
find "${GENERATED_DIR}" -name "*.dart" | sed 's|^|    |'

echo ""
echo "注意：生成的代码是契约的派生物，不要手工修改。"
echo "      契约变更后重新运行本脚本。"
