## Why

当前日志只有当天可修改，用户无法纠正昨天或前天已经提交的工作记录。需要将已有日志的修改范围扩展到近三个自然日，同时让服务端与员工端采用一致的业务日窗口，保留更早历史原文的保护、每日唯一记录和原有访问权限。

## What Changes

- 今天、昨天、前天的已有有效日志允许修改，窗口外及未来只读。
- 全文页为本人的近三天日志提供修改、取消、保存，保留引用与失败输入。
- 新建及缺失日志补写同样适用今天、昨天、前天的三日窗口；权限不扩大。
- 保存原文后继续使用既有报告生成与部分成功合同。
- 歧义按分支编号记录 QUESTIONS.md。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--journal`: 将已有日志的修改窗口扩展为近三个东八区自然日。
- `frontend--field-journal`: 全文页增加近三天本人日志修改入口。

- `frontend--field-home`: 首页摘要复用可修改近三天日志的全文页。
- `frontend--field-navigation`: 导航引用更新后的全文页合同。

## Impact

复用现有 PUT /api/journals/{id} 与生成客户端，无数据库迁移、无 API 形状变更。
