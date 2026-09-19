#!/usr/bin/env bash
#
# 部署目标（ECS）一次性初始化
#
# 用法（在部署目标上以 root 执行）：
#   ssh root@<ecs> 'bash -s' < deploy/init-ecs.sh
#
# 【幂等】—— 重复执行不会出错，已存在的资源会跳过。
# 因此换机器、或忘了做过什么都可放心重跑。
#
# 为什么是脚本而不是流水线步骤：
#   这些都只做一次，而应用容器每次部署都要重建（由 Jenkins 负责）。
#   把一次性动作放进流水线，只会增加每次构建的时间和失败面。
#
# 见 openspec/changes/containerize-and-ci/design.md 决策 D4。

set -euo pipefail

DEPLOY_DIR=/opt/pandora
NET=pandora-net
DB_CONTAINER=pandora-mysql
DB_NAME=pandora

# ── 数据库容器资源上限 ────────────────────────────────────────
# ⚠️ 640m 是实测修正值，不是估算。
#    最初设 400m，结果 MySQL 在【初始化阶段】被 cgroup OOM 杀掉：
#      [Memory cgroup out of memory] Killed process (mysqld)
#      anon-rss:396336kB
#    容器反复重启但始终起不来，日志停在 InnoDB initialization，
#    CPU 占用 0%（是在空转，不是在慢跑）。
#
#    加 --performance-schema=OFF 后稳态仅占 201MB / 640MB（31%）。
#    performance_schema 是 MySQL 8.4 默认开启的内存大户。
DB_MEMORY=640m

echo "═══ ① 交换空间 ═══"
# 目标机物理内存仅 1.7GB，且需与应用共享。
# 无 swap 时内存尖峰直接触发 OOM 终止 —— 其失败方式（进程突然消失、
# 日志无线索）极难排查。
if swapon --show 2>/dev/null | grep -q .; then
  echo "  swap 已启用，跳过"
else
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  grep -q '/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo "  已创建 2GB swap 并写入 fstab"
fi

echo "═══ ② 部署目录 ═══"
mkdir -p "${DEPLOY_DIR}"
chmod 700 "${DEPLOY_DIR}"
echo "  ${DEPLOY_DIR} 就绪（700）"

echo "═══ ③ 数据库口令 ═══"
# 只写入 root-only 文件，不回显到终端或日志
if [ -f "${DEPLOY_DIR}/.db-password" ]; then
  echo "  已存在，沿用"
else
  openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 32 > "${DEPLOY_DIR}/.db-password"
  chmod 600 "${DEPLOY_DIR}/.db-password"
  echo "  已生成 → ${DEPLOY_DIR}/.db-password（600）"
fi
# 供 Jenkins 凭据使用：
#   cat ${DEPLOY_DIR}/.db-password

echo "═══ ④ 容器网络 ═══"
docker network create "${NET}" 2>/dev/null && echo "  已创建 ${NET}" || echo "  ${NET} 已存在"

echo "═══ ⑤ 数据库容器 ═══"
if docker ps -a --format '{{.Names}}' | grep -qx "${DB_CONTAINER}"; then
  echo "  ${DB_CONTAINER} 已存在，跳过（如需重建请先手动 docker rm -f）"
else
  docker run -d --name "${DB_CONTAINER}" --network "${NET}" \
      --restart unless-stopped \
      -v pandora-mysql-data:/var/lib/mysql \
      -m "${DB_MEMORY}" \
      -e MYSQL_ROOT_PASSWORD="$(cat "${DEPLOY_DIR}/.db-password")" \
      -e MYSQL_DATABASE="${DB_NAME}" \
      mysql:8.4 \
        --character-set-server=utf8mb4 \
        --collation-server=utf8mb4_unicode_ci \
        --performance-schema=OFF \
        --innodb-buffer-pool-size=128M \
        --innodb-redo-log-capacity=32M \
        --max-connections=50 >/dev/null
  echo "  已启动（-m ${DB_MEMORY}）"

  echo "  等待就绪..."
  for i in $(seq 1 50); do
    if docker exec "${DB_CONTAINER}" mysqladmin ping -uroot \
         -p"$(cat "${DEPLOY_DIR}/.db-password")" --silent >/dev/null 2>&1; then
      echo "  就绪（约 $((i * 3)) 秒）"
      break
    fi
    [ "$i" -eq 50 ] && { echo "  !! 超时。日志尾部："; docker logs --tail 20 "${DB_CONTAINER}"; exit 1; }
    sleep 3
  done
fi

echo "═══ ⑥ 验证 ═══"
PORTS=$(docker port "${DB_CONTAINER}" 2>/dev/null || true)
if [ -z "${PORTS}" ]; then
  echo "  ✓ 数据库未发布端口到宿主机"
else
  echo "  ✗ 数据库意外发布了端口：${PORTS}"
  echo "     这会让数据库暴露在公网，必须移除端口映射"
fi

CHARSET=$(docker exec "${DB_CONTAINER}" mysql -uroot \
    -p"$(cat "${DEPLOY_DIR}/.db-password")" -N -e \
    "SELECT DEFAULT_CHARACTER_SET_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='${DB_NAME}';" 2>/dev/null || echo "?")
echo "  ${DB_NAME} 库字符集：${CHARSET}"

docker stats --no-stream --format '  数据库实际内存：{{.MemUsage}}' "${DB_CONTAINER}" 2>/dev/null || true

echo ""
echo "═══ 初始化完成 ═══"
echo "  应用容器由 Jenkins 部署，不在本脚本范围内。"
echo "  备份命令：docker exec ${DB_CONTAINER} mysqldump -uroot -p\"\$(cat ${DEPLOY_DIR}/.db-password)\" ${DB_NAME} | gzip > ${DEPLOY_DIR}/backup-\$(date +%F).sql.gz"
