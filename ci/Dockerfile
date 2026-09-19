# ═══════════════════════════════════════════════════════════════
# Jenkins 构建环境
#
# 用途：在容器平台上运行的 Jenkins。学校只提供 Ubuntu 宿主机，
#      因此本镜像【不依赖宿主机的任何东西】—— JDK、Flutter、Git、
#      SSH 全部自带。
#
# ⚠️ 本镜像【不需要容器构建能力】
#    本项目的镜像由部署目标构建（流水线环境未开放嵌套容器能力），
#    流水线只负责编译与传输。因此不需要 DinD，也不需要挂 docker.sock。
#
# 构建：
#   docker build -t pandora-jenkins:local ci/
#
# 运行（JENKINS_HOME 必须挂持久卷，否则容器重建会丢掉
#      全部 job、配置与凭据）：
#   docker run -d --name jenkins \
#       -p 8080:8080 -p 50000:50000 \
#       -v jenkins-home:/var/jenkins_home \
#       pandora-jenkins:local
#
# 见 openspec/changes/containerize-and-ci/
# ═══════════════════════════════════════════════════════════════

FROM jenkins/jenkins:lts-jdk21

USER root

# ── 基础工具 ──────────────────────────────────────────────────
# openssh-client：部署阶段需要 ssh / scp
# curl：验证阶段探测健康检查端点
RUN apt-get update && apt-get install -y --no-install-recommends \
        git \
        curl \
        unzip \
        xz-utils \
        zip \
        ca-certificates \
        openssh-client \
    && rm -rf /var/lib/apt/lists/*

# ── Flutter SDK ───────────────────────────────────────────────
#
# 走国内镜像：默认源 storage.googleapis.com 在境内不可达。
# 这与项目里禁用 Google CDN 是同一个原因 —— 那次是运行时，这次是构建时。
#
# 版本须与本地开发一致。当前本地为 Flutter 3.47.5 / Dart 3.13.4（stable）。
# 不一致会引入「本地能过、CI 不过」这类极难排查的问题。
ENV FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn \
    PUB_HOSTED_URL=https://pub.flutter-io.cn \
    FLUTTER_HOME=/opt/flutter

ENV PATH="${FLUTTER_HOME}/bin:${PATH}"

ARG FLUTTER_VERSION=3.47.5

RUN curl -fsSL -o /tmp/flutter.tar.xz \
        "${FLUTTER_STORAGE_BASE_URL}/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    && tar -xJf /tmp/flutter.tar.xz -C /opt \
    && rm /tmp/flutter.tar.xz

# Flutter 用 git 管理自身，需放行其目录的属主检查。
# 用 --system 使该设置对 jenkins 用户同样生效（--global 只作用于当前用户）。
RUN git config --system --add safe.directory "${FLUTTER_HOME}" \
    && git config --system --add safe.directory "${FLUTTER_HOME}/bin/cache"

# 预热：预下载 Web 构建所需产物，否则首次流水线会现场下载
RUN flutter --version \
    && flutter config --no-analytics \
    && flutter precache --web

# ── Jenkins 插件 ──────────────────────────────────────────────
# 见 plugins.txt 中的说明（ssh-agent 与 credentials-binding 为必需）
COPY plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

# ── 交还给 jenkins 用户 ───────────────────────────────────────
# Flutter 目录由 root 写入，需改属主，否则 jenkins 用户无法更新其缓存
RUN chown -R jenkins:jenkins "${FLUTTER_HOME}"

USER jenkins

# Jenkins 界面与 agent 端口（基础镜像已声明，此处重申以免被误删）
EXPOSE 8080
EXPOSE 50000
