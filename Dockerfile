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
# 构建前提：
#   pandora_server/target/server-*.jar 已存在
#   pandora_server/target/wechat-ocr-runtime.tar.gz 由 Jenkins 从固定版本
#   SDK 与官方 Linux 微信解包产物组装（运行包与权重不进入版本库）
# 构建上下文：仓库根目录（由 .dockerignore 收敛，只保留 jar 与运行包）
# ═══════════════════════════════════════════════════════════════

# Ubuntu 24.04（glibc 2.39）提供 Tencent runtime 与 WeChatOCR-SDK 所需用户态。
ARG JAVA_RUNTIME_IMAGE=eclipse-temurin:21-jre-noble@sha256:66bf81fe16ba358400e95fe05c0ed3be4e615cd9515fdf3732bb5a9998f1f777
FROM ${JAVA_RUNTIME_IMAGE}

# 最小运行依赖：libglib2.0-0t64 提供 libglib-2.0.so.0，wget 保留既有健康检查。
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        libglib2.0-0t64 \
        wget \
    && rm -rf /var/lib/apt/lists/*

# 非 root 运行，与既有部署脚本使用的 uid/gid 100:101 保持一致。
RUN groupadd --system --gid 101 pandora \
    && useradd --system --uid 100 --gid 101 --home-dir /app \
        --shell /usr/sbin/nologin pandora

WORKDIR /app

COPY --chown=pandora:pandora pandora_server/target/server-*.jar app.jar
COPY pandora_server/target/wechat-ocr-runtime.tar.gz /tmp/wechat-ocr-runtime.tar.gz

# 运行包在构建上下文内已完成固定输入校验；此处只解包、验证必需文件与运行库。
RUN tar -xzf /tmp/wechat-ocr-runtime.tar.gz -C / \
    && rm -f /tmp/wechat-ocr-runtime.tar.gz \
    && test -x /opt/wechat/wxocr \
    && test -x /opt/wechat-ocr-sdk/bin/wechatocr-worker \
    && test -s /opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1 \
    && test -s /opt/wechat/libwxocr.so \
    && test -s /opt/wechat/libmmmojo.so \
    && test -s /opt/wechat/libowl.so \
    && test -s /opt/wechat/ocr_model/text_det_fp16_v2.xnet \
    && test -s /opt/wechat/ocr_model/text_rec_zh13562_fp16_v2.xnet \
    && LD_LIBRARY_PATH=/opt/wechat ldd /opt/wechat/wxocr > /tmp/wxocr.ldd \
    && ! grep -q 'not found' /tmp/wxocr.ldd \
    && LD_LIBRARY_PATH=/opt/wechat ldd /opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1 > /tmp/libwechatocr.ldd \
    && ! grep -q 'not found' /tmp/libwechatocr.ldd \
    && rm -f /tmp/wxocr.ldd /tmp/libwechatocr.ldd

ENV LD_LIBRARY_PATH=/opt/wechat

USER pandora

EXPOSE 8080

# 健康检查 —— Ubuntu 基础镜像不含 wget，已在上方安装。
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
#     JVM 自带时区数据库，不依赖容器或宿主机默认时区；无需额外安装系统包。
#
ENTRYPOINT ["java", \
            "-XX:MaxRAMPercentage=70", \
            "-Duser.timezone=UTC", \
            "-jar", "/app/app.jar"]
