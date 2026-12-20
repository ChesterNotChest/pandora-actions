# Reuse the cached Python/load image and add the locally cached JDK and JMeter.
# Build context is outputs/tools so no download is needed during image build.
FROM python:3.12-slim AS base
RUN pip install --no-cache-dir pymysql==1.1.2 bcrypt==4.3.0 cryptography
FROM pandora-runtime-probe AS jdk
FROM base
COPY --from=jdk /usr/lib/jvm/java-17-openjdk-amd64 /opt/java
COPY --from=jdk /etc/java-17-openjdk /etc/java-17-openjdk
COPY apache-jmeter-5.6.3 /opt/jmeter
ENV JAVA_HOME=/opt/java
ENV PATH=/opt/java/bin:/opt/jmeter/bin:/usr/local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin
ENV JMETER_BIN=/opt/jmeter/bin/jmeter
WORKDIR /perf
