# Proposal

## Why

劳动合同到期提醒（PR157 的 `trigger-contract-expiry-admin-reminders`）已约定通过公共消息发送能力发送短信与邮件；同时仓库缺少可被其他业务复用的公共外部短信与邮件发送能力。沉淀最小、可装配的公共发送能力，并让合同提醒通过 `EmployeeContractExpiryReminderSender` 委托它，可以避免在业务模块里重复实现外部协议。

## What Changes

- 新增公共基础能力 `standard--backend-message-delivery`，代码落在 `pandora_server/src/com/pandora/server/services/shared/messaging/`，测试落在 `pandora_server/src/com/pandora/server/tests/shared/messaging/`。
- 提供通用 `MessageDelivery.sendSms(phone, text)` 与 `MessageDelivery.sendEmail(email, subject, text)`；收件人与发送内容全部由调用方传入，公共层不读取业务数据、不调度、不持久化。
- 统一返回 `SendResult`（`UNCONFIGURED` / `ACCEPTED` / `FAILED`）：默认无配置时可完成 Spring 装配并返回 `UNCONFIGURED`；已配置调用仅在上游明确接收时返回 `ACCEPTED`，否则返回 `FAILED`，不把上游接收说成手机已送达。
- 接入 Textbelt 短信：真实端点 `https://textbelt.com/text`，`application/x-www-form-urlencoded` 提交 `phone` / `message` / `key`；`TEXTBELT_API_KEY` 默认空，官方公共测试 key `textbelt` 只能显式配置；`+86` 中国 11 位手机号规范化为 E.164，已有 `+` 国际号保留；使用复用的 JDK 17 `HttpClient`、有限连接/请求超时、无自动重试，并用项目现有 `tools.jackson` `JsonMapper` 解析响应；HTTP 200 但 `success=false` 必须判为失败，并在 `SendResult.detail` 保留上游可读原因（如 quota、unsupported），不写入配置密钥。
- 接入 SMTP 邮件：增加 Spring Boot 管理的 `spring-boot-starter-mail` 依赖与 `JavaMailSender`，发送 UTF-8 纯文本标题与正文；通过 `SMTP_HOST` / `SMTP_PORT` / `SMTP_USERNAME` / `SMTP_PASSWORD` / `SMTP_FROM` 及 `SMTP_AUTH`、`SMTP_STARTTLS_ENABLED` / `SMTP_SSL_ENABLED`、连接/读取/写入超时配置，支持 587 STARTTLS、465 SSL 以及带认证的 25 普通 SMTP（同时支持本机无认证无 TLS 测试配置）。
- 仅调整 `pandora_server/pom.xml`、`pandora_server/src/resources/application.yml` 与 `.env.example` 承载必要配置；部署仍沿现有 Jenkins → dev 环境文件/`--env-file` 传递 SMTP 与 TEXTBELT 键，不新建秘密平台。
- 测试使用真实本机 HTTP 接收器和真实本机 SMTP 协议接收器验证协议、编码、失败与无配置装配；不新增数据库表、outbox、去重账本、重试队列、调度器、业务 REST API、业务 Module/接口门面包装或旧库兼容备份。

## Capabilities

### New Capabilities

- `standard--backend-message-delivery`: 后端公共外部消息发送能力，定义短信/邮件公共接口与业务分责、结果语义、Textbelt 与 SMTP 协议行为、环境配置与部署注入边界。

### Modified Capabilities

无。现有 `standard--backend-containerized-deployment` 与 `procedure--ci-pipeline` 的环境变量注入和凭据不落库要求已覆盖本变更的部署传递方式，沿用现有机制即可。

## Impact

- 后端公共基础：新增 `services/shared/messaging/`、对应测试目录及配置类/属性类。
- 构建与配置：`pandora_server/pom.xml` 增加 `spring-boot-starter-mail`；`pandora_server/src/resources/application.yml` 增加 `spring.mail.*` 与 `pandora.messaging.*` 外部配置绑定；`.env.example` 增加占位键。
- 依赖关系：`trigger-contract-expiry-admin-reminders` 的合同提醒发送器委托本公共能力，调用 `sendSms(phone, text)` / `sendEmail(email, subject, text)` 并返回公共 `MessageDelivery.SendResult`；本 change 提供公共能力与接口契约，不改变合同提醒的 `Reminder`、模板、调度和联系人读取语义。
- 部署：沿用现有 `/opt/pandora/dev.env`（dev）及 `$DEPLOY_DIR/ai.env`（Jenkins 部署入口）的 `--env-file` 注入方式传递新键，不新增 Jenkins/CD 平台或 ECS 侧新机制。
