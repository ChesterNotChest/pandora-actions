#!/usr/bin/env bash
# Prove that a self-hosted runner job uses the container-local MySQL 8.4
# instance and only its own pandora_test_* / pandora_ci_* schema.
set -euo pipefail
set +x
umask 077

fail() {
    printf 'runner MySQL preflight error: %s\n' "$*" >&2
    exit 2
}

if [ "$#" -ne 1 ]; then
    fail "usage: $0 <backend|contract>"
fi
mode=$1
env_file=${PANDORA_RUNNER_MYSQL_ENV:-/root/pandora-ci/mysql-ci.env}
mysql_bin=${PANDORA_RUNNER_MYSQL_CLIENT:-/root/pandora-ci/mysql/bin/mysql}
[ -r "$env_file" ] || fail "isolated runner MySQL env is missing or unreadable: $env_file"
[ -x "$mysql_bin" ] || fail "isolated MySQL client is missing: $mysql_bin"

set -a
# shellcheck disable=SC1090
. "$env_file"
set +a

case "$mode" in
    backend)
        user=${DB_USER:?}
        password=${DB_PASSWORD:?}
        database=${TEST_DB_NAME:?}
        [ "${DB_HOST:?}" = "127.0.0.1" ] || fail "DB_HOST must be 127.0.0.1"
        [ "${DB_PORT:?}" = "3306" ] || fail "DB_PORT must be 3306"
        ;;
    contract)
        user=${CI_DB_USER:?}
        password=${CI_DB_PASSWORD:?}
        database=${CI_DB_NAME:?}
        [ "${CI_DB_HOST:?}" = "127.0.0.1" ] || fail "CI_DB_HOST must be 127.0.0.1"
        [ "${CI_DB_PORT:?}" = "3306" ] || fail "CI_DB_PORT must be 3306"
        ;;
    *)
        fail "mode must be backend or contract"
        ;;
esac

[[ "$user" =~ ^pandora_(test|ci)_[A-Za-z0-9_]+$ ]] || fail "unexpected MySQL user: $user"
[[ "$password" =~ ^[A-Za-z0-9._~-]+$ ]] || fail "unsupported MySQL password characters"
[[ "$database" =~ ^pandora_(test|ci)_[A-Za-z0-9_]+$ ]] || fail "unsafe database name: $database"

defaults=$(mktemp /tmp/pandora-ci-mysql-defaults.XXXXXX)
cleanup() { rm -f -- "$defaults"; }
trap cleanup EXIT
chmod 600 "$defaults"
{
    printf '[client]\n'
    printf 'user=%s\n' "$user"
    printf 'password=%s\n' "$password"
    printf 'host=127.0.0.1\n'
    printf 'port=3306\n'
    printf 'protocol=TCP\n'
    printf 'ssl-mode=DISABLED\n'
    printf 'get-server-public-key\n'
} > "$defaults"

query() {
    "$mysql_bin" --defaults-extra-file="$defaults" --batch --skip-column-names -e "$1"
}

version=$(query 'SELECT VERSION()')
[[ "$version" =~ ^8\.4\. ]] || fail "expected MySQL 8.4, got: $version"
port=$(query 'SELECT @@port')
[ "$port" = "3306" ] || fail "expected port 3306, got: $port"
current_user=$(query 'SELECT CURRENT_USER()')
[[ "$current_user" == "$user"@* ]] || fail "connected as unexpected user: $current_user"

# The backend concurrency tests read InnoDB lock metadata directly from
# performance_schema.  Fail before the long suite instead of halfway through.
if [ "$mode" = "backend" ]; then
    for table in data_lock_waits data_locks; do
        query "SELECT 1 FROM performance_schema.$table LIMIT 0" >/dev/null \
            || fail "missing SELECT on performance_schema.$table"
    done
fi

table_count=$(query "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$database'")
charset=$(query "SELECT DEFAULT_CHARACTER_SET_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$database'")

grants=$(query 'SHOW GRANTS FOR CURRENT_USER()')
non_usage_global=$(printf '%s\n' "$grants" | grep -E 'ON \*\.\*' | grep -v 'USAGE' || true)
[ -z "$non_usage_global" ] || fail "runner MySQL user has an unexpected global grant"

printf 'MySQL version: %s\n' "$version"
printf 'Connected as: %s\n' "$current_user"
printf 'Database: %s (tables=%s, charset=%s)\n' "$database" "$table_count" "$charset"
printf 'Grants:\n%s\n' "$grants"
