#!/usr/bin/env bash
# Run the formal backend suite against an isolated MySQL test schema.
#
# The Jenkins credential supplies DB credentials in PANDORA_CI_ENV.  The dev
# deployment SSH key is supplied by sshagent.  This helper opens a dedicated
# local tunnel on 13320 and does not reuse the dev job's 13319 tunnel/schema.
set -euo pipefail
set +x
umask 077

ROOT="${CI_REPO_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
SCHEMA="${MYSQL_TEST_SCHEMA:-pandora_test_formal}"
MIGRATION_SCHEMA="${MYSQL_TEST_MIGRATION_SCHEMA:-pandora_test_formal_case_migration}"
PORT="${MYSQL_TUNNEL_PORT:-13320}"
SSH_CONFIG="${MYSQL_TUNNEL_SSH_CONFIG:-/root/.ssh/pandora_dev.conf}"
SSH_HOST="${MYSQL_TUNNEL_HOST:-pandora-dev}"

require_test_schema() {
    case "$1" in
        pandora_test_*) ;;
        *) echo "Refusing non-test MySQL schema: $1" >&2; exit 2 ;;
    esac
    local suffix="${1#pandora_test_}"
    if [ -z "$suffix" ] || [[ "$suffix" == *[!A-Za-z0-9_]* ]]; then
        echo "Refusing unsafe MySQL schema name: $1" >&2
        exit 2
    fi
}
require_test_schema "$SCHEMA"
require_test_schema "$MIGRATION_SCHEMA"

temporary=$(mktemp -d /tmp/pandora-formal-ci.XXXXXX)
control="$temporary/ssh.sock"
environment="$temporary/environment"
cleanup() {
    case "$temporary" in
        /tmp/pandora-formal-ci.*) ;;
        *) echo "Refusing recursive cleanup outside the formal tmp prefix: $temporary" >&2; return 1 ;;
    esac
    ssh -F "$SSH_CONFIG" -S "$control" -O exit "$SSH_HOST" >/dev/null 2>&1 || true
    rm -rf -- "$temporary"
}
trap cleanup EXIT

if [ "${MYSQL_TUNNEL_PROBE:-1}" = 1 ]; then
    python3 - "$PORT" <<'PY'
import socket
import sys

port = int(sys.argv[1])
with socket.socket() as sock:
    try:
        sock.bind(('127.0.0.1', port))
    except OSError as error:
        raise SystemExit(f'local MySQL tunnel port {port} is unavailable: {error}')
PY
fi

printf '%s\n' "${PANDORA_CI_ENV:?PANDORA_CI_ENV is required}" > "$environment"
set -a
. "$environment"
set +a
unset PANDORA_CI_ENV

# Never inherit a production or dev schema/port from the credential.  Most
# MySQL tests read TEST_DB_NAME directly, while Spring/Flyway reads DB_NAME.
export DB_HOST=127.0.0.1
export DB_PORT="$PORT"
export DB_NAME="$SCHEMA"
export TEST_DB_NAME="$SCHEMA"
export TEST_MIGRATION_DB_NAME="$MIGRATION_SCHEMA"
export SPRING_DATASOURCE_URL="jdbc:mysql://127.0.0.1:${PORT}/${SCHEMA}?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true"
export PANDORA_MYSQL_TEST=true

ssh -F "$SSH_CONFIG" -M -S "$control" \
    -o BatchMode=yes -o ExitOnForwardFailure=yes -fN \
    -L "127.0.0.1:${PORT}:127.0.0.1:3306" "$SSH_HOST"

cd "$ROOT"
echo "Formal MySQL tunnel ready on 127.0.0.1:${PORT}; schema=${SCHEMA}"
python3 scripts/ci/run_checks.py backend
