# Test Plan

本计划定位器均已创建并核对实际断言，`[X]` 表示映射有效而非测试执行记录；执行结果见本地测试日志。测试不 mock 整个发送能力，不启动 SQL/后端容器，也不包含真实凭据、手机号或自动真实外发。

## standard--backend-message-delivery

### Requirement: 公共发送能力与业务分责

#### Scenario: 调用方内容交由公共发送能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::sendsFormUrlEncodedWithPhoneMessageAndKey
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::sendsUtf8PlainTextMimeWithFromToSubjectAndBody
- Assertion scope: 两个调用场景分别传入不同收件人及中文内容，本机 HTTP/SMTP 接收器收到与调用方传入一致的手机号/短信正文及邮箱/标题/正文，公共发送对象仅以配置和邮件发送器装配即可发送，不需要业务仓储或联系人查询。
- Coverage note: 仅用独立测试调用方验证公共层不替换内容，不验证未实现的其他业务调用。

#### Scenario: 无配置调用不产生业务或外部副作用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::assemblesWithoutConfigurationAndReturnsUnconfigured
- Assertion scope: 以默认空配置装配只含公共发送能力的最小上下文成功；`sendSms` 与 `sendEmail` 均返回 `UNCONFIGURED`，且未创建任何外部连接或 HTTP 请求计数为零。
- Coverage note: 无业务数据访问由公共类不依赖仓储/业务服务的实现结构保证，测试不启动业务上下文。

### Requirement: 发送结果与上游接收语义

#### Scenario: 默认无配置可装配且返回未配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::assemblesWithoutConfigurationAndReturnsUnconfigured
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::unconfiguredHostOrFromReturnsUnconfiguredWithoutConnection
- Assertion scope: 默认无配置的 Spring 上下文成功装配 `MessageDelivery`；两个发送方法均返回 `UNCONFIGURED`；SMTP 主机或发件人为空时邮件调用返回 `UNCONFIGURED` 且本机 SMTP 接收器连接数为零。
- Coverage note: 两个测试分别覆盖整体默认装配与 SMTP 单字段缺失。

#### Scenario: 上游接收才返回已接收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::sendsFormUrlEncodedWithPhoneMessageAndKey
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::sendsUtf8PlainTextMimeWithFromToSubjectAndBody
- Assertion scope: Textbelt 接收器返回 HTTP 200 与 `success=true` 时结果为 `ACCEPTED`；SMTP 接收器接受 `DATA` 完成后结果为 `ACCEPTED`；结果状态仅表示上游接收，测试不将状态解释为终端送达。

#### Scenario: 上游拒绝或异常返回失败且不重试

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::successFalseHttpErrorsMalformedJsonAndTimeoutReturnFailedWithoutRetry
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::headersFirstThenDelayedBodyStillTimesOutBounded
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::invalidPhoneOrContentReturnsFailedWithoutRequest
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::connectionRefusedSmtpRejectionAndReadTimeoutReturnFailedWithoutRetry
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::invalidRecipientOrContentReturnsFailedWithoutConnection
- Assertion scope: Textbelt HTTP 200 `success=false`、HTTP 500、畸形 JSON、请求超时（含响应头先到、正文延迟超过时限）、非法手机号/正文均返回 `FAILED` 且外部请求次数不超过一次，超时 `detail` 为 `request timed out`；`success=false` 的上游原因（如 quota、unsupported）保留在 `SendResult.detail` 中且不含配置 key；SMTP 拒绝连接、550 拒收、读超时、非法邮箱/内容均返回 `FAILED` 且不重试、不抛出未分类异常。
- Coverage note: 连接超时通过有限配置与失败路径验证，未单独制造慢连接超时；响应正文超时由 `headersFirstThenDelayedBodyStillTimesOutBounded` 在 500ms 请求时限下对首部后延迟 1500ms 正文验证按 1200ms 内失败返回。

### Requirement: Textbelt 短信协议与号码规范化

#### Scenario: 表单字段与真实端点

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::sendsFormUrlEncodedWithPhoneMessageAndKey
- Assertion scope: 本机 HTTP 接收器断言收到 `POST /text`、`Content-Type` 为 `application/x-www-form-urlencoded` 且字符集 UTF-8，表单解码后的 `phone`、`message`、`key` 与规范化号码、中文正文和显式测试 key 一致。
- Coverage note: 生产端点常量 `https://textbelt.com/text` 由配置/实现静态审阅确认，测试用构造参数指向本机接收器。

#### Scenario: 号码规范化与保留国际号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::normalizesChineseMobileAndPreservesInternationalNumber
- Assertion scope: 11 位中国手机号、`86` 前缀与 `+86` 前缀均发送 `+86` 加 11 位号码；合法 `+` 国际号原样发送；非法号码返回 `FAILED` 且接收器请求数不增加。

#### Scenario: success=false、非 2xx、畸形 JSON 与超时均失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::successFalseHttpErrorsMalformedJsonAndTimeoutReturnFailedWithoutRetry
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/TextbeltSmsDeliveryTest.java::headersFirstThenDelayedBodyStillTimesOutBounded
- Assertion scope: 分别返回 HTTP 200 且 `success=false`（响应 `error` 字段含 quota/unsupported 等上游原因，兼容 `message` 回退）、HTTP 500、截断/畸形 JSON、响应头延迟超过配置请求超时、先返回响应头再延迟正文超过配置请求超时时结果均为 `FAILED`；每个用例接收器只收到一次请求，`success=false` 不返回 `ACCEPTED`，其 `detail` 保留上游可读原因且不包含配置 key，超时 `detail` 为 `request timed out` 且总耗时受时限约束。

#### Scenario: 默认空密钥与显式测试密钥

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::bindsTextbeltAndSmtpConfigurationWithDefaultsAndTimeouts
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::assemblesWithoutConfigurationAndReturnsUnconfigured
- Assertion scope: 未设置 `TEXTBELT_API_KEY` 时绑定值为空且调用返回 `UNCONFIGURED`；显式设置 `pandora.messaging.textbelt.api-key=textbelt` 时绑定为该值且可发起请求。
- Coverage note: 不发起真实 Textbelt 请求，源码与配置模板无预置测试 key 由实现配置核对，不新增静态检查脚本。

### Requirement: SMTP 邮件协议与配置

#### Scenario: UTF-8 纯文本 MIME 与收发件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::sendsUtf8PlainTextMimeWithFromToSubjectAndBody
- Assertion scope: 本机无认证无 TLS 的真实 SMTP 接收器收到配置的发件人与调用方收件人；从原始 MIME 解析后标题、正文中文与传入值一致，正文为 `text/plain`、字符集 UTF-8，HTML 正文未设置。

#### Scenario: STARTTLS、SSL 与普通认证 SMTP 配置绑定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::bindsStartTlsSslAndPlainAuthSmtpForBootMailSender
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::applicationYmlCouplesStartTlsRequiredToEnabledSwitch
- Assertion scope: 以端口 587 与 `SMTP_STARTTLS_ENABLED=true` 装配后 `JavaMailSenderImpl` 端口为 587、`mail.smtp.starttls.enable` 与 `mail.smtp.starttls.required` 均为 `true`；以端口 465 与 `SMTP_SSL_ENABLED=true` 装配后端口为 465、`mail.smtp.ssl.enable` 为 `true` 且 STARTTLS `enable`/`required` 为 `false`；以端口 25、`SMTP_AUTH=true`、`SMTP_STARTTLS_ENABLED=false`、`SMTP_SSL_ENABLED=false` 装配后绑定用户名/口令且认证为 `true`、TLS/SSL 为 `false`、`required` 为 `false`；同时断言连接/读取/写入超时属性绑定；`application.yml` 的 `starttls.enable` 与 `starttls.required` 均绑定到 `${SMTP_STARTTLS_ENABLED:false}`。
- Coverage note: 属性绑定不进行真实 TLS 证书握手；真实协议行为由下方 STARTTLS 升级不可用与普通认证 SMTP 用例覆盖。

#### Scenario: STARTTLS 开启但升级不可用时失败且不泄露认证与正文

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::startTlsRequiredFailsWithoutAuthOrMessageWhenUpgradeUnavailable
- Assertion scope: 本机 SMTP 接收器声明 `AUTH PLAIN` 但不声明 STARTTLS；客户端配置认证、`mail.smtp.starttls.enable=true` 与 `mail.smtp.starttls.required=true` 后发送返回 `FAILED`；连接数为一次，接收器认证尝试次数为零，且未收到 `MAIL FROM`、`RCPT TO` 或邮件正文。
- Coverage note: 以真实本机 SMTP 对话验证升级不可用时不会退化到明文认证或投递，不进行真实 TLS 证书握手。

#### Scenario: 显式关闭 TLS 与 SSL 时普通认证 SMTP 仍发送

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::plainSmtpWithTlsExplicitlyDisabledStillAuthenticatesAndSends
- Assertion scope: 本机 SMTP 接收器声明 `AUTH PLAIN`；客户端配置认证且 `mail.smtp.starttls.enable=false`、`mail.smtp.starttls.required=false`、`mail.smtp.ssl.enable=false` 后完成认证并收到邮件正文，返回 `ACCEPTED`，连接与认证尝试各一次。

#### Scenario: 连接拒绝、SMTP 拒收与超时失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::connectionRefusedSmtpRejectionAndReadTimeoutReturnFailedWithoutRetry
- Assertion scope: 指向已关闭本机端口、对 `RCPT TO` 返回 550、以及接受连接后延迟响应的本机 SMTP 接收器时调用均返回 `FAILED`；读超时在有限时间内结束，连接/发送尝试不自动重试。
- Coverage note: 连接超时未单独制造慢握手，由读取超时与有限配置覆盖失败有界性。

#### Scenario: 缺少主机或发件人返回未配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/SmtpEmailDeliveryTest.java::unconfiguredHostOrFromReturnsUnconfiguredWithoutConnection
- Assertion scope: `SMTP_HOST` 为空或 `SMTP_FROM` 为空时 `sendEmail` 返回 `UNCONFIGURED`，本机 SMTP 接收器未收到连接。

### Requirement: 外部配置与部署注入

#### Scenario: 环境变量决定配置且缺省可装配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::assemblesWithoutConfigurationAndReturnsUnconfigured
  - [X] pandora_server/src/com/pandora/server/tests/shared/messaging/MessageDeliveryConfigurationTest.java::bindsTextbeltAndSmtpConfigurationWithDefaultsAndTimeouts
- Assertion scope: 缺省空配置可装配且两个发送入口返回 `UNCONFIGURED`；显式设置 SMTP 主机/端口/用户名/口令/发件人、认证、`SMTP_STARTTLS_ENABLED`/`SMTP_SSL_ENABLED` 与超时及 TEXTBELT key/超时后，配置属性与 Spring Boot 邮件发送器绑定到对应值。
- Coverage note: 仓库配置模板占位与无真实值由实现配置核对，不新增静态检查脚本，真实部署环境文件注入与真实外发不在自动化测试中执行。
