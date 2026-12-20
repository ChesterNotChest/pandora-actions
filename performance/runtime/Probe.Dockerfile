ARG BASE_IMAGE=maven:3.9.16-eclipse-temurin-17
FROM ${BASE_IMAGE}
# The default base is the official Maven/JDK 17 image used by the HTTP/JVM facility.
# Where Docker Hub is unreachable the caller may pass a real, digest-pinned JDK 17
# base and the packages it still needs (for example ubuntu:22.04 with
# openjdk-17-jre-headless); APT_MIRROR then has to be 0 because that base keeps the
# stock archive.ubuntu.com sources instead of the deb822 ubuntu.sources file.
ARG APT_PACKAGES="sysstat iproute2"
ARG APT_MIRROR=1
RUN if [ "$APT_MIRROR" = "1" ]; then \
      sed -i 's|http://archive.ubuntu.com|https://mirrors.aliyun.com|g;s|http://security.ubuntu.com|https://mirrors.aliyun.com|g' /etc/apt/sources.list.d/ubuntu.sources; \
    fi \
 && apt-get update \
 && apt-get install -y --no-install-recommends ${APT_PACKAGES} \
 && rm -rf /var/lib/apt/lists/*
