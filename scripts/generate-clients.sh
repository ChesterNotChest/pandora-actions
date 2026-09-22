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
# 见 openspec/changes/bootstrap-scaffold/design.md 决策 D6。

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

# ⚠️ 先清掉 build_runner 的缓存图（.dart_tool/build）再生成 —— 这一步不能省。
#
#    实测：缓存还在时，即便 openapi/openapi.json 的内容已经变了，build_runner
#    也判定「无需重建」，打印 "wrote 0 outputs" 就返回 —— 生成器一次都没跑，
#    产物还是上一次的。而症状与「生成成功」一模一样：退出码 0、文件列表照常
#    打印、最后一行仍是「完成」。契约变更后重新生成正是本脚本的唯一用途，
#    所以这里无条件清一次：多花约三十秒，换「跑过就真的生成过」。
#
#    注：build.yaml 里已声明 sources 包含 openapi/**，但缓存图的失效判定
#    并不随该文件的内容变化 —— 故不能指望它。
dart run build_runner clean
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
