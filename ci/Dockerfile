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
# ⚠️ 本文件【自足】—— 不含任何 COPY/ADD，不依赖构建上下文。
#    平台通常只取 Dockerfile 内容在自有上下文中构建，因此这是必需的：
#    早先版本用 COPY plugins.txt，在平台上会失败（上下文中没有该文件）。
#    改动本文件时请保持这一性质。
#
# 构建：
#   docker build -t pandora-jenkins:local .       # 任意上下文均可
#
# 运行（JENKINS_HOME 必须持久化，否则容器重建会丢掉全部 job、配置与凭据。
#      学校平台上由「备份 /root」覆盖；本地运行时用下面的挂载）：
#   docker run -d --name jenkins \
#       -p 8080:8080 -p 50000:50000 \
#       -v jenkins-home:/root/jenkins_home \
#       pandora-jenkins:local
#
# 见 openspec/specs/procedure--ci-pipeline/spec.md
# ═══════════════════════════════════════════════════════════════

# ⚠️ 基础镜像走国内镜像源，不使用 Docker Hub 的原始名字。
#
# 原因：构建环境无法访问 registry-1.docker.io，用原名会直接失败：
#   failed to resolve reference "docker.io/jenkins/jenkins:lts-jdk21" ... EOF
#
# 这不是本环境特有问题 —— 境内访问 Docker Hub 普遍不可靠，
# 与本项目「产物不依赖 Google CDN」是同源的问题：网络可达性决定设计。
#
# 备选源（若下面这个在你的构建环境不可达，换一个即可，镜像内容相同）：
#   docker.m.daocloud.io/jenkins/jenkins:lts-jdk21
FROM swr.cn-north-4.myhuaweicloud.com/ddn-k8s/docker.io/jenkins/jenkins:lts-jdk21

# ── 构建期代理 ────────────────────────────────────────────────
#
# 平台【按机器选择性注入】这两个 ARG —— 有的机器有、有的没有。
# 因此本文件必须做到：有代理就配置，没有就直连，两种情况都能构建成功。
# 不传这两个 ARG 时默认空值，即为「直连」，本地构建因此不受影响。
#
# 为什么必须显式传而不能靠环境变量：
#   【curl 认 http_proxy/https_proxy，Java 不认。】
#   实测同一次构建里，curl 经代理拿到真实证书，而 jenkins-plugin-cli（Java）
#   直连被网络中间设备接管，拿到学校域名的证书，于是 TLS 校验失败：
#     Certificate for <updates.jenkins.io> doesn't match any of the
#     subject alternative names: [*.bjtu.edu.cn, bjtu.edu.cn]
#   同一个网络、两个程序、结果相反 —— 差别只在"认不认代理环境变量"。
#
# 检测一次写入 /etc/build-proxy.sh，后续每个联网步骤 `. ` 一下即可，
# 避免每一步各写一套判断。
ARG PROXY_HTTP=""
ARG PROXY_HTTPS=""

USER root

RUN P="${PROXY_HTTPS:-${PROXY_HTTP}}" ; \
    if [ -n "$P" ]; then \
        Q="${P#http://}" ; Q="${Q#https://}" ; Q="${Q%%/*}" ; \
        H="${Q%%:*}" ; T="${Q##*:}" ; \
        [ "$H" = "$T" ] && T=8080 ; \
        { \
          [ -n "${PROXY_HTTP}" ]  && echo "export http_proxy=\"${PROXY_HTTP}\"" ; \
          [ -n "${PROXY_HTTPS}" ] && echo "export https_proxy=\"${PROXY_HTTPS}\"" ; \
          echo "export JAVA_TOOL_OPTIONS=\"-Dhttp.proxyHost=${H} -Dhttp.proxyPort=${T} -Dhttps.proxyHost=${H} -Dhttps.proxyPort=${T}\"" ; \
        } > /etc/build-proxy.sh ; \
        echo "==> 已配置构建期代理 ${H}:${T}" ; \
    else \
        : > /etc/build-proxy.sh ; \
        echo "==> 未注入代理，所有网络访问直连" ; \
    fi

# ── 基础工具 ──────────────────────────────────────────────────
#
# ⚠️ 基底【已自带】git / curl / ssh / scp / unzip —— 不要重复安装。
#    实测确认（`docker run --entrypoint sh <基底> -c 'command -v ...'`）：
#        ✓ git  ✓ curl  ✓ ssh  ✓ scp  ✓ unzip
#        ✗ xz   ✗ zip   ✗ wget   ✗ nc
#    补充构建和质量检查工具：
#      xz-utils        解压 Flutter 的 .tar.xz
#      netcat-openbsd  SSH 经代理隧道用（见下方启动脚本的 ProxyCommand）
#      python3         共享 CI 检查与覆盖率报告（仅标准库）
#    安装列表越短，构建时对网络的依赖越少、失败面越小。
#
# ⚠️ apt 源改为国内镜像
#    构建环境访问 deb.debian.org 不稳定，apt 会以【退出码 100】失败。
#    （100 是 apt 自身的错误码；若基底不含 apt 则是 127，两者含义不同，
#      这是判断「基底不对」还是「网络不通」的依据。）
#    若 aliyun 源在你的构建环境不可达，替换为 tuna / ustc 等同理：
#        mirrors.tuna.tsinghua.edu.cn
#        mirrors.ustc.edu.cn
RUN . /etc/build-proxy.sh ; \
    sed -i 's|deb.debian.org|mirrors.aliyun.com|g' \
        /etc/apt/sources.list.d/debian.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends xz-utils netcat-openbsd python3 libatomic1 \
    && rm -rf /var/lib/apt/lists/*

# OpenSpec 1.14.1 需要现代 Node。固定官方 Node 22 LTS 版本并校验归档。
# 保持镜像自足，不依赖宿主机或 COPY/ADD；OpenSpec 由 Jenkins npm exec 调用。
ARG NODE_VERSION=22.23.3
RUN . /etc/build-proxy.sh ; \
    cd /tmp \
    && curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-x64.tar.xz" \
    && curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" \
    && grep " node-v${NODE_VERSION}-linux-x64.tar.xz$" SHASUMS256.txt | sha256sum -c - \
    && tar -xJf "node-v${NODE_VERSION}-linux-x64.tar.xz" --strip-components=1 -C /usr/local \
    && rm "node-v${NODE_VERSION}-linux-x64.tar.xz" SHASUMS256.txt \
    && node --version && npm --version && python3 --version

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

# curl 经代理（若该机器注入了代理；否则脚本为空、直连）
RUN . /etc/build-proxy.sh ; \
    curl -fsSL -o /tmp/flutter.tar.xz \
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
#
# ⚠️ 列表【内联】在此，不用 COPY 外部文件。
#    原因：构建上下文由平台决定，未必包含本目录 —— 用 COPY 会失败：
#      COPY failed: stat plugins.txt: file does not exist
#    内联后本 Dockerfile 自足，在任何上下文下都能构建。
#
# 代理经 /etc/build-proxy.sh 注入 —— 其中包含 JAVA_TOOL_OPTIONS，
# 因为 Java 不认 http_proxy 环境变量，必须转成 JVM 系统属性。
# 该变量作用域仅限本条 RUN，不会带进运行时。
# （若你的 Jenkins 运行时也需要代理，在 docker run 时另加
#   -e JAVA_OPTS="-Dhttps.proxyHost=... -Dhttps.proxyPort=..." 即可。）
#
# ⚠️ 仍保留「失败不阻断构建」：代理配置可能因机器而异，配错不应让整个
#    镜像构建不出来。插件装在 JENKINS_HOME 而非镜像，因此退路
#    （首次启动后从 UI 安装 /usr/share/jenkins/ref/plugins.txt 里的插件）
#    始终有效。构建日志里出现下面那行提示即走这条退路。
#
# 流水线直接使用的插件：
#   ssh-agent            → 提供 sshagent 步骤（注入 SSH 私钥）
#   credentials-binding  → 提供 withCredentials 步骤（凭据注入环境变量）
#   junit                → 发布 Maven 测试结果
# 缺任一，流水线会在对应那一步失败。
RUN . /etc/build-proxy.sh ; \
    printf '%s\n' \
        workflow-aggregator \
        git \
        ssh-agent \
        credentials-binding \
        junit \
        timestamper \
    > /usr/share/jenkins/ref/plugins.txt \
    && ( jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt \
         || echo "!! 插件未能自动安装。" \
                 "镜像已构建完成，请在 Jenkins 首次启动后从 UI 安装 /usr/share/jenkins/ref/plugins.txt 中列出的插件。" )

# ── 启动入口 ──────────────────────────────────────────────────
#
# ⚠️ 容器的运行环境由平台决定，实测与基底的预期有两处不符，
#    必须在启动前补齐 —— 只用基底的 ENTRYPOINT 会起不来：
#
#      ① PATH 里没有 java
#         基底用 ENV 设了 JAVA_HOME 与 PATH，但在平台上没生效。
#         不补的话 Jenkins 直接启动失败。
#
#      ② 代理只以 http_proxy / https_proxy 形式提供，而各类客户端认法不同：
#           curl / flutter   认环境变量        → 无需处理
#           Jenkins（JVM）   认 -Dxxx.proxyHost → 转成 JAVA_TOOL_OPTIONS
#           Maven 3.9+       【两个都不认】     → 必须写 settings.xml
#           ssh / scp        走裸 TCP，代理管不着 → 用 ProxyCommand 隧道
#         实测：
#           · 只设 JAVA_TOOL_OPTIONS 时 mvnw 仍直连仓库被接管
#           · 直连阿里云 ECS 的 22 端口超时；经代理 CONNECT 可达
#
#    用 JAVA_TOOL_OPTIONS 而非 JAVA_OPTS：任何 JVM 都会读它，
#    因此 Jenkins 自身与流水线里的其它 Java 工具都能受益（Maven 除外，见上）。
#
#    脚本自足（不 COPY），与文件其余部分一致。
RUN printf '%s\n' \
      '#!/bin/sh' \
      'set -e' \
      '' \
      '# ① 补齐运行环境' \
      'export JAVA_HOME=/opt/java/openjdk' \
      'export PATH="${JAVA_HOME}/bin:/opt/flutter/bin:${PATH}"' \
      'export JENKINS_HOME=/root/jenkins_home' \
      '' \
      '# ② localhost 必须绕过代理' \
      '#    实测：代理会把 127.0.0.1 也代理，导致访问本地 Jenkins 返回 502。' \
      '#    ⚠️ 但【只能】加 localhost —— 本容器访问外网（含阿里云 ECS）' \
      '#       全靠这个代理，直连超时。加多了会把部署验证也弄坏。' \
      'if [ -z "${no_proxy:-}" ] && [ -z "${NO_PROXY:-}" ]; then' \
      '    export no_proxy="localhost,127.0.0.1,::1"' \
      '    export NO_PROXY="$no_proxy"' \
      'fi' \
      '' \
      '# ③ 解析代理地址（无代理时 H 为空）' \
      'P="${https_proxy:-${HTTPS_PROXY:-${http_proxy:-${HTTP_PROXY:-}}}}"' \
      'H="" ; T=""' \
      'if [ -n "$P" ]; then' \
      '    Q="${P#http://}"; Q="${Q#https://}"; Q="${Q%%/*}"' \
      '    H="${Q%%:*}"; T="${Q##*:}"' \
      '    case "$H" in "$T") T=8080 ;; esac' \
      'fi' \
      '' \
      '# ④ 有代理时，按客户端分别应用：JVM 属性 / Maven settings.xml / SSH 隧道' \
      'if [ -n "$H" ]; then' \
      '    export JAVA_TOOL_OPTIONS="-Dhttp.proxyHost=${H} -Dhttp.proxyPort=${T} -Dhttps.proxyHost=${H} -Dhttps.proxyPort=${T}"' \
      '    mkdir -p /root/.m2' \
      '    cat > /root/.m2/settings.xml <<XML' \
      '<settings xmlns="http://maven.apache.org/SETTINGS/1.0.0">' \
      '  <proxies>' \
      '    <proxy>' \
      '      <id>env-https</id><active>true</active><protocol>https</protocol>' \
      '      <host>${H}</host><port>${T}</port>' \
      '      <nonProxyHosts>localhost|127.0.0.1</nonProxyHosts>' \
      '    </proxy>' \
      '    <proxy>' \
      '      <id>env-http</id><active>true</active><protocol>http</protocol>' \
      '      <host>${H}</host><port>${T}</port>' \
      '      <nonProxyHosts>localhost|127.0.0.1</nonProxyHosts>' \
      '    </proxy>' \
      '  </proxies>' \
      '</settings>' \
      'XML' \
      '    mkdir -p /root/.ssh ; chmod 700 /root/.ssh' \
      '    cat > /root/.ssh/config <<SSHCFG' \
      'Host localhost 127.0.0.1 ::1' \
      '  ProxyCommand none' \
      '' \
      'Host *' \
      '  ProxyCommand nc -X connect -x ${H}:${T} %h %p' \
      '  StrictHostKeyChecking accept-new' \
      'SSHCFG' \
      '    chmod 600 /root/.ssh/config' \
      '    echo "==> 代理已应用 ${H}:${T}（JVM 属性 + Maven + SSH 隧道）"' \
      'fi' \
      '' \
      '# ⑤ 交给基底的启动脚本（它会 exec java -jar jenkins.war "$@"）' \
      'exec /usr/local/bin/jenkins.sh "$@"' \
    > /usr/local/bin/start-jenkins.sh \
    && chmod +x /usr/local/bin/start-jenkins.sh

# ── 运行身份与 JENKINS_HOME ───────────────────────────────────
#
# ⚠️ 以 root 运行，且 JENKINS_HOME 放在 /root 下 —— 与基底的默认
#    （jenkins 用户 + /var/jenkins_home）不同，这是有意为之。
#
# 【为什么】部署平台的持久化只覆盖 /root 与平台自建用户的家目录，/var 不在其中。
#    而 JENKINS_HOME 装着全部 job、配置与凭据 —— 容器一重建就全丢，
#    重新配置要装插件、建凭据、建 job。放在 /root 下才能被覆盖到。
#
# 【为什么两者必须一起改】/root 的权限是 700，jenkins 用户连进入目录都不行，
#    文件权限再对也读不到。这与之前证书挂载遇到的是同一类问题 ——
#    只改 JENKINS_HOME 而不改用户，结果是起不来。
#
# 【代价，已知并接受】
#    ① 以 root 运行是官方不推荐的，启动日志会有相应提示，功能不受影响
#    ② 流水线产出的文件为 root 属主 —— 本容器只有一人使用，无影响
#    ③ 容器内 root ≠ 宿主机 root，除非存在容器逃逸漏洞
#    ④ 若平台将来提供其它持久化方式，应改回 jenkins 用户 + 挂载该路径 ——
#       改用户是「没有持久化机制时的将就」，不是更优解
ENV JENKINS_HOME=/root/jenkins_home
RUN mkdir -p /root/jenkins_home

USER root

# tini 已在基底中，用做 init 以便正确转发信号（Ctrl-C / docker stop）
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/start-jenkins.sh"]

# Jenkins 界面与 agent 端口（基础镜像已声明，此处重申以免被误删）
EXPOSE 8080
EXPOSE 50000
