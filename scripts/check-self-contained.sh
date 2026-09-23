#!/usr/bin/env bash
#
# 校验一份构建产物是否自足 —— 即：在无法访问外网的浏览器/设备上能否完整可用。
#
# 用法（仓库根，CI 与本地均可用）：
#   ./scripts/check-self-contained.sh <产物目录> [名称]
#
# 判据（任一不满足即失败，并指明具体文件）：
#   ① 外部域名引用扫描 —— 产物文本文件里出现的域名必须都在下方 ALLOW_HOSTS 清单内
#   ② 引导脚本里本地渲染引擎为启用状态（useLocalCanvasKit）
#   ③ 内嵌中文字体随产物分发
#   ④ 本地渲染引擎文件随产物分发（canvaskit/）
#   ⑤ index.html 引用的每一条本地资源都在产物里 ——「构建成功」不等于「产物自洽」
#
# 【为什么是清单（fail-closed）而不是黑名单】
# 规格要求是「产物中不含外部域名引用」。黑名单只挡得住已知的几个 CDN，挡不住
# 新引入的那个；而产物里天然存在两类【不是请求】的网址（见 ALLOW_HOSTS 的理由），
# 全量报错又会天天红。故取清单：清单内放行且逐条写明理由，清单外一律失败。
# 代价写在明处：Flutter 升级后若多出新的文档域名，构建会红一次，把域名加进
# 清单并写明理由即可 —— 宁可多问一句，不要漏放一个。
#
# 见 openspec/specs/self-contained-build/。

set -euo pipefail

DIR="${1:-}"
LABEL="${2:-产物}"

if [ -z "${DIR}" ]; then
  echo "用法：$0 <产物目录> [名称]" >&2
  exit 2
fi
if [ ! -d "${DIR}" ]; then
  echo "!! 产物目录不存在：${DIR}" >&2
  exit 2
fi

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${REPO_ROOT}"

# ═══════════════════════════════════════════════════════════════
# 域名清单 —— 本校验的全部判断力在这张表里，加一行请同时写明理由。
#
#   ① 引擎自带的 CDN 兜底基址。这两个字符串由 Flutter 引擎编译进产物，
#      删不掉，且【默认指向外网】：
#        www.gstatic.com    CanvasKit 渲染引擎的 CDN 基址
#        fonts.gstatic.com  字体回退服务的基址（缺字形时才会用到）
#      它们是否被【取用】由本脚本第 ②③ 步把关：useLocalCanvasKit 必须为 true
#      （于是走产物内的 canvaskit/ 分支），内嵌字体必须在产物里（于是不会走到
#      回退分支）。也就是说：这里放行的是「字符串在产物里」，不是「允许请求」。
#   ② 编译进引擎与产物里的文档出处（断言消息、HTML 注释、配置注释），
#      运行时不发起请求。
#   ③ 回环地址：本机调试的示例配置里会出现。
# ═══════════════════════════════════════════════════════════════
ALLOW_HOSTS="
www.gstatic.com
fonts.gstatic.com
flutter.dev
docs.flutter.dev
api.flutter.dev
dart.dev
github.com
wicg.github.io
web.dev
developer.mozilla.org
pub.dev
localhost
127.0.0.1
"

# 扫描时整份跳过的文件（按文件名）：
#   NOTICES —— Flutter 收集的第三方许可清单。里面几十个网址全是许可证正文里
#              的出处链接（apache.org / unicode.org / ietf.org …），不是运行时
#              引用，且随 Flutter 版本变动。它不参与运行，当成数据文件跳过。
SKIP_NAMES="NOTICES LICENSE COPYING"

echo "==> 自足校验：${LABEL}（${DIR}）"

FAIL=0

# ── ① 外部域名引用扫描 ────────────────────────────────────────
VIOL="$(mktemp)"
trap 'rm -f "${VIOL}"' EXIT

is_allowed() {
  local host="$1" a
  for a in ${ALLOW_HOSTS}; do
    [ "${host}" = "${a}" ] && return 0
  done
  return 1
}

is_skipped() {
  local base="$1" s
  for s in ${SKIP_NAMES}; do
    [ "${base}" = "${s}" ] && return 0
  done
  return 1
}

find "${DIR}" -type f -print0 | while IFS= read -r -d '' f; do
  # 二进制跳过：字体、wasm、png 里的字节序列不是「引用」，
  # 强行扫会从压缩数据里拼出大量假域名（实测：www.wencodeURIComponent 之类）。
  grep -Iq '' "${f}" 2>/dev/null || continue
  is_skipped "$(basename "${f}")" && continue

  {
    # 绝对网址：https://host 与 http://host
    grep -oE 'https?://[A-Za-z0-9._-]+' "${f}" 2>/dev/null | sed 's|^https\?://||'
    # 协议相对引用：只认紧跟引号或等号的 //host —— 否则 minified JS 里的除法、
    # 注释符 // 会拼出满屏假域名
    grep -oE '["'"'"'(=]//[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "${f}" 2>/dev/null \
      | sed -E 's|^["'"'"'(=]||'
  } | sort -u | while IFS= read -r host; do
    [ -z "${host}" ] && continue
    is_allowed "${host}" || echo "${f} → ${host}"
  done
done >> "${VIOL}" 2>/dev/null || true

if [ -s "${VIOL}" ]; then
  echo "!! 产物中出现清单外的域名（清单见本脚本 ALLOW_HOSTS，逐条写明理由）：" >&2
  sort -u "${VIOL}" | sed 's|^|   |' >&2
  echo "   若确认它不是运行时引用，把它加入 ALLOW_HOSTS 并写明理由。" >&2
  FAIL=1
else
  echo "    ① 外部域名引用：未发现清单外的域名 ✓"
fi

# ── ② 本地渲染引擎：引导脚本里必须为启用状态 ──────────────────
BOOTSTRAP="${DIR}/flutter_bootstrap.js"
if [ ! -f "${BOOTSTRAP}" ]; then
  echo "!! 找不到引导脚本：${BOOTSTRAP}" >&2
  FAIL=1
elif grep -q 'useLocalCanvasKit":true' "${BOOTSTRAP}"; then
  echo "    ② 本地渲染引擎：useLocalCanvasKit 为 true ✓"
else
  echo "!! 引导脚本里 useLocalCanvasKit 不为 true —— CanvasKit 仍会走 CDN，内网下白屏" >&2
  echo "   见 openspec/specs/self-contained-build/ 的「渲染引擎本地化」。" >&2
  FAIL=1
fi

# ── ③ 内嵌中文字体 ────────────────────────────────────────────
if [ -n "$(find "${DIR}" -name 'NotoSansSC*.ttf' -print -quit 2>/dev/null)" ]; then
  echo "    ③ 内嵌中文字体：在产物中 ✓"
else
  echo "!! 产物里找不到内嵌中文字体 —— 内网环境下中文将显示为豆腐块" >&2
  echo "   见 openspec/specs/self-contained-build/ 的「中文字体内嵌」。" >&2
  FAIL=1
fi

# ── ④ 本地渲染引擎文件随产物分发 ──────────────────────────────
if [ -n "$(find "${DIR}/canvaskit" -type f -print -quit 2>/dev/null)" ]; then
  echo "    ④ 本地渲染引擎文件：随产物分发 ✓"
else
  echo "!! 产物里没有 canvaskit/ 或它是空的 —— 引擎将只能从 CDN 取" >&2
  echo "   见 openspec/specs/self-contained-build/ 的「引擎资源随产物一同部署」。" >&2
  FAIL=1
fi

# ── ⑤ index.html 的每一条本地引用都在产物里 ────────────────────
# 前四条看的是「产物里有什么」，这一条看的是「入口要的东西在不在」。两者不等价：
# index.html 引用的脚本少一个，浏览器里就是一块白屏，而构建照样成功、前四条也
# 照样通过（缺的是 main.dart.js 一类的资源时，①②③④ 都不管）。
INDEX_HTML="${DIR}/index.html"
if [ ! -f "${INDEX_HTML}" ]; then
  echo "!! 找不到入口页面：${INDEX_HTML}" >&2
  FAIL=1
else
  MISSING_REFS=""
  # 用 sed 把 attrib="value" 剥成 value：只去闭引号会把开引号留在值里，
  # 于是站内绝对路径（--base-href）会被当成相对路径去找，全是假报警。
  REFS="$(grep -oE '(src|href)="[^"]+"' "${INDEX_HTML}" | sed -E 's/^[a-z]+="//; s/"$//' || true)"
  for ref in ${REFS}; do
    [ -n "${ref}" ] || continue
    case "${ref}" in
      # 绝对网址、协议相对网址、站内绝对路径（--base-href）、data: 与锚点都不是产物内的文件
      http://*|https://*|//*|/*|data:*|'#'*) continue ;;
    esac
    [ -f "${DIR}/${ref}" ] || MISSING_REFS="${MISSING_REFS} ${ref}"
  done
  if [ -n "${MISSING_REFS}" ]; then
    echo "!! index.html 引用了产物中不存在的资源：${MISSING_REFS}" >&2
    echo "   浏览器打开时会因缺文件而白屏，而构建本身不会报错。" >&2
    FAIL=1
  else
    echo "    ⑤ 入口页面的引用：都在产物里 ✓"
  fi
fi

if [ "${FAIL}" -ne 0 ]; then
  echo "!! 自足校验失败：${LABEL}" >&2
  exit 1
fi

echo "    自足校验通过：${LABEL}"
