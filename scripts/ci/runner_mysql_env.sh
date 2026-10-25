#!/usr/bin/env bash
# Load the container-local, isolated MySQL settings for a self-hosted runner job.
# The credentials live in a root:ghrunner 0640 file and are never printed.
set -euo pipefail
set +x

fail() {
    printf 'runner MySQL configuration error: %s\n' "$*" >&2
    exit 2
}

if [ "$#" -ne 2 ]; then
    fail "usage: $0 <backend|contract> <github-env-file>"
fi
mode=$1
env_output=$2
case "$mode" in
    backend|contract) ;;
    *) fail "mode must be backend or contract" ;;
esac
[ -n "$env_output" ] || fail "GitHub env output path is empty"
[ -w "$env_output" ] || fail "GitHub env output path is not writable: $env_output"

env_file=${PANDORA_RUNNER_MYSQL_ENV:-/root/pandora-ci/mysql-ci.env}
[ -r "$env_file" ] || fail "isolated runner MySQL env is missing or unreadable: $env_file"

declare -A cfg=()
while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    [ -n "${line//[[:space:]]/}" ] || continue
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" == *=* ]] || fail "invalid line in $env_file"
    key=${line%%=*}
    value=${line#*=}
    key=${key//[[:space:]]/}
    [[ "$key" =~ ^[A-Z0-9_]+$ ]] || fail "invalid key in $env_file"
    [ -z "${cfg[$key]+set}" ] || fail "duplicate key in $env_file: $key"
    cfg[$key]=$value
done < "$env_file"

require_key() {
    [ -n "${cfg[$1]:-}" ] || fail "missing $1 in $env_file"
}

require_local_port() {
    require_key "$1"
    [ "$1" = "DB_PORT" ] || [ "$1" = "CI_DB_PORT" ] || fail "unsupported port key"
    [ "${cfg[$1]}" = "3306" ] || fail "$1 must be 3306 on the isolated native instance"
}

require_test_schema() {
    local name=$1 value=$2
    [[ "$value" =~ ^pandora_test_[A-Za-z0-9_]+$ ]] || fail "$name must start with pandora_test_: $value"
}

require_ci_schema() {
    local name=$1 value=$2
    [[ "$value" =~ ^pandora_ci(_[A-Za-z0-9_]+)?$ ]] || fail "$name must be pandora_ci or pandora_ci_<suffix>: $value"
}

require_password() {
    require_key "$1"
    [[ "${cfg[$1]}" =~ ^[A-Za-z0-9._~-]+$ ]] || fail "$1 contains unsupported characters"
}

if [ "$mode" = "backend" ]; then
    require_key DB_HOST
    [ "${cfg[DB_HOST]}" = "127.0.0.1" ] || fail "DB_HOST must be 127.0.0.1"
    require_local_port DB_PORT
    require_key DB_NAME
    require_key TEST_DB_NAME
    require_key TEST_MIGRATION_DB_NAME
    require_key DB_USER
    require_password DB_PASSWORD
    [ "${cfg[DB_NAME]}" = "${cfg[TEST_DB_NAME]}" ] || fail "DB_NAME and TEST_DB_NAME must match"
    require_test_schema DB_NAME "${cfg[DB_NAME]}"
    require_test_schema TEST_DB_NAME "${cfg[TEST_DB_NAME]}"
    require_test_schema TEST_MIGRATION_DB_NAME "${cfg[TEST_MIGRATION_DB_NAME]}"
    [ "${cfg[TEST_DB_NAME]}" != "${cfg[TEST_MIGRATION_DB_NAME]}" ] || fail "migration schema must be separate"
    [[ "${cfg[DB_USER]}" =~ ^pandora_test_[A-Za-z0-9_]+$ ]] || fail "DB_USER must start with pandora_test_"
    [ "${cfg[PANDORA_MYSQL_TEST]:-}" = "true" ] || fail "PANDORA_MYSQL_TEST must be true"
    printf '::add-mask::%s\n' "${cfg[DB_PASSWORD]}"
    {
        printf 'PANDORA_MYSQL_TEST=true\n'
        printf 'DB_HOST=%s\n' "${cfg[DB_HOST]}"
        printf 'DB_PORT=%s\n' "${cfg[DB_PORT]}"
        printf 'DB_NAME=%s\n' "${cfg[DB_NAME]}"
        printf 'DB_USER=%s\n' "${cfg[DB_USER]}"
        printf 'DB_PASSWORD=%s\n' "${cfg[DB_PASSWORD]}"
        printf 'TEST_DB_NAME=%s\n' "${cfg[TEST_DB_NAME]}"
        printf 'TEST_MIGRATION_DB_NAME=%s\n' "${cfg[TEST_MIGRATION_DB_NAME]}"
    } >> "$env_output"
else
    require_key CI_DB_HOST
    [ "${cfg[CI_DB_HOST]}" = "127.0.0.1" ] || fail "CI_DB_HOST must be 127.0.0.1"
    require_local_port CI_DB_PORT
    require_key CI_DB_NAME
    require_key CI_DB_USER
    require_password CI_DB_PASSWORD
    require_ci_schema CI_DB_NAME "${cfg[CI_DB_NAME]}"
    [[ "${cfg[CI_DB_USER]}" =~ ^pandora_ci_[A-Za-z0-9_]+$ ]] || fail "CI_DB_USER must start with pandora_ci_"
    printf '::add-mask::%s\n' "${cfg[CI_DB_PASSWORD]}"
    {
        printf 'CI_DB_HOST=%s\n' "${cfg[CI_DB_HOST]}"
        printf 'CI_DB_PORT=%s\n' "${cfg[CI_DB_PORT]}"
        printf 'CI_DB_NAME=%s\n' "${cfg[CI_DB_NAME]}"
        printf 'CI_DB_USER=%s\n' "${cfg[CI_DB_USER]}"
        printf 'CI_DB_PASSWORD=%s\n' "${cfg[CI_DB_PASSWORD]}"
    } >> "$env_output"
fi

printf 'Loaded isolated runner MySQL settings for %s.\n' "$mode"
