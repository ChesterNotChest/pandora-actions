#!/usr/bin/env bash
# Unified CLI entry for the full native JMeter performance plan.
# It only opens/runs performance/gui/完整性能测试.jmx in non-GUI mode; the plan's
# native setUp/tearDown own the one-MySQL + one-backend container lifecycle.
set -euo pipefail
cd "$(dirname "$0")/.."

jmeter_dir="$PWD/outputs/tools/apache-jmeter-5.6.3/bin"

native_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$1"
  else
    printf '%s' "$1"
  fi
}

windows_path() {
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -w "$1"
  else
    printf '%s' "$1"
  fi
}

action=${1:-}
case "$action" in
  build)
    bash performance/runtime.sh build
    ;;
  run)
    plan="$PWD/performance/gui/完整性能测试.jmx"
    if [[ ! -f "$plan" ]]; then
      echo "missing unified plan: $plan" >&2
      exit 2
    fi
    jmeter_bin="${JMETER_BIN:-}"
    if [[ -z "$jmeter_bin" ]]; then
      if [[ -f "$jmeter_dir/jmeter.bat" ]]; then
        jmeter_bin="$jmeter_dir/jmeter.bat"
      elif [[ -f "$jmeter_dir/jmeter" ]]; then
        jmeter_bin="$jmeter_dir/jmeter"
      else
        echo 'Apache JMeter 5.6.3 is required (set JMETER_BIN or provide outputs/tools/apache-jmeter-5.6.3)' >&2
        exit 2
      fi
    fi
    run_id=$(date -u +%Y%m%dt%H%M%SZ)
    run_dir="$PWD/outputs/load-test/cli/$run_id"
    mkdir -p "$run_dir"
    props="$run_dir/session.properties"
    jtl="$run_dir/results.jtl"
    log="$run_dir/jmeter.log"
    printf 'guiRepo=%s\nguiRunDir=%s\nguiJtl=%s\n' \
      "$(native_path "$PWD")" "$(native_path "$run_dir")" "$(native_path "$jtl")" > "$props"
    echo "Unified JMeter plan: $plan"
    echo "Run directory: $run_dir"
    # jmeter.bat uses JMETER_BIN for its own bin directory; hide the lookup variable
    # from the child process after resolving the executable path above.
    unset JMETER_BIN
    set +e
    if [[ "$jmeter_bin" == *.bat || "$jmeter_bin" == *.cmd ]]; then
      if command -v cmd.exe >/dev/null 2>&1; then
        MSYS_NO_PATHCONV=1 cmd.exe /d /c "$(windows_path "$jmeter_bin")" \
          -n -t "$(windows_path "$plan")" -q "$(windows_path "$props")" -j "$(windows_path "$log")"
      else
        "$jmeter_bin" -n -t "$plan" -q "$props" -j "$log"
      fi
    else
      "$jmeter_bin" -n -t "$plan" -q "$props" -j "$log"
    fi
    jmeter_status=$?
    set -e
    python_bin="${PYTHON_BIN:-}"
    if [[ -z "$python_bin" ]]; then
      if command -v python >/dev/null 2>&1 && python --version >/dev/null 2>&1; then
        python_bin=python
      elif command -v python3 >/dev/null 2>&1 && python3 --version >/dev/null 2>&1; then
        python_bin=python3
      else
        echo 'python is required to validate unified run results' >&2
        exit 2
      fi
    fi
    if "$python_bin" performance/business-flows/checks.py unified-run --run "$run_dir"; then
      check_status=0
    else
      check_status=$?
      echo "Unified CLI result validation failed; raw evidence kept at $run_dir" >&2
    fi
    if [[ $jmeter_status -ne 0 ]]; then
      exit "$jmeter_status"
    fi
    exit "$check_status"
    ;;
  render)
    python performance/report.py
    ;;
  *)
    echo 'usage: performance/load.sh build|run|render' >&2
    echo '  run executes the complete native plan performance/gui/完整性能测试.jmx (all 10/30/50/100/200 tiers).' >&2
    echo '  setUp/tearDown manage the single MySQL + single backend container pair.' >&2
    echo '  Original per-item scripts (auth-tasks.sh/office.sh/runtime.sh/database.sh) remain for targeted checks.' >&2
    exit 2
    ;;
esac
