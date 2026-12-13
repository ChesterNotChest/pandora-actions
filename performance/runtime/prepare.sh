#!/usr/bin/env bash
set -euo pipefail
dc() { docker compose -p "$PROJECT" -f performance/runtime/compose.yaml "$@"; }
dc up -d --wait db
dc run --rm --no-deps -T --entrypoint java app \
  -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /server.jar \
  org.springframework.boot.loader.launch.PropertiesLauncher baseline
dc run --rm --no-deps -T --entrypoint sh load -ec \
  'echo "{}" >/tmp/decisions.json; python /preflight.py --decisions /tmp/decisions.json'
dc up -d app
for i in {1..90}; do
  if ! dc ps --status running --services | grep -qx app; then
    dc logs app --tail 200
    exit 1
  fi
  if dc exec -T app curl -fsS http://127.0.0.1:8080/actuator/health 2>/dev/null | grep -q '"UP"'; then
    exit 0
  fi
  sleep 2
done
dc logs app --tail 35
exit 1
