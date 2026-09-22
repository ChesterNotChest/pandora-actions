#!/usr/bin/env bash
#
# 构建员工端 Web 产物 —— 只为持续集成校验自足约束而存在。
#
# 用法（仓库根）：
#   ./scripts/build-employee-web.sh
#
# 若 flutter 不在 PATH 上：
#   FLUTTER_BIN=/e/flutter/bin/flutter ./scripts/build-employee-web.sh
#
# ⚠️ 员工端的交付形态是 APK，不是 Web。本脚本产出 Web 形态，理由只有一个：
#    CI 里跑得起来。`flutter build apk` 需要 Android SDK，而 CI 镜像
#    （ci/Dockerfile 造的 Jenkins 镜像）里没有，且平台的镜像用的是那份 Dockerfile
#    的粘贴副本 —— 改仓库不生效，装不进去。
#
#    因此 CI 校验的是员工端【构建参数与资源】这一层：禁用 CDN、内嵌字体、
#    引擎本地化 —— 这三条约束都在 Dart 代码与构建参数里，两种形态同源；
#    **APK 打包这一层未在 CI 校验**。这一点写在 Jenkinsfile 的说明里，
#    不假装检过。
#
# 产物落在 pandora_actions/build/web-field/，不会拷进服务端资源目录 ——
# 服务端只发布管理端（见 scripts/build-admin-web.sh）。
#
# 见 openspec/specs/self-contained-build/。

set -euo pipefail

# 与 build-admin-web.sh 同理：Git Bash 会把类似 /admins/ 的参数当 POSIX 路径转换。
# 本脚本目前不带这类参数，仍然设上，免得将来加参数时踩同一个坑。
export MSYS_NO_PATHCONV=1

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLIENT_DIR="${REPO_ROOT}/pandora_actions"
ENTRYPOINT="lib/main_field.dart"
OUTPUT_REL="build/web-field"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
# 接受两种情况：① PATH 上的命令名（Jenkins/Linux）② 存在的完整路径（Windows 下是 .bat）
if ! command -v "${FLUTTER_BIN}" >/dev/null 2>&1 && [ ! -f "${FLUTTER_BIN}" ]; then
  echo "!! 找不到 flutter（试过：${FLUTTER_BIN}）" >&2
  echo "   请将它加入 PATH，或用 FLUTTER_BIN 指定完整路径。" >&2
  exit 1
fi

echo "==> 构建员工端 Web 产物（仅供 CI 自足校验）"
cd "${CLIENT_DIR}"

# 先删掉上一次的产物：留着旧文件会让外部域名扫描扫到上一次的残留，
# 结论就不再是「这一份产物」的结论了。
rm -rf "${OUTPUT_REL}"

"${FLUTTER_BIN}" build web \
  -t "${ENTRYPOINT}" \
  --no-web-resources-cdn \
  --output "${OUTPUT_REL}"

if [ ! -f "${OUTPUT_REL}/index.html" ]; then
  echo "!! 构建产物缺失：${OUTPUT_REL}/index.html" >&2
  exit 1
fi

echo "==> 完成：${CLIENT_DIR}/${OUTPUT_REL}（$(du -sh "${OUTPUT_REL}" | cut -f1)）"
