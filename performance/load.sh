#!/usr/bin/env bash
# One-click local entry for the four performance changes.
# It never starts four application backends at once: each script stack is brought
# up, exercised and torn down before the next part starts. The MySQL facility
# overlay (prod profile, pool 30) and runtime dev profile (pool 10) stay unchanged.
set -euo pipefail
cd "$(dirname "$0")/.."

base=performance/runtime
load_out=performance/.runtime
db_name=pandora-performance-load-db
db_env="$load_out/load-db.env"
db_port="${DB_PORT:-3306}"

jmeter_dir="$PWD/outputs/tools/apache-jmeter-5.6.3/bin"
if [[ -z "${JMETER_BIN:-}" ]]; then
  if [[ "${OS:-}" == "Windows_NT" && -f "$jmeter_dir/jmeter.bat" ]]; then
    if command -v cygpath >/dev/null 2>&1; then
      export JMETER_BIN="$(cygpath -w "$jmeter_dir/jmeter.bat")"
    else
      export JMETER_BIN="$jmeter_dir/jmeter.bat"
    fi
  elif [[ -f "$jmeter_dir/jmeter" ]]; then
    export JMETER_BIN="$jmeter_dir/jmeter"
  fi
fi

local_docker() {
  endpoint=${DOCKER_HOST:-$(docker context inspect --format '{{.Endpoints.docker.Host}}')}
  case "$endpoint" in
    unix:///*|npipe:////./pipe/*) ;;
    *) echo 'Local Docker socket required' >&2; exit 2 ;;
  esac
}

db_running() {
  [[ "$(docker inspect -f '{{.State.Running}}' "$db_name" 2>/dev/null || true)" == "true" ]]
}

start_db() {
  mkdir -p "$load_out"
  if db_running; then
    return 0
  fi
  local_docker
  if [[ ! -f "$db_env" ]]; then
    cat > "$db_env" <<EOF
DB_HOST=127.0.0.1
DB_PORT=$db_port
DB_ADMIN_USER=root
DB_ADMIN_PASSWORD=
DB_USER=fixture
DB_PASSWORD=perf_local_fixture_password
EOF
  fi
  # shellcheck disable=SC1090
  source "$db_env"
  docker rm -f "$db_name" >/dev/null 2>&1 || true
  docker run -d --name "$db_name" \
    -p "127.0.0.1:${db_port}:3306" \
    -e MYSQL_ALLOW_EMPTY_PASSWORD=yes \
    -e MYSQL_ROOT_HOST=% \
    mysql:8.4 \
    --performance-schema=ON --innodb-buffer-pool-size=64M --skip-log-bin >/dev/null
  for _ in {1..90}; do
    if docker exec "$db_name" mysqladmin ping -h127.0.0.1 --silent >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  docker logs "$db_name" --tail 80
  exit 1
}

stop_db() {
  if db_running; then
    docker rm -f "$db_name" >/dev/null 2>&1 || true
  fi
}

host_env() {
  source "$db_env"
  export DB_HOST DB_PORT DB_ADMIN_USER DB_ADMIN_PASSWORD DB_USER DB_PASSWORD
  if [[ -z "${JMETER_BIN:-}" ]]; then
    echo 'JMETER_BIN is required (Apache JMeter 5.6.3)' >&2
    exit 2
  fi
}

action=${1:-}
case "$action" in
  build)
    bash performance/runtime.sh build
    ;;
  up)
    start_db
    ;;
  down)
    stop_db
    ;;
  run)
    trap 'stop_db' EXIT
    parts=${LOAD_PARTS:-"auth office runtime database"}
    batch="outputs/load-test/batch-$(date -u +%Y%m%dt%H%M%Sz)"
    mkdir -p "$batch"
    result=0
    printf 'part\texit\n' > "$batch/results.tsv"
    echo "Batch logs: $batch"
    for part in $parts; do
      echo "Starting $part (200-user scenarios)"
      if (
        case "$part" in
          auth) start_db && host_env && bash performance/auth-tasks.sh measure 200 ;;
          office) start_db && host_env && bash performance/office.sh measure 200 ;;
          runtime) stop_db && bash performance/runtime.sh measure 200 ;;
          database) stop_db && bash performance/database.sh measure 200 ;;
          *) echo "unknown LOAD_PARTS item: $part" >&2; exit 2 ;;
        esac
      ) > "$batch/$part.log" 2>&1; then
        code=0
      else
        code=$?
        result=1
      fi
      printf '%s\t%s\n' "$part" "$code" >> "$batch/results.tsv"
      echo "Finished $part: exit=$code; log=$batch/$part.log"
    done
    stop_db
    exit "$result"
    ;;
  render)
    python performance/report.py
    ;;
  *)
    echo 'usage: performance/load.sh build|up|down|run|render' >&2
    echo '  run executes auth -> office -> runtime -> database in one batch at the 200-person tier.' >&2
    echo '  LOAD_PARTS="auth office runtime database" can select a subset.' >&2
    exit 2
    ;;
esac
