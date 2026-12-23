#!/usr/bin/env bash
# Jenkins 上传本次构建的 JAR、Dockerfile、.dockerignore 和本脚本后调用。
set -Eeuo pipefail
umask 077

[[ $# == 4 ]] || { echo "usage: $0 <commit> <server.jar> <jar-sha256> <build-number>" >&2; exit 2; }
SHA=$1
JAR_NAME=$2
JAR_SHA=$3
BUILD_NUMBER=$4
[[ $SHA =~ ^[0-9a-f]{40}$ && $JAR_NAME =~ ^server-[A-Za-z0-9._-]+\.jar$ && $JAR_SHA =~ ^[0-9a-f]{64}$ ]]
[[ $BUILD_NUMBER =~ ^[0-9A-Za-z._-]+$ ]]

STAGING=/opt/pandora/dev-staging/${SHA:0:8}
ENV_FILE=/opt/pandora/dev.env
CERTS=/opt/pandora/certs
CONTAINER=pandora-dev
IMAGE=pandora-server:dev-${SHA:0:8}
RELEASE=/opt/pandora/releases/dev-${SHA:0:8}
mkdir -p "$RELEASE"
exec > >(tee -a "$RELEASE/deploy.log") 2>&1

write_status() {
  printf 'deploy_status=%s\nsha=%s\nbuild_number=%s\nimage=%s\ndb_name=pandora_dev\n' \
    "$1" "$SHA" "$BUILD_NUMBER" "$IMAGE" > "$RELEASE/deploy-status.txt"
}
failed() {
  local code=$?
  write_status FAILED
  docker logs --tail 100 "$CONTAINER" > "$RELEASE/app-failure.log" 2>&1 || true
  exit "$code"
}
trap failed ERR

printf '%s  %s\n' "$JAR_SHA" "$STAGING/pandora_server/target/$JAR_NAME" | sha256sum -c -
test -s "$STAGING/Dockerfile"
test -f "$STAGING/.dockerignore"
test -s "$CERTS/server.crt"
# 此入口只部署 dev；生产容器保持停机，数据库连接由受控环境文件提供。
grep -qx 'DB_NAME=pandora_dev' "$ENV_FILE"
grep -qx 'DB_HOST=pandora-mysql' "$ENV_FILE"
grep -qx 'DB_USER=pandora_dev' "$ENV_FILE"
for key in OSS_BUCKET OSS_REGION OSS_KEY_PREFIX OSS_CREDENTIALS_MODE; do
  grep -Eq "^${key}=.+" "$ENV_FILE"
done
# 首次部署自动生成并持久复用合同凭据密钥；两入口共用同一脚本。
SOURCE_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=deploy/ensure-employee-contract-signing-key.sh
source "$SOURCE_DIR/ensure-employee-contract-signing-key.sh"
ensure_employee_contract_signing_key "$ENV_FILE"
! grep -q '^AVATAR_STORAGE_ROOT=' "$ENV_FILE"
test "$(docker inspect -f '{{.State.Status}}' pandora)" = exited
test "$(docker inspect -f '{{.State.Status}}' pandora-mysql)" = running

JAVA_RUNTIME_IMAGE=${PANDORA_JAVA_RUNTIME_IMAGE:-}
if [[ -z $JAVA_RUNTIME_IMAGE ]] && [[ -f $ENV_FILE ]]; then
  JAVA_RUNTIME_IMAGE=$(sed -n 's/^PANDORA_JAVA_RUNTIME_IMAGE=//p' "$ENV_FILE" | tail -n 1)
fi
build_args=()
if [[ -n $JAVA_RUNTIME_IMAGE ]]; then
  build_args+=(--build-arg "JAVA_RUNTIME_IMAGE=$JAVA_RUNTIME_IMAGE")
fi

docker build --label "org.opencontainers.image.revision=$SHA" \
  --label pandora.env=dev "${build_args[@]}" -t "$IMAGE" "$STAGING"
# 先结束旧程序写入，再运行本次镜像的单向迁移。迁移失败即停止发布。
if docker inspect "$CONTAINER" >/dev/null 2>&1; then
  docker stop -t 30 "$CONTAINER"
  docker rm "$CONTAINER"
fi
docker run --rm --network pandora-net --env-file "$ENV_FILE" \
  --entrypoint java "$IMAGE" \
  -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /app/app.jar \
  org.springframework.boot.loader.launch.PropertiesLauncher migrate

docker run -d --init --name "$CONTAINER" --network pandora-net \
  --label pandora.env=dev --label "org.opencontainers.image.revision=$SHA" \
  --restart unless-stopped -m 1g --memory-swap 1664m -p 8081:8080 \
  --env-file "$ENV_FILE" --log-opt max-size=10m --log-opt max-file=3 \
  -e HTTP_PROXY= -e HTTPS_PROXY= -e ALL_PROXY= \
  -e http_proxy= -e https_proxy= -e all_proxy= \
  -e NO_PROXY=100.100.100.200,localhost,127.0.0.1,.aliyuncs.com \
  -e no_proxy=100.100.100.200,localhost,127.0.0.1,.aliyuncs.com \
  -v "$CERTS:/certs:ro" "$IMAGE"

deadline=$((SECONDS + 240))
while (( SECONDS < deadline )); do
  state=$(docker inspect -f '{{.State.Status}}' "$CONTAINER")
  health=$(docker inspect -f '{{.State.Health.Status}}' "$CONTAINER")
  if [[ $state == running && $health == healthy ]]; then break; fi
  [[ $state != exited && $state != dead ]]
  sleep 3
done
test "$(docker inspect -f '{{.State.Health.Status}}' "$CONTAINER")" = healthy
curl --noproxy '*' --cacert "$CERTS/server.crt" -fsS --max-time 15 \
  https://127.0.0.1:8081/actuator/health | grep -Eq '"status"[[:space:]]*:[[:space:]]*"UP"'
test "$(curl --noproxy '*' --cacert "$CERTS/server.crt" -sS -o /dev/null \
  -w '%{http_code}' --max-time 15 https://127.0.0.1:8081/admins/)" = 200
test "$(docker inspect -f '{{.State.Status}}' pandora)" = exited
test "$(docker inspect -f '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$CONTAINER")" = "$SHA"
write_status SUCCESS
echo "DEV_DEPLOY_VERIFIED commit=$SHA"
