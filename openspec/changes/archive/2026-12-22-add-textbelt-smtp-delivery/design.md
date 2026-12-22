# Design

## Context

- 后端源码根为 `pandora_server/src/`，测试源码根为 `pandora_server/src/com/pandora/server/tests/`，资源目录为 `pandora_server/src/resources/`（见 `pom.xml` 的非标准布局说明）。
- 公共基础已有 `services/shared/oss/` 的归属模式与 `standard--backend-object-storage` SPEC 对应关系；公共基础不建 `Module`/接口门面，不冒充业务目录（见 `standard--code-style`）。
- 现有 `HolidayCalendarModule/JdkHolidayHttpTransport` 使用 JDK `HttpClient` 与有限超时；现有代码统一使用 `tools.jackson`（Jackson 3）的 `JsonMapper`。当前仓库没有 `spring-boot-starter-mail`，也没有任何短信/邮件发送实现。
- 现有 `application.yml` 已通过 `.env` optional import 和 `${ENV:default}` 绑定外部配置；Jenkins 与 dev 部署脚本均把部署目标上的环境文件通过 `--env-file` 注入容器（`Jenkinsfile` 使用 `$DEPLOY_DIR/ai.env`，`deploy/deploy-dev.sh` 使用 `/opt/pandora/dev.env`）。
- PR157 变更 `trigger-contract-expiry-admin-reminders` 通过 `EmployeeContractExpiryReminderSender` 对接本公共能力：构造器注入 `MessageDelivery`，业务侧组装合同提醒模板后委托 `sendSms`/`sendEmail` 并返回公共 `SendResult`，公共层不接管合同提醒业务语义。

## Goals / Non-Goals

**Goals:**

- 在 `services/shared/messaging/` 提供最小、可直接注入的 `MessageDelivery`，业务只需调用 `sendSms(phone, text)` 与 `sendEmail(email, subject, text)`。
- Textbelt 走真实 `https://textbelt.com/text` 表单协议；SMTP 复用 Spring Boot 管理的 `JavaMailSender`；两者都支持默认无配置装配、显式结果、有限超时、无自动重试。
- 只改必要构建/配置/样例文件，并在既有部署环境文件通路中传递 SMTP 与 TEXTBELT 键。
- 测试不 mock 整个发送能力，使用真实本机 HTTP/SMTP 协议接收器覆盖成功、拒绝、超时、畸形响应与无配置。

**Non-Goals:**

- 不新增业务 REST API、数据库表、outbox、去重账本、重试队列、调度器、业务 `Module`/接口门户/额外抽象层或旧库兼容备份。
- 不改变合同提醒的业务模板内容、调用时机、管理员读取或调度语义。
- 不实现自己的 SMTP 协议，不引入 Textbelt 之外的额外 HTTP SDK，不自动触发真实外发，不写入真实凭据、手机号或授权码。
- 不修改 Jenkins/CD 流程定义，不新建秘密平台、ECS 侧机制或新的部署入口；沿用现有 `--env-file` 通路与键清单。

## Decisions

1. **能力归属与代码落点。** 新 SPEC 命名为 `standard--backend-message-delivery`，对应公共实现目录 `pandora_server/src/com/pandora/server/services/shared/messaging/` 与测试目录 `pandora_server/src/com/pandora/server/tests/shared/messaging/`，不新建 `Module`、`Repository`、接口门面或业务包装。类保持三个：
   - `MessageDeliveryProperties`：`@ConfigurationProperties(prefix = "pandora.messaging")`，承载 `textbelt.apiKey`（默认空）、`textbelt.connectTimeoutMs`（默认 3000）、`textbelt.requestTimeoutMs`（默认 8000）与 `mail.from`（默认空）；构造/初始化校验超时为正数且有限，但默认空配置必须可装配。
   - `MessagingConfiguration`：`@Configuration(proxyBeanMethods = false)` + `@EnableConfigurationProperties(MessageDeliveryProperties.class)`，注册唯一 `MessageDelivery` bean；构造时通过 `ObjectProvider<JavaMailSender>` 取 `getIfAvailable()`，因此无 SMTP 自动配置或无配置时仍可装配。该配置不限定 profile，默认无配置即返回 `UNCONFIGURED`。
   - `MessageDelivery`：公开两个发送方法，内部直接实现 Textbelt HTTP 与 SMTP JavaMail 两条窄路径，不拆额外接口/委托层。公开返回类型为嵌套 `record SendResult(Status status, String detail)` 与 `enum Status { UNCONFIGURED, ACCEPTED, FAILED }`；`detail` 保留可读的内部诊断原因（含 Textbelt 上游原因如 quota/unsupported），不包含配置密钥、手机号、邮箱或原文正文，不建立额外脱敏平台或原因分类框架。

2. **发送结果与异常处理。** 两个入口先判断各自配置，再校验输入；未配置直接返回 `UNCONFIGURED`，不对外发请求。已配置时的非法手机号/邮箱/空正文/空标题返回 `FAILED` 且不发请求。Textbelt 超时、连接/IO 错误、非 2xx、`JsonMapper` 解析失败、响应 `success` 非 `true` 均返回 `FAILED`；其中 `success=false` 保留上游可读原因到 `detail`。SMTP 连接拒绝、地址/内容构造错误、拒收、超时与 `MailException`/`MessagingException` 均返回 `FAILED`，不让未分类异常逃逸；`InterruptedException` 恢复线程中断标志后返回 `FAILED`。`ACCEPTED` 只表示 Textbelt 返回成功或 SMTP 接收端完成接收，不表示终端送达；两条路径均不重试、不排队。配置的 Textbelt key、手机号、邮箱、正文与 SMTP 口令不写日志。

3. **Textbelt 协议与号码规范化。** 真实生产端点为常量 `https://textbelt.com/text`；`MessageDelivery` 构造时创建并复用一个 JDK 17 `HttpClient`，设置有限连接超时；每次 POST 使用有限请求超时，请求体为 UTF-8 `application/x-www-form-urlencoded`，精确字段为 `phone`、`message`、`key`，不做自动重试。为协议测试提供公开构造入口（可覆盖 endpoint 为 `http://127.0.0.1:<port>/text`，并在未提供 key 时保持未配置），生产 bean 不暴露 endpoint 环境键。单次请求的有限超时以请求开始时的截止时间覆盖响应头与完整响应正文读取：通过 `HttpClient.sendAsync` 等待完成，超时即取消并以 `FAILED` 返回，避免响应头先到、正文迟到时越过时限。号码规范化：去除首尾空白及内部空格/连字符后，`1[3-9]\d{9}` 与 `861[3-9]\d{9}` 转为 `+86` 加 11 位号码；合法 `+` 国际号（`+` 后 8–15 位数字、首位非 0）原样保留；其他形式在 HTTP 前返回 `FAILED`。响应统一用 `tools.jackson.databind.json.JsonMapper.builder().build()` 解析，仅 HTTP 2xx 且 JSON `success` 为布尔 `true` 时返回 `ACCEPTED`；HTTP 200 且 `success=false` 必须返回 `FAILED`，并将响应 JSON 的 `error`（或 `message`）等上游可读原因（如 quota、unsupported）保留到 `detail`，不把请求 key 拼入 detail 或日志，不新增脱敏平台/分类框架。API key 只来自 `pandora.messaging.textbelt.api-key` 绑定的 `TEXTBELT_API_KEY`，默认空；值为 `textbelt` 仅在用户显式配置时生效，不做测试/预发自动切换。

4. **SMTP 配置与 JavaMailSender 使用。** `pom.xml` 新增 `spring-boot-starter-mail`（由现有 Spring Boot 4.1.1 parent 管理版本）。`application.yml` 增加：
   - `spring.mail.host: ${SMTP_HOST:}`、`port: ${SMTP_PORT:25}`、`username: ${SMTP_USERNAME:}`、`password: ${SMTP_PASSWORD:}`、`default-encoding: UTF-8`；
   - `spring.mail.properties.mail.smtp.auth: ${SMTP_AUTH:false}`、`mail.smtp.starttls.enable: ${SMTP_STARTTLS_ENABLED:false}`、`mail.smtp.starttls.required: ${SMTP_STARTTLS_ENABLED:false}`、`mail.smtp.ssl.enable: ${SMTP_SSL_ENABLED:false}`、`mail.smtp.connectiontimeout: ${SMTP_CONNECTION_TIMEOUT_MS:5000}`、`mail.smtp.timeout: ${SMTP_READ_TIMEOUT_MS:5000}`、`mail.smtp.writetimeout: ${SMTP_WRITE_TIMEOUT_MS:5000}`；
   - `pandora.messaging.mail.from: ${SMTP_FROM:}`。
   Spring Boot 负责创建 `JavaMailSender`；`sendEmail` 在 `mailSender == null`、无法从 `JavaMailSenderImpl` 读到非空主机，或 `pandora.messaging.mail.from` 为空时返回 `UNCONFIGURED`。发送时创建 `MimeMessage`，用 `MimeMessageHelper(message, false, "UTF-8")` 设置 `from`、`to`、UTF-8 标题与纯文本正文（`setText(text, false)`），再调用 `mailSender.send`。587 STARTTLS、465 SSL、带认证的 25 普通 SMTP 与无认证无 TLS 测试配置都只通过上述配置开关实现；开启 STARTTLS 时 `enable` 与 `required` 同为 `true`，服务器未声明或无法完成升级时 JavaMail 失败且不会发送认证信息或邮件正文；显式关闭 TLS/SSL 时 `enable`/`required`/`ssl.enable` 均为 `false`，保持普通认证 SMTP；25 普通 SMTP 通过 `SMTP_AUTH=true`、`SMTP_STARTTLS_ENABLED=false`、`SMTP_SSL_ENABLED=false` 表达，无 TLS/SSL 不限本机场景。密码从部署环境既有秘密变量注入，不进入仓库。

5. **依赖关系与 PR157 对齐。** PR157 的 `EmployeeContractExpiryReminderSender` 注入 `MessageDelivery`，把 `sendSms`/`sendEmail` 委托为 `messageDelivery.sendSms(phone, text)` / `messageDelivery.sendEmail(email, subject, text)`，业务方法直接返回公共 `MessageDelivery.SendResult`（不新增本地同名结果 enum）；合同提醒的 `Reminder` 字段、两个业务签名、业务模板、调度和联系人读取语义保持已明确契约。本 change 提供公共能力与接口契约。

6. **部署传递。** 现有 `Jenkinsfile` 与 `deploy/deploy-dev.sh` 通过 `docker run --env-file` 完整传入部署目标环境文件；新增键放入同一忽略环境文件（dev 为 `/opt/pandora/dev.env`，Jenkins 路径为 `$DEPLOY_DIR/ai.env`，权限沿用 600）即可，无需新平台或新挂载。键清单：`SMTP_HOST`、`SMTP_PORT`、`SMTP_USERNAME`、`SMTP_PASSWORD`、`SMTP_FROM`、`SMTP_AUTH`、`SMTP_STARTTLS_ENABLED`、`SMTP_SSL_ENABLED`、`SMTP_CONNECTION_TIMEOUT_MS`、`SMTP_READ_TIMEOUT_MS`、`SMTP_WRITE_TIMEOUT_MS`、`TEXTBELT_API_KEY`、`TEXTBELT_CONNECT_TIMEOUT_MS`、`TEXTBELT_REQUEST_TIMEOUT_MS`。`.env.example` 只列空占位键；真实值由部署环境注入，不进入仓库。

7. **测试设施与范围。** 新增测试设施只放在 `tests/shared/messaging/`：`LocalTextbeltServer` 用 `com.sun.net.httpserver.HttpServer` 记录请求并返回可配置响应/首部前延迟/首部后正文延迟；`LocalSmtpServer` 用 `ServerSocket` 实现最小真实 SMTP 对话（EHLO/MAIL/RCPT/DATA/QUIT），可配置拒收、读响应延迟、声明 AUTH 并记录认证尝试与捕获原始 MIME，不声明 STARTTLS 以验证升级不可用失败。不引入新测试库。测试不启动 SQL/后端容器，不 mock `MessageDelivery`，不新增 SPEC 检查器；配置与参数绑定由 `MessageDeliveryConfigurationTest` 的真实 Spring 装配验证，部署沿用现有 `--env-file` 通路，不新增静态配置检查脚本。

## Risks / Trade-offs

- **无 outbox/重试**：应用在外部调用失败或进程中断时不会补发，业务侧若重跑会重复发送；这是本变更明确的非目标，合同提醒的重复风险由既有计划和后续决策承担，不在此引入队列或账本。
- **`ACCEPTED` 语义**：上游接收不等于终端送达；调用方必须按 `SendResult` 状态理解，不能把 `ACCEPTED` 展示为“已送达”。测试通过拒绝与失败场景防止误报。
- **Textbelt 测试 key 限额**：官方公共测试 key 每天一条；默认保持空，只有显式配置 `textbelt` 才会使用，避免普通调用误耗额度；自动化测试不触发真实外发验证。
- **SMTP 配置误用**：`SMTP_AUTH`、STARTTLS/SSL 必须与端口匹配；25 普通 SMTP 可显式启用认证并关闭 TLS/SSL，本机无认证无 TLS 只是同一组开关的测试配置。配置绑定测试覆盖 587/465/25 属性，真实 TLS 握手和外发不作为自动化测试。
- **部署键依赖现有环境文件**：若部署环境文件未写入新键，应用仍可启动但发送返回 `UNCONFIGURED`；因此环境文件需按清单写入键并保持 600 权限，仓库不保存真实值。
