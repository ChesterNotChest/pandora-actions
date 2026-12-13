FROM maven:3.9.16-eclipse-temurin-17
RUN sed -i 's|http://archive.ubuntu.com|https://mirrors.aliyun.com|g;s|http://security.ubuntu.com|https://mirrors.aliyun.com|g' /etc/apt/sources.list.d/ubuntu.sources && apt-get update && apt-get install -y --no-install-recommends sysstat iproute2
