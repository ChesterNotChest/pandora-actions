#!/usr/bin/env bash
# Reset only the runner-owned test schemas before a job, matching the clean
# service container the hosted workflow used to create.
set -euo pipefail
set +x
umask 077

fail() {
    printf 'runner MySQL reset error: %s\n' "$*" >&2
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
        databases=("${TEST_DB_NAME:?}" "${TEST_MIGRATION_DB_NAME:?}")
        [ "${DB_HOST:?}" = "127.0.0.1" ] || fail "DB_HOST must be 127.0.0.1"
        [ "${DB_PORT:?}" = "3306" ] || fail "DB_PORT must be 3306"
        ;;
    contract)
        user=${CI_DB_USER:?}
        password=${CI_DB_PASSWORD:?}
        databases=("${CI_DB_NAME:?}")
        [ "${CI_DB_HOST:?}" = "127.0.0.1" ] || fail "CI_DB_HOST must be 127.0.0.1"
        [ "${CI_DB_PORT:?}" = "3306" ] || fail "CI_DB_PORT must be 3306"
        ;;
    *)
        fail "mode must be backend or contract"
        ;;
esac

[[ "$user" =~ ^pandora_(test|ci)_[A-Za-z0-9_]+$ ]] || fail "unexpected MySQL user: $user"
[[ "$password" =~ ^[A-Za-z0-9._~-]+$ ]] || fail "unsupported MySQL password characters"
for database in "${databases[@]}"; do
    [[ "$database" =~ ^pandora_(test|ci)_[A-Za-z0-9_]+$ ]] || fail "unsafe database name: $database"
done

defaults=$(mktemp /tmp/pandora-ci-mysql-defaults.XXXXXX)
sql=$(mktemp /tmp/pandora-ci-mysql-reset.XXXXXX)
cleanup() { rm -f -- "$defaults" "$sql"; }
trap cleanup EXIT
chmod 600 "$defaults" "$sql"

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

{
    for database in "${databases[@]}"; do
        printf 'DROP DATABASE IF EXISTS `%s`;\n' "$database"
        printf 'CREATE DATABASE `%s` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;\n' "$database"
    done
} > "$sql"

"$mysql_bin" --defaults-extra-file="$defaults" --batch --skip-column-names < "$sql"
printf 'Reset isolated runner MySQL schemas for %s: %s\n' "$mode" "${databases[*]}"
