## Why

任务和个人日志目前没有讨论入口，相关反馈无法随业务记录保存。本变更增加统一评论能力，保持现有任务与日志的可见范围。

## What Changes

- 新增 `comment` 表，至少包含 `comment`、`target_type`、`target_id`，并记录作者、服务端创建时间与逻辑删除状态。
- 可查看目标的已登录用户可以查看和发表纯文本评论；仅作者本人可以删除自己的评论，管理员和创始人也无代删权限。
- 在员工端任务详情与日志全文中增加分页评论区；评论不修改任务内容、日志正文或 AI 报告。
- 首版不提供编辑、回复、@、附件、通知和评论管理后台。

## Capabilities

### New Capabilities
- `backend--comment`: 任务与日志评论的数据、权限、接口与分页合同。

### Modified Capabilities
- `backend--role-permission`: 明确评论继承目标查看权限、仅作者删除，禁止套用管理员完全放行。
- `frontend--field-task-detail`: 新增任务评论区与独立发布、删除动作。
- `frontend--field-journal`: 新增已保存日志的评论区，保持正文只读与编辑草稿隔离。

## Impact

涉及 `pandora_server` 的迁移、实体、仓储、服务、控制器和 OpenAPI，以及 `pandora_actions/lib/field/features/task_detail`、`field/features/journal` 和相关测试。通过既有认证及任务、日志读取边界校验权限；生成客户端由 OpenAPI 重新生成。仅生成规划文件，本次不实施或提交代码。
