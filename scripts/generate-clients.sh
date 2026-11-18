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
# 生成目录中的 analysis_options.yaml 不由 build_runner 产生，而是从
# pandora_actions/tool/templates/generated_analysis_options.yaml 原样复制。
#
# 用法（Git Bash / WSL / Linux）：
#   ./scripts/generate-clients.sh
#
# 若 flutter 不在 PATH 上：
#   FLUTTER_BIN=/e/flutter/bin/flutter ./scripts/generate-clients.sh
#
# 脚本会用所选 Flutter 同一 SDK 的 Dart 执行 build_runner，不会退回 PATH
# 上的另一个 dart。解析真实路径与 Windows shim 需要 Python 3；可用 PYTHON_BIN
# 指定解释器，默认依次寻找 python3/python。
#
# 见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md 决策 D6。

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONTRACT_SRC="${REPO_ROOT}/pandora_server/openapi.json"
CLIENT_DIR="${REPO_ROOT}/pandora_actions"
CONTRACT_DST="${CLIENT_DIR}/openapi/openapi.json"
GENERATED_DIR="${CLIENT_DIR}/lib/core/api/generated"
GENERATED_ANALYSIS_TEMPLATE="${CLIENT_DIR}/tool/templates/generated_analysis_options.yaml"
GENERATED_ANALYSIS="${GENERATED_DIR}/analysis_options.yaml"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"

PYTHON_BIN="${PYTHON_BIN:-}"
is_python3() {
  command -v "$1" >/dev/null 2>&1 &&
    "$1" -c 'import sys; raise SystemExit(sys.version_info < (3, 10))' >/dev/null 2>&1
}
if [ -z "${PYTHON_BIN}" ]; then
  # Prefer the actual Python installation over Windows Store's python3 alias.
  for candidate in python python3; do
    if is_python3 "${candidate}"; then
      PYTHON_BIN="${candidate}"
      break
    fi
  done
fi
if [ -z "${PYTHON_BIN}" ] || ! is_python3 "${PYTHON_BIN}"; then
  echo "!! 需要可运行的 Python 3.10+；可用 PYTHON_BIN 指定真实解释器路径。" >&2
  exit 1
fi

RESOLVE_FILE="$(mktemp "${TMPDIR:-/tmp}/pandora-flutter.XXXXXX")"
trap 'rm -f "${RESOLVE_FILE}"' EXIT

if ! "${PYTHON_BIN}" - "${FLUTTER_BIN}" >"${RESOLVE_FILE}" <<'PY'
import os
import re
import shutil
import sys
from pathlib import Path


def fail(message):
    print(f"!! {message}", file=sys.stderr)
    raise SystemExit(2)


def windows_path(value):
    """Accept the /e/flutter/... form commonly used in Git Bash."""
    if os.name != "nt":
        return value
    match = re.fullmatch(r"/([A-Za-z])/(.*)", value)
    if match:
        return f"{match.group(1).upper()}:/{match.group(2)}"
    match = re.fullmatch(r"/cygdrive/([A-Za-z])/(.*)", value)
    if match:
        return f"{match.group(1).upper()}:/{match.group(2)}"
    return value


requested = windows_path(sys.argv[1])
if "/" in requested or "\\" in requested:
    candidate = Path(requested).expanduser()
    if not candidate.is_absolute():
        candidate = Path.cwd() / candidate
else:
    found = shutil.which(requested)
    if not found:
        fail(f"找不到 Flutter：{requested!r}；请加入 PATH，或用 FLUTTER_BIN 指定完整路径。")
    candidate = Path(found)

# Git Bash wants the extensionless shell shim when both shim and .bat exist.
if os.name == "nt" and candidate.suffix.lower() in (".bat", ".cmd"):
    shell_shim = candidate.with_suffix("")
    if shell_shim.is_file():
        candidate = shell_shim

try:
    flutter = candidate.resolve(strict=True)
except (OSError, RuntimeError) as exc:
    fail(f"无法解析 Flutter 可执行文件 {candidate}：{exc}")

if not flutter.is_file():
    fail(f"Flutter 不是可执行文件：{flutter}")
if os.name != "nt" and not os.access(flutter, os.X_OK):
    fail(f"Flutter 不可执行：{flutter}")

bin_dir = flutter.parent
if os.name == "nt":
    names = ("dart.exe", "dart", "dart.bat")
    cache_names = ("dart.exe", "dart")
else:
    names = ("dart", "dart.exe")
    cache_names = ("dart", "dart.exe")

# Only inspect the selected SDK: sibling binaries first, then its cache.
candidates = [bin_dir / name for name in names]
candidates += [bin_dir / "cache" / "dart-sdk" / "bin" / name for name in cache_names]

dart = None
checked = []
for path in candidates:
    try:
        resolved = path.resolve(strict=True)
    except (OSError, RuntimeError):
        checked.append(str(path))
        continue
    checked.append(str(resolved))
    if not resolved.is_file():
        continue
    if os.name != "nt" and not os.access(resolved, os.X_OK):
        continue
    dart = resolved
    break

if dart is None:
    fail(
        "找不到与所选 Flutter 同 SDK 的 Dart；不会退回 PATH 上的另一个 dart。\n"
        f"  Flutter: {flutter}\n"
        "  已查找：\n  " + "\n  ".join(checked)
    )

# Write LF even on Windows so bash `read` does not keep a CR byte.
sys.stdout.buffer.write(f"{flutter.as_posix()}\n{dart.as_posix()}\n".encode("utf-8"))
PY
then
  echo "!! 解析 Flutter/Dart 失败；未同步契约，也未生成客户端。" >&2
  exit 1
fi

{
  IFS= read -r FLUTTER_BIN
  IFS= read -r DART_BIN
} < "${RESOLVE_FILE}"

if [ ! -f "${GENERATED_ANALYSIS_TEMPLATE}" ]; then
  echo "!! 缺少生成目录分析配置模板：${GENERATED_ANALYSIS_TEMPLATE}" >&2
  echo "   请从版本库恢复该模板；analysis_options.yaml 不由生成器自动创建。" >&2
  exit 1
fi

echo "==> Flutter: ${FLUTTER_BIN}"
if ! "${FLUTTER_BIN}" --version; then
  echo "!! Flutter 版本检查失败：${FLUTTER_BIN}" >&2
  exit 1
fi

echo "==> Dart: ${DART_BIN}"
if ! "${DART_BIN}" --version; then
  echo "!! Dart 版本检查失败：${DART_BIN}" >&2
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
"${FLUTTER_BIN}" pub get --enforce-lockfile >/dev/null
"${DART_BIN}" run build_runner build

if [ ! -d "${GENERATED_DIR}" ] || ! find "${GENERATED_DIR}" -type f -name "*.dart" -print -quit | grep -q .; then
  echo "!! 生成目录中没有 Dart 文件：${GENERATED_DIR}" >&2
  echo "   检查 build.yaml 的 input_folder / output_folder 配置及构建日志。" >&2
  exit 1
fi

echo "==> 写入生成目录分析配置"
mkdir -p "${GENERATED_DIR}"
cp "${GENERATED_ANALYSIS_TEMPLATE}" "${GENERATED_ANALYSIS}"

if [ ! -f "${GENERATED_ANALYSIS}" ]; then
  echo "!! 生成目录缺少 analysis_options.yaml：${GENERATED_ANALYSIS}" >&2
  exit 1
fi

echo "==> 完成。生成的文件："
find "${GENERATED_DIR}" \( -name "*.dart" -o -name "analysis_options.yaml" \) | sed 's|^|    |'

echo ""
echo "注意：生成的代码是契约的派生物，不要手工修改。"
echo "      契约变更后重新运行本脚本。"
