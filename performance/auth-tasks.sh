#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  build)
    mvn -f pandora_server/pom.xml -DskipTests package
    ;;
  calibrate|measure|publish)
    python performance/auth-tasks/run.py "$@"
    if [[ ${1:-} == publish ]]; then
      python performance/auth-tasks/report.py render
    fi
    ;;
  render)
    python performance/auth-tasks/report.py render
    ;;
  login-batch|auth-me-probe|task-default|task-filter|task-deep|task-full|task-stable-early|task-invalidated-recompute|task-index-miss|task-calendar-full|task-calendar-stable|task-calendar-changed)
    python performance/auth-tasks/report.py "$1"
    ;;
  *)
    echo "usage: auth-tasks.sh build|calibrate|measure|publish <calibrate-run> <measure-run>|render|<check-label>" >&2
    exit 2
    ;;
esac
