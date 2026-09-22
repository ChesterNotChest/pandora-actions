#!/usr/bin/env bash
#
# 校验已提交的 API 客户端与已提交的契约一致 —— 「契约更新后未重新生成客户端」的检出。
#
# 用法（仓库根，CI 与本地均可用）：
#   ./scripts/check-generated-clients.sh
#
# 判据（三条，任一不满足即失败）：
#   ① 生成器能跑通 —— 契约格式错误、生成器配置失效都会在这里现形
#   ② 生成器确实重新生成了，而不是命中缓存空转
#   ③ 重新生成的结果与已提交的生成物逐字节相同
#
# 【为什么比「生成前后」而不是比 git status】
#   git status 比的是「工作区 vs HEAD」：本地本来就有未提交改动时，它会报出与
#   本校验无关的差异。本校验要问的是「生成器现在会写出什么」，比生成前后，
#   本地与 CI 得到同一个答案。
#
# 【为什么只盯生成目录，不盯 openapi/ 下的契约副本】
#   那份副本是 gitignore 的中间件，新克隆的机器上根本不存在 —— 把它算进来，
#   第一次跑就会把「副本被创建」误报成漂移。
#
# 【为什么要断言生成器真的跑了】
#   生成器命中缓存时会打印 "wrote 0 outputs" 直接返回（原因与处置见
#   scripts/generate-clients.sh 里的说明），此时生成前后当然一模一样 ——
#   校验会在「一次都没跑」的情况下报绿。故这里要求生成器报告写出过文件：
#   拿不到这个证据就算失败。宁可多红一次，不要绿得没有依据。
#
# 见 openspec/specs/api-contract/ 的「两端由契约生成 API 客户端」。

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${REPO_ROOT}"

# 只比这份目录：它是契约的派生物，也正是要提交进版本库的那部分。
WATCH="pandora_actions/lib/core/api/generated"

# 逐文件的「路径 + 内容哈希」清单。
# 哈希用 git hash-object 而非 sha256sum：git 必然在（CI 与本地都要用它），
# 且 hash-object 会走 .gitattributes 的行尾规范化 —— 同一份内容，
# Windows（core.autocrlf=true）与 Linux 上得到同一个哈希，不会因换行符报假差异。
snapshot() {
  local f
  [ -d "${WATCH}" ] || return 0
  find "${WATCH}" -type f -print | LC_ALL=C sort | while IFS= read -r f; do
    printf '%s\t%s\n' "${f}" "$(git hash-object --path="${f}" -- "${f}")"
  done
}

BEFORE="$(snapshot)"

LOG="$(mktemp)"
BEFORE_LIST="$(mktemp)"
AFTER_LIST="$(mktemp)"
cleanup() { rm -f "${LOG}" "${BEFORE_LIST}" "${AFTER_LIST}"; }
trap cleanup EXIT

echo "==> 重跑客户端生成器（清缓存重建，约一分钟）"
if ! ./scripts/generate-clients.sh > "${LOG}" 2>&1; then
  echo "!! 契约链路断了 —— 生成器未能跑通。日志尾部：" >&2
  tail -40 "${LOG}" >&2
  echo "   见 openspec/specs/api-contract/ 的「链路失败阻断构建」。" >&2
  exit 1
fi

if ! grep -qE 'wrote [1-9][0-9]* outputs' "${LOG}"; then
  echo "!! 生成器报告没有写出任何文件 —— 本校验失去依据，按失败处理。日志尾部：" >&2
  tail -20 "${LOG}" >&2
  echo "   若日志里是 \"wrote 0 outputs\"，说明生成器命中了缓存没真跑，" >&2
  echo "   见 scripts/generate-clients.sh 里关于清除缓存图的说明。" >&2
  exit 1
fi

AFTER="$(snapshot)"

if [ "${BEFORE}" = "${AFTER}" ]; then
  echo "    生成物与契约一致 ✓（$(printf '%s\n' "${AFTER}" | grep -c . | tr -d ' ') 个文件逐字节相同）"
  exit 0
fi

echo "!! 契约变了而客户端没重新生成 —— 生成器现在写出的内容与已提交的不同：" >&2
printf '%s\n' "${BEFORE}" > "${BEFORE_LIST}"
printf '%s\n' "${AFTER}" > "${AFTER_LIST}"
awk -F'\t' '
  NR == FNR { if ($1 != "") { before[$1] = $2; seen[$1] = 1 } next }
            { if ($1 != "") { after[$1]  = $2; seen[$1] = 1 } }
  END {
    for (p in seen) {
      if (!(p in before))             printf "   + %s（生成器会新增）\n", p
      else if (!(p in after))         printf "   - %s（生成器不再产出）\n", p
      else if (before[p] != after[p]) printf "   ~ %s（生成器会改写）\n", p
    }
  }' "${BEFORE_LIST}" "${AFTER_LIST}" | sort >&2

echo "   处置：运行 ./scripts/generate-clients.sh，提交 pandora_actions/lib/core/api/generated/。" >&2
echo "   契约与客户端必须同行提交 —— 只改契约不重新生成，就是本次失败的原因。" >&2
echo "   参考（工作区 vs 已提交的差异统计）：" >&2
git --no-pager diff --stat -- "${WATCH}" >&2 || true
exit 1
