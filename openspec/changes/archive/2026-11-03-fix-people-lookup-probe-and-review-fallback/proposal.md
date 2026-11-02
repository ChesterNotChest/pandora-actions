# Proposal

## Why

独立审查发现两处前端契约与失败隔离问题：人员灰显的日志探测把 `start`/`end` 传成 `null`，而后端 `GET /api/journals` 两者均必填，实际会收到 400 并使人员页报错；任务详情的审核资格预判会扫描部门/团队接口，任一失败就抛出并拖垮整个详情读取。

## What Changes

- 人员查找的日志业务探测改用当前业务日期区间，显式发送后端必填的 `start`/`end`；只有明确 403 才灰显，400/网络/其它读取失败仍作为错误呈现。
- 任务详情的组织范围预判改为尽力而为：组织接口失败时按“不可审核”收窄，详情继续读取并隐藏审核动作，不因辅助判断失败而报错，也不把失败当作有权。
- 增加真实 HTTP 契约测试：日志探测校验必填日期；任务详情模拟组织接口 500，断言详情可读且没有审核动作。
- 同步 `frontend--people-lookup` 与 `frontend--field-task-detail` 主规格。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--people-lookup`：明确日志探测必须使用后端必填日期区间，并区分 403 与其它读取失败。
- `frontend--field-task-detail`：新增审核资格预判失败的收窄行为；失败不得阻断详情，也不能扩大权限。

## Impact

- `pandora_actions/lib/shared/people_lookup/people_lookup_api_repository.dart`
- `pandora_actions/lib/field/api/field_data_sources.dart`
- `pandora_actions/lib/field/features/task_detail/api/task_detail_api_repository.dart`
- `pandora_actions/test/shared/people_lookup_api_repository_test.dart`
- `pandora_actions/test/api_field/task_detail_api_test.dart`
- 不修改后端接口、OpenAPI 生成客户端或权限判定规则。
