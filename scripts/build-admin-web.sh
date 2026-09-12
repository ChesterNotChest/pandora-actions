#!/usr/bin/env bash
#
# 构建管理端 Web 产物，并部署到服务端的静态资源目录。
#
# 用法（Git Bash / WSL / Linux）：
#   ./scripts/build-admin-web.sh
#
# 若 flutter 不在 PATH 上，用环境变量指定：
#   FLUTTER_BIN=/e/flutter/bin/flutter ./scripts/build-admin-web.sh
#
# ⚠️ 两个参数不可省略，原因见 pandora_actions/README.md。
#
# 见 openspec/changes/bootstrap-scaffold/tasks.md 第 8 组。

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

# 管理端挂载路径 —— 必须与 pandora_server 中 AdminWebConfig.ADMIN_PATH 一致。
# 两者成对修改：改这里必须改那里，反之亦然。
ADMIN_BASE_HREF="/admins/"

CLIENT_DIR="${REPO_ROOT}/pandora_actions"
# ⚠️ 路径是 src/resources 而非 src/main/resources —— 服务端使用非标准 Maven
#    布局，资源根为 src/resources（见 design.md 决策 D3）。
TARGET_DIR="${REPO_ROOT}/pandora_server/src/resources/static/admins"
ENTRYPOINT="lib/main_admin.dart"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
if ! command -v "${FLUTTER_BIN}" >/dev/null 2>&1; then
  echo "!! 找不到 flutter（试过：${FLUTTER_BIN}）" >&2
  echo "   请将它加入 PATH，或用 FLUTTER_BIN 环境变量指定完整路径，例如：" >&2
  echo "   FLUTTER_BIN=/e/flutter/bin/flutter $0" >&2
  exit 1
fi

echo "==> 构建管理端 Web 产物"
cd "${CLIENT_DIR}"
"${FLUTTER_BIN}" build web \
  -t "${ENTRYPOINT}" \
  --base-href="${ADMIN_BASE_HREF}" \
  --no-web-resources-cdn

if [ ! -f "build/web/index.html" ]; then
  echo "!! 构建产物缺失：build/web/index.html" >&2
  exit 1
fi

echo "==> 校验产物不含外部运行时依赖"
# 这是本项目的一条硬约束：内网环境下 Google 域名不可达，
# 产物中若残留运行时引用会导致应用无法启动或中文显示为豆腐块。
if grep -q 'useLocalCanvasKit":true' build/web/flutter_bootstrap.js 2>/dev/null; then
  echo "    CanvasKit 已本地化 ✓"
else
  echo "!! flutter_bootstrap.js 中 useLocalCanvasKit 不为 true —— CanvasKit 仍会走 CDN" >&2
  exit 1
fi

if [ -f build/web/assets/assets/fonts/NotoSansSC-VF.ttf ]; then
  echo "    中文字体已内嵌 ✓"
else
  echo "!! 产物中找不到内嵌中文字体 —— 内网环境下中文将显示为豆腐块" >&2
  exit 1
fi

echo "==> 部署到 ${TARGET_DIR}"
rm -rf "${TARGET_DIR}"
mkdir -p "${TARGET_DIR}"
cp -r build/web/. "${TARGET_DIR}/"

echo "==> 完成。产物大小：$(du -sh "${TARGET_DIR}" | cut -f1)"
echo "    该目录已被 .gitignore 忽略，不会进入版本库。"
