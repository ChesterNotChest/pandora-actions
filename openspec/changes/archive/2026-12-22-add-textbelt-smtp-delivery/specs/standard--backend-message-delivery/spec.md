# standard--backend-message-delivery Specification

## Purpose

定义后端公共外部消息发送能力的职责边界、结果语义、Textbelt 短信与 SMTP 邮件协议行为、环境配置和部署注入方式，供合同提醒等业务按调用方给定收件人与内容调用，不建立业务持久化或额外平台。

## ADDED Requirements

### Requirement: 公共发送能力与业务分责

公共消息能力 SHALL 提供按调用方给定手机号与短信正文、邮箱与标题及正文发送的通用入口 `sendSms(phone, text)` 与 `sendEmail(email, subject, text)`。收件人、内容、模板与触发时机由业务调用方决定。公共层 MUST NOT 读取业务表、定时调度、写入数据库或建立 outbox、去重账本、重试队列、业务 REST 接口、业务 Module 或接口门户包装；不新增数据库表、旧库兼容或备份机制。

#### Scenario: 调用方内容交由公共发送能力

- **WHEN** 两个不同调用方分别传入各自收件人、短信正文及邮件标题与正文
- **THEN** 公共层按传入值构造对应外部请求，不查询业务数据、不替换或裁剪调用方内容，也不建立第二套业务实体

#### Scenario: 无配置调用不产生业务或外部副作用

- **WHEN** 公共能力未配置任何凭据或 SMTP 主机时被业务调用
- **THEN** 调用返回 `UNCONFIGURED`，不读取或修改业务数据，也不发起外部网络请求

### Requirement: 发送结果与上游接收语义

两个发送入口 SHALL 返回明确的发送结果 `SendResult`，状态为 `UNCONFIGURED`、`ACCEPTED` 或 `FAILED`。默认无配置时 spring 装配 MUST 成功，两个入口返回 `UNCONFIGURED` 且不发起外部请求。已配置时仅在上游明确接收后返回 `ACCEPTED`，`ACCEPTED` 只表示上游已接收而非终端送达；HTTP 错误、超时、畸形响应、连接拒绝、SMTP 拒收、非法输入 MUST 返回 `FAILED`，不得抛出未分类异常逃逸，也不得自动重试。

#### Scenario: 默认无配置可装配且返回未配置

- **WHEN** 仅以默认空配置启动应用上下文并调用 `sendSms` 与 `sendEmail`
- **THEN** 公共发送能力 bean 装配成功，两个方法均返回 `UNCONFIGURED`，无外部 HTTP 或 SMTP 请求

#### Scenario: 上游接收才返回已接收

- **WHEN** Textbelt 返回 HTTP 200 与 `success=true`，或 SMTP 服务器接受并完成邮件提交
- **THEN** 对应调用返回 `ACCEPTED`，结果不宣称短信或邮件已送达终端

#### Scenario: 上游拒绝或异常返回失败且不重试

- **WHEN** Textbelt 返回 HTTP 200 且 `success=false`、非 2xx、畸形 JSON 或超时，或 SMTP 连接被拒、被拒收或超时，或输入非法
- **THEN** 调用返回 `FAILED` 且不抛出未分类异常；对外部接收器的请求次数保持一次，无自动重试

### Requirement: Textbelt 短信协议与号码规范化

已配置的短信发送 SHALL 向 `https://textbelt.com/text` 发送 UTF-8 表单 POST，字段为 `phone`、`message`、`key`。`TEXTBELT_API_KEY` 默认 MUST 为空，官方测试 key `textbelt` 仅显式配置时使用。中国 11 位手机号（含 `86`/`+86` 前缀）SHALL 规范化为 E.164 `+86` 号，合法 `+` 国际号保留，非法号码 MUST 在请求前返回 `FAILED`。响应 SHALL 用项目现有 `tools.jackson` 解析；仅 HTTP 2xx 且 `success=true` 为 `ACCEPTED`，失败时 `detail` 保留上游可读原因（如 quota、unsupported）但 MUST NOT 含密钥。连接/请求超时有限且不自动重试，请求超时 SHALL 覆盖响应头与完整响应正文读取，响应头先到而正文迟到时也必须在时限内返回 `FAILED`；凭据、号码与正文 MUST NOT 写日志。

#### Scenario: 表单字段与真实端点

- **WHEN** 已配置 Textbelt key 并通过本机 HTTP 接收器发送中文短信
- **THEN** 接收器收到 POST `/text`、`Content-Type` 为表单编码，`phone`、`message`、`key` 三个字段值与传入值及规范化号码一致，UTF-8 中文正确解码

#### Scenario: 号码规范化与保留国际号

- **WHEN** 分别传入 11 位中国手机号、`86` 或 `+86` 前缀中国号、合法 `+` 国际号与非法号码
- **THEN** 中国号均规范为 `+86` 加 11 位号码，国际号保持原 `+` 形式，非法号码直接返回 `FAILED` 且不发起 HTTP 请求

#### Scenario: success=false、非 2xx、畸形 JSON 与超时均失败

- **WHEN** 本机接收器分别返回 HTTP 200 且 `success=false`（含 quota/unsupported 等原因）、HTTP 500、畸形 JSON、延迟响应头，或先返回响应头再延迟正文超过请求超时
- **THEN** 每次调用均返回 `FAILED`，`success=false` 不得误判为成功且不自动重试，响应正文迟到时按请求时限失败；`success=false` 的上游原因保留在 `SendResult.detail` 或等价内部诊断中，且不包含配置密钥

#### Scenario: 默认空密钥与显式测试密钥

- **WHEN** 未设置 `TEXTBELT_API_KEY`，或仅显式设置为 `textbelt`
- **THEN** 前者绑定为空且调用返回 `UNCONFIGURED`；后者仅因显式配置而可发起请求，源码与默认配置不预置 `textbelt`

### Requirement: SMTP 邮件协议与配置

邮件发送 SHALL 使用 Spring Boot 管理的 JavaMailSender 发送 UTF-8 纯文本标题与正文，收发件人来自调用方与配置。开启 STARTTLS 时 MUST 强制升级成功，显式关闭 TLS/SSL 时保持普通 SMTP。配置 SHALL 接受 `SMTP_HOST`、`SMTP_PORT`、`SMTP_USERNAME`、`SMTP_PASSWORD`、`SMTP_FROM`、`SMTP_AUTH`、`SMTP_STARTTLS_ENABLED`、`SMTP_SSL_ENABLED` 及连接/读取/写入超时键。系统 SHALL 能配置 587 STARTTLS、465 SSL，以及带认证的 25 普通 SMTP（无 TLS/SSL），也支持本机无认证无 TLS 接收配置；主机或发件人为空时 MUST 返回 `UNCONFIGURED`。连接拒绝、SMTP 拒收、超时 MUST 返回 `FAILED`，不得自行实现 SMTP 协议或引入额外 HTTP SDK，不自动重试。

#### Scenario: UTF-8 纯文本 MIME 与收发件人

- **WHEN** 通过本机无认证无 TLS 的 SMTP 协议接收器发送中文标题和正文邮件
- **THEN** 接收器收到指定发件人与收件人，解码后的标题和正文与传入中文一致，内容类型为 `text/plain` 且字符集为 UTF-8，无 HTML 替代正文

#### Scenario: STARTTLS、SSL 与普通认证 SMTP 配置绑定

- **WHEN** 分别以端口 587 加 `SMTP_STARTTLS_ENABLED=true`、端口 465 加 `SMTP_SSL_ENABLED=true`、端口 25 加 `SMTP_AUTH=true` 且关闭 TLS/SSL，以及超时值装配配置
- **THEN** Spring Boot 管理的邮件发送器绑定对应主机、端口、用户名/口令、认证及 `mail.smtp.starttls.enable`/`mail.smtp.starttls.required`/`mail.smtp.ssl.enable` 与连接/读取/写入超时属性；开启 STARTTLS 时 `required` 同为 `true`，关闭时同为 `false`

#### Scenario: STARTTLS 开启但升级不可用时失败且不泄露认证与正文

- **WHEN** SMTP 服务器声明认证能力但不支持 STARTTLS 升级，且配置开启 `SMTP_STARTTLS_ENABLED=true`
- **THEN** 邮件发送返回 `FAILED`，服务器连接数为一次且未收到认证命令、发件人、收件人或邮件正文

#### Scenario: 显式关闭 TLS 与 SSL 时普通认证 SMTP 仍发送

- **WHEN** 以 `SMTP_STARTTLS_ENABLED=false`、`SMTP_SSL_ENABLED=false`、`SMTP_AUTH=true` 配置连接支持认证的本机 SMTP 服务器
- **THEN** 客户端完成认证与邮件提交并返回 `ACCEPTED`

#### Scenario: 连接拒绝、SMTP 拒收与超时失败

- **WHEN** SMTP 目标端口拒绝连接、服务器对收件人或数据返回拒绝，或服务器读响应超时
- **THEN** 调用返回 `FAILED` 且有界结束，不自动重试

#### Scenario: 缺少主机或发件人返回未配置

- **WHEN** SMTP 主机为空或 `SMTP_FROM` 为空时调用邮件发送
- **THEN** 返回 `UNCONFIGURED` 且不连接 SMTP 服务

### Requirement: 外部配置与部署注入

SMTP 与 TEXTBELT 配置 SHALL 只来自环境变量绑定的配置项，默认值安全且可装配；仓库中的 `pom.xml`、`application.yml` 与 `.env.example` 只承载依赖与占位键，MUST NOT 包含真实凭据、授权码或真实手机号。部署 SHALL 沿用现有 Jenkins → dev 的环境文件与 `--env-file` 注入通路传递 SMTP 与 TEXTBELT 键，不新建秘密平台、不扩展 Jenkins/CD/ECS 权限；实际密钥由部署环境写入忽略的环境文件，仓库只保留空占位。

#### Scenario: 环境变量决定配置且缺省可装配

- **WHEN** 分别以缺省空配置和显式 SMTP/TEXTBELT 环境变量值装配应用上下文
- **THEN** 缺省时装配成功且发送返回 `UNCONFIGURED`；显式时绑定到对应配置键与邮件发送器属性，仓库配置模板只含占位符
