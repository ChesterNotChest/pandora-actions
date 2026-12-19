# Tasks

## 1. 目标标签

- [x] 1.1 实现事务内重排和契约，验证 backend--tag-target / 持久化手动标签顺序。
- [x] 1.2 实现任务、日志新建和编辑拖动，验证两类前端标签场景并生成截图。

## 2. 交接申请

- [x] 2.1 只限制待审核状态的新申请，同时覆盖业务拒绝及既有申请审核，验证 backend--task 与 frontend--field-task-detail 的待审核场景。

## 3. 通知（方案已由 EMAS 替代）

- [x] 3.1 [历史实现] 实现前台一分钟、恢复立即检查及跨执行环境互斥，验证生命周期、重叠与账号状态场景；该轮询/WorkManager 实现后已被 EMAS 方案替代并移除。
- [x] 3.2 校验 OpenSpec、前后端相关测试和契约一致性，记录历史执行结果。
- [ ] 3.3 原计划的 Android 轮询实机验收未执行；该实现已被 EMAS 方案替代，本项随旧方案退役。EMAS 验收记录见 `2026-12-13-replace-android-background-notifications-with-emas-push`。

## Workflow follow-up

- 界面截图经用户审核后再提交与归档。
