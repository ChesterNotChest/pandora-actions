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

echo "==> 构建管理端 Web 产物"
cd "${CLIENT_DIR}"

# ⚠️ 先删掉上一次的产物。与 build-employee-web.sh 同一个理由 —— 下面的断言读的是
#    【这个目录】的内容，而不是「这一次构建写了什么」—— 本目录还多两条：
#
#    ① 这个目录不是独占的。构建系统在 build/web/.last_build_id 里记「上一次往这里
#       写产物的是哪一份构建配置」，配置一变就按【路径字符串】清理上一份配置记过的
#       输出 —— 相对路径与绝对路径在它眼里是两个名字。人手跑的构建、--output 写法
#       不同的构建都可能写进同一个目录（实测：工作区的 outputs.json 里记着多个配置
#       的输出清单，管理端记绝对路径，--output 给相对路径的那份记相对路径）。
#    ② 判据只对【这一份产物】成立。旧文件留在原地会把「这一次没产出某个文件」盖住：
#       index.html 引用了不存在的脚本，而旧文件还在，断言照样通过。
#
#    清掉之后，目录内容与「这一次构建实际写了什么」一一对应，断言才立得住。
rm -rf build/web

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
#
# 这里做三条定点断言（改动构建参数会立刻在这里现形）。
# 完整的外部域名扫描在 scripts/check-self-contained.sh —— 由流水线的
# 「自足校验」阶段对这里产出的目录再跑一遍。

# ① index.html 引用的每一条本地资源都必须真实存在。
#    index.html 是入口：它引用的脚本少一个，浏览器里就是一块白屏，而构建本身
#    是成功的、上面那条「index.html 存在」的检查也照样通过。
missing_refs=""
# 取出引号里的值就用 sed 剥干净（attrib="value" → value）。别用参数展开只去掉闭引号 ——
# 开引号会留在值里，于是 "/admins/ 这样的站内绝对路径会被拿去当相对路径找，全是假报警。
refs="$(grep -oE '(src|href)="[^"]+"' build/web/index.html | sed -E 's/^[a-z]+="//; s/"$//' || true)"
for ref in ${refs}; do
  [ -n "${ref}" ] || continue
  case "${ref}" in
    # 绝对网址、协议相对网址、站内绝对路径（--base-href）、data: 与锚点都不是产物内的文件
    http://*|https://*|//*|/*|data:*|'#'*) continue ;;
  esac
  [ -f "build/web/${ref}" ] || missing_refs="${missing_refs} ${ref}"
done
if [ -n "${missing_refs}" ]; then
  echo "!! index.html 引用了产物中不存在的资源：${missing_refs}" >&2
  echo "   浏览器打开时会因缺文件而白屏，而构建本身不会报错。" >&2
  exit 1
fi
echo "    index.html 的引用在产物中都存在 ✓"

# ② 引导脚本既要存在，内容里本地渲染引擎也要是启用状态。
#    两者必须分成两条断言：原先是一条 `grep -q ... 2>/dev/null`，grep 把「文件不存在」
#    与「内容里没有这个键」变成同一种失败，读到的却只有「CanvasKit 仍会走 CDN」——
#    报的是内容问题，实际可能是文件根本没产出，排查方向被带偏。
if [ ! -f build/web/flutter_bootstrap.js ]; then
  echo "!! 产物中缺少引导脚本：build/web/flutter_bootstrap.js（index.html 末尾引用了它）" >&2
  exit 1
fi
if grep -q 'useLocalCanvasKit":true' build/web/flutter_bootstrap.js; then
  echo "    引导脚本存在，且 CanvasKit 已本地化 ✓"
else
  echo "!! flutter_bootstrap.js 中 useLocalCanvasKit 不为 true —— CanvasKit 仍会走 CDN" >&2
  exit 1
fi

# ③ 中文字体内嵌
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
