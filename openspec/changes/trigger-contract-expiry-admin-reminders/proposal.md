# Proposal

## Why

管理员需要获知即将到期的劳动合同。一次触发汇总全部命中合同，减少逐合同消息；每天北京时间 09:00 及管理员每次成功登录网站时分别触发。

## What Changes

- 每天北京时间 09:00，按业务今天 T 精确匹配结束日 T、T+30、T+60，筛选在职员工的全部未停用固定期限合同，包括尚未生效或已续签但仍命中的合同。
- 每次 `/api/admin/auth/login` 成功且当前身份为 ADMIN 时，向本次登录的管理员触发一次同口径汇总。APP `/api/auth/login`、会话校验、恢复和刷新沿用原行为。
- 每轮全部命中合同组成一个汇总，每个目标管理员的邮件、短信渠道各发送一次；空结果结束本轮。同日多次登录及定时触发按每次触发执行。
- 登录在会话签发提交后投递后台任务，复用 Spring 现有 TaskScheduler；合同查询、发送等待与失败独立于登录响应。
- 复用 BusinessDate、当前管理员联系方式、候选合同与员工批量读取；汇总包含业务日期、合同总数及每份合同的员工姓名、合同编号、到期日、剩余天数。
- 合同模块组装模板，公共 `services.shared.messaging.MessageDelivery` 承担短信/邮件协议，结果沿用公共 SendResult。
- Web 0–30 天徽标、合同状态、附件预览、数据库结构及现有登录请求响应结构保持原样。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `backend--employee-contract`: 增加每日定时与管理员网站登录双入口的到期聚合提醒、当前收件人选择及双渠道发送。

## Impact

影响劳动合同模块、薄提醒门户、`AuthService.loginAdminConsole` 的登录成功衔接、合同与用户仓储、现有合同/登录测试。公共消息发送依赖 `add-textbelt-smtp-delivery`；Web、APP 继续使用已有不同登录入口。
