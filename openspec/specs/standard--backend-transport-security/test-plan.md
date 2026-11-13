# standard--backend-transport-security Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 对外服务使用加密传输

#### Scenario: HTTPS 可访问

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:76-80：`server.ssl.enabled` 等经环境变量注入
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:163-167：部署时注入 `SSL_ENABLED=true`、keystore 路径与口令
  - [ ] 覆盖缺口：无自动化断言"以 HTTPS 访问 `/admins` 根路径返回正常页面"
- Assertion scope: 加密监听已接通，根页面 HTTPS 可访问未单测。

#### Scenario: HTTPS 下深层路由可用

- Test/check:
  - [ ] 覆盖缺口：无 HTTPS 下的深层路由验收用例；HTTP 层深链回退见 `AdminWebConfigTest.java:135-148`，但不含证书与协议
- Assertion scope: 缺协议维度证据，仅有 HTTP 层回退行为。

#### Scenario: 健康检查端点经 HTTPS 可用

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:182-196：发布后以 `curl -fsSk https://$DEPLOY_HOST:$APP_PORT/actuator/health` 轮询 60 次，失败即令流水线失败
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:82-90：health 端点已暴露
- Assertion scope: 真实部署环境以 HTTPS 探活成功作为发布门槛。

### Requirement: 明文请求不可用

#### Scenario: 明文请求被拒

- Test/check:
  - [ ] 覆盖缺口：无"对加密端口发明文 HTTP 请求"的自动化用例；`application.yml:76-80` 只有 ssl 开关，未断言明文不被接受
- Assertion scope: 明文拒绝未见任何可执行检查。

### Requirement: 证书为自签名且包含访问地址

#### Scenario: 证书包含 IP SAN

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:112-117：`openssl req -x509 ... -addext "subjectAltName=IP:${PUBLIC_IP},DNS:localhost,IP:127.0.0.1"`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:25-32：公网 IP 自动探测，失败则要求显式指定
- Assertion scope: 生成命令把访问用 IP 写入 SAN。

#### Scenario: 证书可用且未过期

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:113：`-days 825` 有效期
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:187：`curl -fsSk` 默认校验有效期，握手成功即证明在有效期内
- Assertion scope: 有效期由生成参数固定，握手成功作为运行期证据。

#### Scenario: 任一侧不成立则握手失败

- Test/check:
  - [ ] 覆盖缺口：无负向握手用例（缺证书或客户端不信任时的失败路径）；客户端信任规则归 `standard--client-certificate-trust`，本规格侧无验证
- Assertion scope: 只有正向握手证据，无失败侧断言。

#### Scenario: 证书为自签名

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:113-117：`openssl req -x509` 自签名，`-subj "/C=CN/O=Pandora/CN=${PUBLIC_IP}"` 未引入 CA
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:92-100：注释说明自签名为该环境唯一可行路径
- Assertion scope: 签发者与主体同为一处 `-subj` 的主体信息，无第三方 CA。

### Requirement: 证书不内嵌于镜像

#### Scenario: 镜像中不含证书

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Dockerfile:30：构建上下文只 `COPY` 一个 `server-*.jar`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/.dockerignore:20-26：`certs`、`.env*`、`.db-password` 均排除在构建上下文外
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/.gitignore:101-107：`*.pem`、`*.p12`、`*.jks`、`*.keystore` 不入库
- Assertion scope: 镜像内不存在证书/私钥来源路径。

#### Scenario: 换证书不需要重建镜像

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:167：证书以 `-v $DEPLOY_DIR/certs:/certs:ro` 挂载，与镜像标签无关
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:108-125：证书已存在则跳过生成，替换文件后重启即可
  - [ ] 覆盖缺口：无"替换挂载卷证书并重启容器后新证书生效、镜像未重建"的自动化验收
- Assertion scope: 证书生命周期与镜像构建解耦，切换过程未见测试。

#### Scenario: 容器能读取证书

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:127-131：`chown 100:101` 目录与文件、目录 `700`、文件 `600`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/deploy/init-ecs.sh:101-106：注释说明 uid 100 与 Dockerfile 的 `pandora` 用户一致，目录权限 700 时也需改属主
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Dockerfile:17-18 与 :32：创建并以 `pandora` 非 root 用户运行
- Assertion scope: 非 root 用户对证书文件与目录均有读写所需权限。

### Requirement: 配置默认关闭且经环境变量启用

#### Scenario: 未注入配置时以明文运行

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:76-80：`enabled: ${SSL_ENABLED:false}`，keystore 默认空
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:67-69：注释说明默认关闭、行为与之前完全一致
- Assertion scope: 未注入时 ssl 关闭，服务以原有 HTTP 端口启动。

#### Scenario: 注入配置后启用加密

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:76-80：`SSL_ENABLED`/`SSL_KEYSTORE`/`SSL_KEYSTORE_PASSWORD`/`SSL_KEYSTORE_TYPE`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:163-167：三者齐备并以 `file:/certs/pandora.p12` 指向挂载卷
- Assertion scope: 注入完整参数后以 PKCS12 keystore 提供服务。

#### Scenario: 镜像中不含环境相关的配置值

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Dockerfile:15-34：`ENV` 只有 `AVATAR_STORAGE_ROOT`，无证书路径、口令或环境地址
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Jenkinsfile:158：环境值经 `--env-file $DEPLOY_DIR/ai.env` 与 `-e` 运行期注入
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/.dockerignore:20-27：`.env*`、`.db-password`、`certs`、`.cache` 不进构建上下文
- Assertion scope: 镜像层不含环境相关配置值。

### Requirement: 健康检查兼容两种状态

#### Scenario: 未启用 TLS 时探活成功

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Dockerfile:45-48：HEALTHCHECK 先试 HTTPS，失败后回退 `http://127.0.0.1:${SERVER_PORT:-8080}/actuator/health`，两者皆失败才 `exit 1`
- Assertion scope: 明文模式下由回退分支探活成功。

#### Scenario: 启用 TLS 时探活成功

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/Dockerfile:41-48：先试 HTTPS 且带 `--no-check-certificate`，避免自签名证书导致误判不健康
- Assertion scope: 加密模式下首个分支即可探活。

### Requirement: 客户端来源地址默认取直接 TCP 对端

#### Scenario: 默认忽略转发头

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:36-51：默认返回 `getRemoteAddr()`，仅 `isTrusted` 命中时才读 `X-Forwarded-For`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:24-32：`@DisplayName("默认不采信任何 XFF，内网直连同样不可信")`，覆盖 `10.1.2.3` 与 `127.0.0.1`
- Assertion scope: 私网/回环对端不自动获得信任，来源仍为对端地址。

#### Scenario: 未命中可信列表

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:34-47：`@DisplayName("显式可信对端才采信 XFF 第一段")`，其中 `192.0.2.5` 不在 `10.0.0.0/8` 内仍取对端地址
- Assertion scope: 已配置可信列表但未命中时忽略转发头。

### Requirement: 可信代理配置只接受显式地址或 IPv4 CIDR

#### Scenario: 空配置没有可信代理

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:65-79：空白配置返回 `List.of()`，空条目被 `continue` 跳过
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:148-150：`trusted-proxies: ${AUTH_TRUSTED_PROXIES:}` 默认空
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:24-32：`new ClientAddress("")` 下不采信任何 XFF
- Assertion scope: 空列表下任何对端都不触发转发头采信。

#### Scenario: 非法配置启动失败

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:81-102：主机名/IPv6 CIDR/无效 IPv4/前缀越界均抛 `IllegalArgumentException`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:62-67：`@DisplayName("非法可信代理配置启动失败，不静默忽略")`，覆盖 `10.0.0.0/99` 与 `proxy.local`
- Assertion scope: 构造期抛异常导致上下文启动失败，不静默降级。

### Requirement: 可信代理匹配只针对直接对端

#### Scenario: 精确可信对端

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:110-113 与 :152-161：显式地址 `trim` 后 `equalsIgnoreCase`，方括号 IPv6 去括号
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:34-40：`new ClientAddress("10.1.2.3")` 时 `10.1.2.3` 对端采信首段
- Assertion scope: 精确相等命中进入转发头处理分支。

#### Scenario: IPv4 CIDR 可信对端

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:114-123：对端与网段按 32 位整数加前缀掩码比较
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:41-43：`10.0.0.0/8` 下的 `10.9.8.7` 采信 XFF
- Assertion scope: 落入网段的对端被认定为可信代理。

### Requirement: 可信对端的 X-Forwarded-For 只取首段

#### Scenario: 采信首段

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:42-48：`split(",", 2)[0].trim()`，只取首段
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:34-40：`@DisplayName("显式可信对端才采信 XFF 第一段")`，`198.51.100.7, 10.1.2.3` 取前者
- Assertion scope: 结果为首段，不是末段或代理自身地址。

#### Scenario: 首段为空回退

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/ClientAddress.java:43-50：首段为空则落到返回 `remote` 的分支
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:49-60：`@DisplayName("可信代理的 XFF 仅逗号或首段为空时回退对端且不抛异常")`
- Assertion scope: 空首段回退到直接对端地址。

#### Scenario: 仅逗号或逗号后只有空白

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/ClientAddressTest.java:49-60：用例数据为 `{",", ",,,", ",   ", ", 198.51.100.7"}`，逐项断言等于 `10.1.2.3` 且 `assertDoesNotThrow`
- Assertion scope: 畸形头不抛异常且回退对端。

#### Scenario: 不解析其他转发头

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/ClientAddress.java:27 与 :42：仅声明并读取 `X-Forwarded-For`，全文无 `Forwarded`/`X-Real-IP`
  - [ ] 覆盖缺口：无针对"只带 `Forwarded` 或 `X-Real-IP`"的测试用例
- Assertion scope: 代码层只存在 XFF 一个转发头读取点，缺对应用例。
