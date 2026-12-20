#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
  build)
    mvn -f pandora_server/pom.xml -DskipTests package
    ;;
  calibrate|measure|publish)
    python performance/office/run.py "$@"
    if [[ ${1:-} == publish ]]; then
      python performance/office/report.py render
    fi
    ;;
  render)
    python performance/office/report.py render
    ;;
  journal-create|journal-update|journal-readback|notification-push-preflight|notifications-trigger|notifications-push-calibration|notifications-list|notification-unread-count|notifications-detail|notification-read|mixed)
    python performance/office/report.py "$1"
    ;;
  *)
    echo "usage: office.sh build|calibrate|measure|publish <calibrate-run> <measure-run>|render|journal-create|journal-update|journal-readback|notification-push-preflight|notifications-trigger|notifications-push-calibration|notifications-list|notification-unread-count|notifications-detail|notification-read|mixed" >&2
    exit 2
    ;;
esac
