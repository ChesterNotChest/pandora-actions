# Proposal

## Why

免审创建目前没有审核结果通知，实际编辑又可能同时产生内容更新和审核通知，收件人难以判断是否需要调整工作。免审应表达为即时审核通过，并与人工审核使用同一结果提示。

## What Changes

- 免审创建、实际编辑和免审重新提交产生 `TASK_REVIEW_APPROVED`，不生成待处理请求。
- 停止新发 `TASK_CONTENT_UPDATED`；需人工审核的编辑在审核通过后才发送通过结果。
- 统一审核通过和关闭成功的通知正文；保留现有收件范围、权限脱敏、原子性及幂等约束。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--notification`：统一免审与人工审核的通过结果，停止内容更新事件的新投递。
- `backend--task`：同步任务流转与通知的交叉约定，区分审核结果与新增关联、评论的查看型事件。
- `frontend--field-notification`：列表和详情展示统一的工作变动提示。

## Impact

任务创建、编辑、关联人和标签实际变更、重新提交的通知调用，通知结果正文及前端展示测试。保留历史内容更新事件的读取，不修改已执行的数据迁移，不扩大收件人范围。
