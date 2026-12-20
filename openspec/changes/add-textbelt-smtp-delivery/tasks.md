# Tasks

## 1. 构建、外部配置与装配

- [x] 1.1 在 `pandora_server/pom.xml` 增加 Spring Boot 管理的 `spring-boot-starter-mail`；在 `pandora_server/src/resources/application.yml` 增加 `spring.mail.*`（含 `SMTP_HOST`/`SMTP_PORT`/`SMTP_USERNAME`/`SMTP_PASSWORD`/`SMTP_FROM`/`SMTP_AUTH`/`SMTP_STARTTLS_ENABLED`/`SMTP_SSL_ENABLED`/连接-读取-写入超时）与 `pandora.messaging.textbelt.*`、`pandora.messaging.mail.from` 的环境绑定；在 `.env.example` 只增加占位键和安全默认，不写入真实主机、邮箱、手机号、密码或授权码。验证：编译通过，配置键名与 design 一致。
- [x] 1.2 实现 `services/shared/messaging/MessageDeliveryProperties`、`MessagingConfiguration` 与 `MessageDelivery` 的公共返回类型（`SendResult`/`Status`）、默认无配置装配、输入校验与外部调用骨架；使用 `ObjectProvider<JavaMailSender>` 保证无 SMTP bean 时仍可装配。验证：编译通过且默认装配不初始化外部连接。
- [x] 1.3 新增 `pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java`，实现 `assemblesWithoutConfigurationAndReturnsUnconfigured`、`bindsTextbeltAndSmtpConfigurationWithDefaultsAndTimeouts`、`bindsStartTlsSslAndPlainAuthSmtpForBootMailSender`，用真实 Spring 装配验证缺省 `UNCONFIGURED`、TEXTBELT key/超时默认与显式绑定、SMTP 587 STARTTLS / 465 SSL / 25 认证普通 SMTP 及超时属性。验证：运行该测试类通过。映射：`standard--backend-message-delivery` / `公共发送能力与业务分责` / `无配置调用不产生业务或外部副作用`；`发送结果与上游接收语义` / `默认无配置可装配且返回未配置`；`Textbelt 短信协议与号码规范化` / `默认空密钥与显式测试密钥`；`SMTP 邮件协议与配置` / `STARTTLS、SSL 与普通认证 SMTP 配置绑定`、`缺少主机或发件人返回未配置`；`外部配置与部署注入` / `环境变量决定配置且缺省可装配`。

## 2. Textbelt 短信协议

- [x] 2.1 在 `MessageDelivery` 实现 Textbelt 发送：复用构造时创建的 JDK 17 `HttpClient`，有限连接/请求超时、无自动重试；号码规范化（中国 11 位/86/+86 到 E.164、保留合法 `+` 国际号、非法返回 `FAILED`）；UTF-8 表单 POST `phone`/`message`/`key`，生产端点 `https://textbelt.com/text`，测试构造入口可覆盖本机 endpoint；用 `tools.jackson` `JsonMapper` 解析，仅 HTTP 2xx 且 `success=true` 返回 `ACCEPTED`，`success=false`/错误/畸形/超时返回 `FAILED` 并在 `detail` 保留上游可读原因且不包含 key；日志不写 key、号码与正文。验证：代码检查与 2.2 测试通过。
- [x] 2.2 新增本机 HTTP 接收器 `LocalTextbeltServer` 及 `TextbeltSmsDeliveryTest`，实现 `sendsFormUrlEncodedWithPhoneMessageAndKey`、`normalizesChineseMobileAndPreservesInternationalNumber`、`successFalseHttpErrorsMalformedJsonAndTimeoutReturnFailedWithoutRetry`、`invalidPhoneOrContentReturnsFailedWithoutRequest`，断言表单字段、UTF-8、号码、成功/失败/原因保留/无自动重试与非法输入不发请求。验证：运行 `TextbeltSmsDeliveryTest` 通过。映射：`standard--backend-message-delivery` / `公共发送能力与业务分责` / `调用方内容交由公共发送能力`；`发送结果与上游接收语义` / `上游接收才返回已接收`、`上游拒绝或异常返回失败且不重试`；`Textbelt 短信协议与号码规范化` / `表单字段与真实端点`、`号码规范化与保留国际号`、`success=false、非 2xx、畸形 JSON 与超时均失败`。

## 3. SMTP 邮件协议

- [x] 3.1 在 `MessageDelivery` 实现 SMTP 发送：读取 `JavaMailSenderImpl` 主机与配置发件人判断 `UNCONFIGURED`；校验邮箱/主题/正文；用 `MimeMessageHelper(message, false, "UTF-8")` 设置收发件人、UTF-8 标题与纯文本正文后调用 `mailSender.send`；捕获连接拒绝/拒收/超时/邮件异常返回 `FAILED`，不自动重试、不输出凭据与收件内容。验证：代码检查与 3.2 测试通过。
- [x] 3.2 新增本机 SMTP 协议接收器 `LocalSmtpServer` 及 `SmtpEmailDeliveryTest`，实现 `sendsUtf8PlainTextMimeWithFromToSubjectAndBody`、`connectionRefusedSmtpRejectionAndReadTimeoutReturnFailedWithoutRetry`、`unconfiguredHostOrFromReturnsUnconfiguredWithoutConnection`、`invalidRecipientOrContentReturnsFailedWithoutConnection`，断言真实 SMTP 对话、MIME 解码、收发件人/标题/正文、UTF-8 纯文本、拒绝连接/拒收/读超时失败与无配置不连接。验证：运行 `SmtpEmailDeliveryTest` 通过。映射：`standard--backend-message-delivery` / `公共发送能力与业务分责` / `调用方内容交由公共发送能力`；`发送结果与上游接收语义` / `上游接收才返回已接收`、`上游拒绝或异常返回失败且不重试`；`SMTP 邮件协议与配置` / `UTF-8 纯文本 MIME 与收发件人`、`连接拒绝、SMTP 拒收与超时失败`、`缺少主机或发件人返回未配置`。

## 4. 定向验证与产物核对

- [x] 4.1 在 `pandora_server` 目录使用现有 `.\mvnw.cmd` 运行本 change 三个测试类：`.\mvnw.cmd "-Dtest=MessageDeliveryConfigurationTest,TextbeltSmsDeliveryTest,SmtpEmailDeliveryTest" test`；修正必要失败，不执行其他业务测试或模拟 CI/CD。验证：三个测试类全部通过并记录真实命令与结果。
- [x] 4.2 按实际测试代码与运行结果勾选本 change `test-plan.md` 定位器与相关 tasks，确认未新增静态 SPEC/配置检查器、未改 Jenkins/部署流程、未写入真实凭据，并运行 `openspec validate add-textbelt-smtp-delivery --strict`。验证：校验通过且 tasks/test-plan 勾选与真实测试一致。
