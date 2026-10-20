# Proposal

## Why

Q-feat-task-2、9、10 已由需求方明确决定。现有实现只过滤失效端点，部分服务使用固定东八区本地时间，任务输入框也未统一展示实际计数上限；这些差异会造成展示槽位残留、跨时区月份错误和前后端校验不一致。

## What Changes

- 任务、团队停用及后续查看资格丧失时，相关有效关系联动置失效，任务关系同时清空个人展示顺序。
- **BREAKING** 所有服务端时刻统一 UTC 存储与显式偏移的传输；业务日/月判断和前端展示分别使用可配置时区，默认均为 `+08:00`，不依赖主机时区。
- 迁移既有东八区时刻数据并保留原有瞬时；日历日期字段保留日期语义。
- 任务名称 200、详情 20,000 的上限按 UTF-16 单元统一，所有对应任务编辑栏展示当前计数与上限。
- 清除上轮合并保留的团队负责人必填、旧成员删除方式及兼任负责人授权等过时规格场景。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--task-user`：任务端点停用与查看资格变化的关系失效、展示顺序释放。
- `backend--user-team`：团队端点停用与查看资格变化的关系失效，保留手动移除的物理删除合同。
- `backend--team`：保留可暂不任命负责人的现行规则。
- `standard--backend-data-model-common`：所有时刻 UTC 存储、旧数据升级与日期字段边界。
- `standard--backend-api-contract`：时刻传输与可配置业务时区。
- `frontend--design-language`：两端配置时区的日期时间显示与编辑。
- `backend--task`：统一时间判定与任务文本 UTF-16 上限。
- `frontend--admin-task`：所有任务文本编辑栏显示上限并阻止超限提交。
- `frontend--field-task-detail`：员工端任务创建、编辑和重提使用同一计数规则。

## Impact

涉及后端时间类型、序列化、数据库新增迁移、关系生命周期写入口，前端共享时间转换、各业务日期判断及任务表单。需要重新导出 OpenAPI、真实生成客户端，并运行 SQLite、MySQL、Flutter 回归。现有已发布迁移不改写，主部署和 Jenkins 不属于本次执行范围。
