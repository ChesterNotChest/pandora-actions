#!/usr/bin/env bash
#
# Facility A: MySQL Performance Schema and HikariCP collection for the backend load
# test. Entry point for both the capture and the three mechanical checks named in
# openspec/changes/archive/2026-12-20-add-load-test-mysql-hikari/test-plan.md.
#
#   bash performance/database.sh build
#   bash performance/database.sh calibrate            # 1～5 人试跑，实际取 2 人
#   bash performance/database.sh measure              # 10、30、50 人
#   bash performance/database.sh mysql-preflight <采集目录>...
#   bash performance/database.sh mysql <采集目录>...
#   bash performance/database.sh pool <采集目录>...
#   bash performance/database.sh publish <试跑> <正式运行>
#   bash performance/database.sh render
#
# A capture directory is `performance/.database/<run>/<vu>`. The base images, the
# fixture, the request mix and the window layout come from performance/runtime/; the
# overlay in performance/mysql/compose.yaml changes only test parameters.
set -euo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1

base=performance/runtime
overlay=performance/mysql
out=performance/.database
management_port=9280
# The 30 VU cold burst measured 10846 statements/s (seed excluded); a doubled 5 s
# interval needs 108460 entries, so the formal default is 200000. The transaction peak
# was 240/s (2400 needed), so 50000 keeps more than an order of magnitude of headroom.
# Raise them with PERF_* only in the disposable test instance if a tier says so.
statements_history=${PERF_STATEMENTS_HISTORY_LONG_SIZE:-200000}
transactions_history=${PERF_TRANSACTIONS_HISTORY_LONG_SIZE:-50000}

dc() {
  docker compose -p "$PROJECT" -f "$base/compose.yaml" -f "$overlay/compose.yaml" "$@"
}

absolute() {
  if command -v cygpath >/dev/null; then cygpath -am "$1"; else realpath "$1"; fi
}

# One tier: fresh MySQL, fresh application, one traffic run, one sampling process.
measure() (
  vu=$1
  root=$out/$run/$vu
  mkdir -p "$root"
  export PROJECT="database-$run-$vu"
  FIXTURE_PASSWORD=$(openssl rand -hex 24)
  COLLECTOR_PASSWORD=$(openssl rand -hex 24)
  export FIXTURE_PASSWORD COLLECTOR_PASSWORD
  export DB_INIT TRAFFIC_DIR OUT PERF_MANAGEMENT_PORT PERF_STATEMENTS_HISTORY_LONG_SIZE \
    PERF_TRANSACTIONS_HISTORY_LONG_SIZE
  DB_INIT=$(absolute "$overlay/init.sh")
  TRAFFIC_DIR=$(absolute "$overlay")
  OUT=$(absolute "$root")
  PERF_MANAGEMENT_PORT=$management_port
  PERF_STATEMENTS_HISTORY_LONG_SIZE=$statements_history
  PERF_TRANSACTIONS_HISTORY_LONG_SIZE=$transactions_history
  trap 'dc down -v' EXIT

  bash "$overlay/prepare.sh"

  # Loopback-only is a property of the bound socket, not of the interface list: the
  # application shares the disposable database's network namespace, so /proc/net/tcp
  # is read directly instead of trusting `ip address` naming.
  dc exec -T app sh -c 'cat /proc/net/tcp /proc/net/tcp6 2>/dev/null | awk "NR>1 {print \$2, \$4}"' \
    | { echo "port management $management_port"; echo "port server 8080"; cat; } \
    > "$root/network.txt"
  docker image inspect --format '{{.Id}} {{.RepoTags}}' \
    mysql:8.4 pandora-runtime-load pandora-runtime-probe > "$root/images.txt"
  dc exec -T app sh -c 'tr "\0" " " </proc/1/cmdline; echo' > "$root/cmdline.txt"
  # The pool limits are the ones the prod profile declares; preflight compares them
  # with the runtime value the Actuator gauge reports.
  sed -n '/^  datasource:/,/^  jpa:/p' pandora_server/src/resources/application-prod.yml \
    | tr -d ' ' \
    | grep -E '^(maximum-pool-size|minimum-idle|connection-timeout|pool-name):' \
    | tr ':' '=' > "$root/profile.txt"

  dc exec -T app sh -c 'export TZ=UTC; iostat -dx -t 5' > "$root/iostat.txt" 2>"$root/iostat.log" &
  iostat_pid=$!
  dc run --rm --no-deps -T --entrypoint python load -u /mysql/sample.py run \
    > "$root/sample.log" 2>&1 &
  sampler_pid=$!

  for _ in {1..30}; do
    [ -s "$root/pool.csv" ] && break
    kill -0 "$sampler_pid" 2>/dev/null || { cat "$root/sample.log"; exit 1; }
    sleep 1
  done
  test -s "$root/pool.csv"

  dc run --rm --no-deps -T --entrypoint python load -u /mysql/traffic.py "$vu"
  touch "$root/stop"
  wait "$sampler_pid"
  kill "$iostat_pid" 2>/dev/null || true
  wait "$iostat_pid" 2>/dev/null || true

  dc run --rm --no-deps -T --entrypoint python load -u /mysql/explain.py > "$root/explain.log" 2>&1
)

action=${1:-}
check=
if [[ ${2:-} == --live ]]; then
  check=$action
  case "$check" in
    mysql-preflight) action=calibrate ;;
    mysql|pool) action=measure ;;
    *) exit 2 ;;
  esac
fi
case "$action" in
  build)
    bash performance/runtime.sh build
    ;;
  calibrate|measure)
    endpoint=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
    case "$endpoint" in
      unix:///*|npipe:////./pipe/*) ;;
      *) echo 'Local Docker socket required' >&2; exit 2 ;;
    esac
    run=$(date -u +%Y%m%dt%H%M%Sz)
    echo "$run"
    mkdir -p "$out/$run"
    git rev-parse HEAD > "$out/$run/version.txt"
    # The measured service is the packaged jar, not the tooling commit. Calibration
    # and measurement may run from different collector commits, so the evidence
    # validates that they used the same jar hash and the same service source tree.
    jar=pandora_server/target/server-1.0.0.jar
    test -f "$jar"
    {
      echo "service_jar_name=$(basename "$jar")"
      echo "service_jar_sha256=$(sha256sum "$jar" | cut -d' ' -f1)"
      echo "service_source_tree=$(git rev-parse HEAD:pandora_server)"
    } > "$out/$run/service.txt"
    if [[ $action == calibrate ]]; then
      measure 2
    else
      if [[ -n $check ]]; then tiers=(10 30 50 100 200); else tiers=("${@:2}"); fi
      if [[ ${#tiers[@]} -eq 0 ]]; then tiers=(10 30 50 100 200); fi
      for vu in "${tiers[@]}"; do measure "$vu"; done
    fi
    if [[ -n $check ]]; then python "$overlay/report.py" "$check" "$out/$run"; fi
    ;;
  mysql-preflight|mysql|pool|publish|render)
    shift
    python "$overlay/report.py" "$action" "$@"
    ;;
  *)
    echo 'usage: database.sh build|calibrate|measure|mysql-preflight|mysql|pool|publish|render' >&2
    exit 2
    ;;
esac
