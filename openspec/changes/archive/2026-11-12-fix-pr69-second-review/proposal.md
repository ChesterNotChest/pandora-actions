## Why
PR #69 二审指出恢复期间重试会作废选择并遗留提交状态，同时历史交付缺少 Anvil 计划和侧车。需要修复并诚实收口已有验证。

## What Changes
- 恢复期间禁用所有重试和选择重置入口，恢复请求结束独立释放在途状态。
- 补充延迟恢复成功/失败与列表重试的回归源码，不运行本地测试。
- 将本 PR 四项既有变更迁移至 anvil，补建回溯计划并进行独立计划审阅，不伪造历史先审后做。
- 按实际日志核对 CI 修复任务、保留缺口归档；补齐所涉主规格侧车。

## Capabilities
### New Capabilities
无。
### Modified Capabilities
- `frontend--admin-task-history`: 恢复在途入口互斥与结束状态释放。

## Impact
任务历史 Flutter 页面及回归源码、PR69 范围的 OpenSpec 材料；无接口、数据库和其他业务改动。
