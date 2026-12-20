#!/usr/bin/env bash
#
# Prepare one capture tier: disposable MySQL, schema baseline, affiliation preflight
# and the application under the isolated prod profile.
#
# The Compose file set is the runtime base plus the facility-A overlay. Both are named
# explicitly because this script never guesses which stack is running: only the project
# named by $PROJECT is touched.
set -euo pipefail

dc() {
  docker compose -p "$PROJECT" -f performance/runtime/compose.yaml \
    -f performance/mysql/compose.yaml "$@"
}

dc up -d --wait db

dc run --rm --no-deps -T --entrypoint java app \
  -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /server.jar \
  org.springframework.boot.loader.launch.PropertiesLauncher baseline

if ! dc run --rm --no-deps -T --entrypoint sh load -ec \
    'echo "{}" >/tmp/decisions.json; python /preflight.py --decisions /tmp/decisions.json >/out/affiliation.txt 2>&1'; then
  # The preflight exits 2 when the organization inventory is not ready; its JSON is
  # the reason, so the JSON is shown instead of a bare exit code.
  cat "$OUT/affiliation.txt" >&2
  exit 1
fi

dc up -d app

for _ in {1..90}; do
  if ! dc ps --status running --services | grep -qx app; then
    dc logs app --tail 200
    exit 1
  fi
  if dc exec -T app curl -fsS \
      "http://127.0.0.1:${PERF_MANAGEMENT_PORT}/actuator/health" 2>/dev/null | grep -q '"UP"'; then
    exit 0
  fi
  sleep 2
done
dc logs app --tail 40
exit 1
