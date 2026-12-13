#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
base=performance/runtime
out=performance/.runtime
dc() { docker compose -p "$PROJECT" -f "$base/compose.yaml" "$@"; }

measure() (
  vu=$1
  root=$out/$run/$vu
  mkdir "$root"
  export PROJECT="runtime-$run-$vu" FIXTURE_PASSWORD
  FIXTURE_PASSWORD=$(openssl rand -hex 24)
  if command -v cygpath >/dev/null; then
    OUT=$(cygpath -am "$root")
  else
    OUT=$(realpath "$root")
  fi
  export OUT
  trap 'dc down -v' EXIT
  bash "$base/prepare.sh"
  dc exec -T app ip -brief address > "$root/network.txt"
  docker image inspect --format '{{.Id}} {{.RepoTags}}' \
    mysql:8.4 pandora-runtime-load pandora-runtime-probe > "$root/images.txt"
  dc exec -T app bash /probe/observe.sh >"$root/observe.log" 2>&1 &
  observer=$!
  for i in {1..30}; do
    if dc exec -T app ss -Hlnt 'sport = :9191' | grep -q 9191; then break; fi
    kill -0 "$observer" || { cat "$root/observe.log"; exit 1; }
    sleep 1
  done
  grep -q ',preflight,check,' "$root/jmx.csv"
  dc run --rm --no-deps -T load "$vu"
  wait "$observer"
)

case "${1:-}" in
  build)
    mvn -f pandora_server/pom.xml -DskipTests package
    docker build -t pandora-runtime-probe -f "$base/Probe.Dockerfile" "$base"
    docker build -t pandora-runtime-load -f "$base/Load.Dockerfile" "$base"
    ;;
  calibrate|measure)
    run=$(date -u +%Y%m%dt%H%M%Sz)
    echo "$run"
    mkdir -p "$out/$run"
    git rev-parse HEAD > "$out/$run/version.txt"
    if [[ $1 = calibrate ]]; then
      measure 2
    else
      for vu in 10 30 50; do measure "$vu"; done
    fi
    ;;
  runtime-preflight|http|jvm)
    python "$base/report.py" "$@"
    ;;
  *) echo 'usage: runtime.sh build|calibrate|measure|runtime-preflight|http|jvm' >&2; exit 2 ;;
esac
