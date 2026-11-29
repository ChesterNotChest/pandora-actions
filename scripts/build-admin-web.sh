#!/usr/bin/env bash
#
# 构建管理端 Web 产物，并部署到服务端的静态资源目录。
#
# 用法（Git Bash / WSL / Linux）：
#   ./scripts/build-admin-web.sh
# Windows 推荐从仓库根运行 python scripts/ci/run_checks.py frontend-build。
# 直接在 Git Bash 中调用时，PYTHON_BIN 须指向可用的 Python 3，避免系统占位程序。
#
# 若 flutter 不在 PATH 上，用环境变量指定：
#   FLUTTER_BIN=/e/flutter/bin/flutter ./scripts/build-admin-web.sh
#
# ⚠️ 两个参数不可省略，原因见 pandora_actions/README.md。
#
# 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/tasks.md 第 8 组。

set -euo pipefail

# ⚠️ Git Bash（MSYS2）会把 /admins/ 这样的参数当成 POSIX 路径，自动转换成
#    Windows 路径 —— 结果是 --base-href 收到 "E:/Program Files/Git/admins/"，
#    构建直接失败。
#
#    该变量只被 MSYS2/Git Bash 读取，在 Linux 上是空操作，
#    因此无条件设置即可（Jenkins 上不受影响）。
#
#    注：这个坑的方向和常见情况相反 —— 它只在 Windows 本地出现，
#    CI 上正常。所以症状是「CI 能过、本地跑不了」。
export MSYS_NO_PATHCONV=1

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# 参数自动转换已关闭；Windows 原生 Python 不能使用 /e/... 这样的 MSYS 路径。
# Git Bash 与原生工具都接受 E:/...；Linux 上没有 cygpath，保持原路径。
if command -v cygpath >/dev/null 2>&1; then
  REPO_ROOT="$(cygpath -m "${REPO_ROOT}")"
fi

# 管理端挂载路径 —— 必须与 pandora_server 中 AdminWebConfig.ADMIN_PATH 一致。
# 两者成对修改：改这里必须改那里，反之亦然。
ADMIN_BASE_HREF="/admins/"

CLIENT_DIR="${REPO_ROOT}/pandora_actions"
# ⚠️ 路径是 src/resources 而非 src/main/resources —— 服务端使用非标准 Maven
#    布局，资源根为 src/resources（见 design.md 决策 D3）。
TARGET_DIR="${REPO_ROOT}/pandora_server/src/resources/static/admins"
ENTRYPOINT="lib/main_admin.dart"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
# 接受两种情况：
#   ① 在 PATH 上的命令名        → command -v 能解析（Jenkins/Linux 的情形）
#   ② 一个存在的完整路径         → Windows 下 Flutter 是 .bat，
#                                  Git Bash 的 command -v 认不出来，
#                                  但完整路径依然可以直接执行
if ! command -v "${FLUTTER_BIN}" >/dev/null 2>&1 && [ ! -f "${FLUTTER_BIN}" ]; then
  echo "!! 找不到 flutter（试过：${FLUTTER_BIN}）" >&2
  echo "   请将它加入 PATH，或用 FLUTTER_BIN 指定完整路径，例如：" >&2
  echo "   FLUTTER_BIN=/e/flutter/bin/flutter $0" >&2
  exit 1
fi

# 与 Flutter 来自同一 SDK；仅配置 FLUTTER_BIN 的环境也可运行预算门禁。
if [ -z "${DART_BIN:-}" ]; then
  if command -v dart >/dev/null 2>&1; then
    DART_BIN="dart"
  else
    FLUTTER_EXECUTABLE="$(command -v "${FLUTTER_BIN}" || printf '%s' "${FLUTTER_BIN}")"
    DART_BIN="$(dirname "${FLUTTER_EXECUTABLE}")/dart"
    if [ ! -f "${DART_BIN}" ]; then
      DART_BIN="${DART_BIN}.bat"
    fi
  fi
fi
if ! command -v "${DART_BIN}" >/dev/null 2>&1 && [ ! -f "${DART_BIN}" ]; then
  echo "!! 找不到 Dart：${DART_BIN}；请通过 DART_BIN 指定 Flutter SDK 中的 Dart。" >&2
  exit 1
fi

echo "==> 构建管理端 Web 产物"
cd "${CLIENT_DIR}"
BACKEND_DEFINES=()
if [ -n "${PANDORA_API_BASE_URL:-}" ]; then
  BACKEND_DEFINES+=("--dart-define=PANDORA_API_BASE_URL=${PANDORA_API_BASE_URL}")
fi
"${FLUTTER_BIN}" build web \
  --release \
  -t "${ENTRYPOINT}" \
  --base-href="${ADMIN_BASE_HREF}" \
  --no-web-resources-cdn \
  "${BACKEND_DEFINES[@]}"

if [ ! -f "build/web/index.html" ]; then
  echo "!! 构建产物缺失：build/web/index.html" >&2
  exit 1
fi

PYTHON_BIN="${PYTHON_BIN:-python3}"
echo "==> 生成首屏字体与本地按需分片"
"${PYTHON_BIN}" "${REPO_ROOT}/scripts/prepare_web_fonts.py" --web-dir build/web --flutter-bin "${FLUTTER_BIN}"
"${PYTHON_BIN}" "${REPO_ROOT}/scripts/prepare_web_fonts.py" --web-dir build/web --check --flutter-bin "${FLUTTER_BIN}"

echo "==> 校验产物不含外部运行时依赖"
# 这是本项目的一条硬约束：内网环境下 Google 域名不可达，
# 产物中若残留运行时引用会导致应用无法启动或中文显示为豆腐块。
if grep -q 'useLocalCanvasKit":true' build/web/flutter_bootstrap.js 2>/dev/null; then
  echo "    CanvasKit 已本地化 ✓"
else
  echo "!! flutter_bootstrap.js 中 useLocalCanvasKit 不为 true —— CanvasKit 仍会走 CDN" >&2
  exit 1
fi

if [ -f build/web/web-fonts.json ]; then
  echo "    中文字体已内嵌 ✓"
else
  echo "!! 产物中找不到内嵌中文字体清单 —— 内网环境下中文将显示为豆腐块" >&2
  exit 1
fi

echo "==> 部署到 ${TARGET_DIR}"
PYTHON_BIN="${PYTHON_BIN:-python3}"
echo "==> 生成并校验 HTTP 预压缩资源与校验清单"
"${PYTHON_BIN}" "${REPO_ROOT}/scripts/precompress_admin_web.py" --web-dir build/web --version
"${DART_BIN}" run tool/check_entrypoint_isolation.dart
"${DART_BIN}" run tool/check_web_release.dart --build-dir build/web --base-href "${ADMIN_BASE_HREF}"

rm -rf "${TARGET_DIR}"
mkdir -p "${TARGET_DIR}"
cp -r build/web/. "${TARGET_DIR}/"
"${PYTHON_BIN}" "${REPO_ROOT}/scripts/precompress_admin_web.py" --web-dir "${TARGET_DIR}" --check

echo "==> 完成。产物大小：$(du -sh "${TARGET_DIR}" | cut -f1)"
echo "    该目录已被 .gitignore 忽略，不会进入版本库。"
