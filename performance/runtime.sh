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

action=${1:-}
check=
if [[ ${2:-} == --live ]]; then
  check=$action
  case "$check" in
    runtime-preflight) action=calibrate ;;
    http|jvm) action=measure ;;
    *) exit 2 ;;
  esac
fi
if [[ $action == build || $action == calibrate || $action == measure ]]; then
  endpoint=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
  case "$endpoint" in
    unix:///*|npipe:////./pipe/*) ;;
    *) echo 'Local Docker socket required' >&2; exit 2 ;;
  esac
fi

case "$action" in
  build)
    mvn -f pandora_server/pom.xml -DskipTests package
    # The probe base is overridable so a host without Docker Hub access can use a
    # real JDK 17 image that is already present, without inventing a different tag.
    docker build \
      --build-arg BASE_IMAGE="${PROBE_BASE_IMAGE:-maven:3.9.16-eclipse-temurin-17}" \
      --build-arg APT_PACKAGES="${PROBE_APT_PACKAGES:-sysstat iproute2}" \
      --build-arg APT_MIRROR="${PROBE_APT_MIRROR:-1}" \
      -t pandora-runtime-probe -f "$base/Probe.Dockerfile" "$base"
    docker build -t pandora-runtime-load -f "$base/Load.Dockerfile" outputs/tools
    ;;
  calibrate|measure)
    run=$(date -u +%Y%m%dt%H%M%Sz)
    echo "$run"
    mkdir -p "$out/$run"
    git rev-parse HEAD > "$out/$run/version.txt"
    if [[ $action = calibrate ]]; then
      measure 2
    else
      if [[ -n $check ]]; then tiers=(10 30 50 100 200); else tiers=("${@:2}"); fi
      if [[ ${#tiers[@]} -eq 0 ]]; then tiers=(10 30 50 100 200); fi
      for vu in "${tiers[@]}"; do measure "$vu"; done
    fi
    if [[ -n $check ]]; then python "$base/report.py" "$check" "$out/$run"; fi
    ;;
  runtime-preflight|http|jvm)
    python "$base/report.py" "$@"
    ;;
  *) echo 'usage: runtime.sh build|calibrate|measure|runtime-preflight|http|jvm' >&2; exit 2 ;;
esac
