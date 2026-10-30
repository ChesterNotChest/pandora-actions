# ═══════════════════════════════════════════════════════════════
# Pandora Actions 服务端
#
# 【容器内不构建】—— 只装载流水线预先构建好的 jar。
# 管理端的 Web 产物在 `mvn package` 阶段已打进 jar，因此服务端
# 只有一个可部署单元。这是架构约束，不是当前取舍：
# 拆出独立的前端静态资源容器会同时失去同源免 CORS、前后端版本
# 天然一致、单镜像回滚三项性质。
# 见 openspec/specs/standard--backend-containerized-deployment/spec.md
#
# 构建前提：pandora_server/target/server-*.jar 已存在
# 构建上下文：仓库根目录（由 .dockerignore 收敛，只保留 jar）
# ═══════════════════════════════════════════════════════════════

FROM eclipse-temurin:21-jre-alpine

# 非 root 运行
RUN addgroup -S pandora && adduser -S pandora -G pandora

# 头像持久化目录：容器内固定路径，Jenkins 把宿主环境目录 bind mount 到这里。
# 不声明 VOLUME，避免未显式挂载时产生匿名卷、让「发布不清空」看起来成立却
# 实际找不到宿主备份位置。
ENV AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars
RUN mkdir -p /var/lib/pandora/avatars \
    && chown pandora:pandora /var/lib/pandora/avatars \
    && chmod 700 /var/lib/pandora/avatars

WORKDIR /app

COPY --chown=pandora:pandora pandora_server/target/server-*.jar app.jar

USER pandora

EXPOSE 8080

# 健康检查 —— 用 busybox 自带的 wget，无需安装 curl。
#
# start-period 给到 40s：应用启动含数据库迁移，实测约 10~15s，
# 留足余量以免启动期间被误判为不健康。
#
# 先试 HTTPS 再退回 HTTP，使镜像在【开与不开 TLS】两种状态下都能正确探活。
# --no-check-certificate 是必需的：本环境用自签名证书
# （原因见 application.yml 的 server.ssl 段）。
# 端口取 SERVER_PORT，与 server.port 的默认值来源一致。
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
    CMD wget -qO- --no-check-certificate "https://127.0.0.1:${SERVER_PORT:-8080}/actuator/health" >/dev/null 2>&1 \
     || wget -qO- "http://127.0.0.1:${SERVER_PORT:-8080}/actuator/health" >/dev/null 2>&1 \
     || exit 1

# ── JVM 参数 ────────────────────────────────────────────────────
#
# -XX:MaxRAMPercentage=70
#     堆按【容器内存上限】计算，而非宿主机内存。
#     留 30% 给堆外内存（Metaspace、线程栈、直接缓冲）。
#     ⚠️ 必须配合 `docker run -m` 使用 —— 不设上限时 JVM 会看到
#        宿主机全部内存（部署目标仅 1.7GB），足以耗尽整机。
#
# -Duser.timezone=UTC
#     服务端所有瞬时按 UTC 处理；业务日/月由 BUSINESS_ZONE 单独计算（默认 +08:00）。
#     alpine 镜像不含 tzdata，而 JVM 自带时区数据库，因此用 JVM 参数固定 UTC，
#     不依赖容器或宿主机默认时区；无需额外安装系统包。
#
ENTRYPOINT ["java", \
            "-XX:MaxRAMPercentage=70", \
            "-Duser.timezone=UTC", \
            "-jar", "/app/app.jar"]
