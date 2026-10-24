## 1. 后端数据与形状

- [x] 1.1 新增 `V32__task_all_day.sql`：`task.all_day` 非空布尔，默认 `false`
- [x] 1.2 `Task` 实体加 `allDay`，`create` / `edit` 接收标记并落库
- [x] 1.3 `TaskCreateRequest` / `TaskEditRequest` 加可选 `allDay`，编辑缺省保持原值
- [x] 1.4 `TaskDetailResponse` 加 `allDay`；详情与摘要装配时按业务日归整全天时刻
- [x] 1.5 全天任务起止按业务日校验，非全天仍按绝对时刻
- [x] 1.6 更新内联 DDL 的 SQLite 测试夹具，使 `all_day` 列存在

## 2. 后端测试

- [x] 2.1 创建全天任务：库里保留原始时刻，读回覆盖整日
- [x] 2.2 跨日全天任务覆盖每一天
- [x] 2.3 编辑不带 `allDay` 保持原值；显式 `false` 取消
- [x] 2.4 同日不同时分合法、结束日早于开始日拒绝
- [x] 2.5 非全天任务读回时刻不变

## 3. 契约与生成客户端

- [x] 3.1 刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`
- [x] 3.2 重新生成 Dart 客户端并确认生成产物入库

## 4. 前端

- [x] 4.1 `TaskDetailDraft` / `TaskDetailView` 增加 `allDay`
- [x] 4.2 创建页加「全天任务」勾选；勾选时起止改为日期选择器、只显示日期
- [x] 4.3 勾选/取消不清零草稿时分；日期选择保留既有时分
- [x] 4.4 提交创建、编辑、重提均携带 `allDay`
- [x] 4.5 全天任务按业务日校验并给出日期口径错误文案
- [x] 4.6 详情时间区按 `allDay` 只显示日期，完成时间仍显示时分
- [x] 4.7 编辑与重提对全天任务复用日期入口并保留标记

## 5. 前端测试

- [x] 5.1 勾选后只显示日期、不出现时分；入口只开日期选择器
- [x] 5.2 勾选再取消后时间戳不变
- [x] 5.3 提交载荷带 `allDay=true/false`，时刻与勾选前一致
- [x] 5.4 全天按日期校验：同日合法、结束日早于开始日被拦
- [x] 5.5 详情全天只显示日期；编辑后仍为全天

## 6. 文档与收尾

- [x] 6.1 `QUESTIONS.md` 记录 `feat-work-all-day-1..5` 的歧义与当前取舍
- [x] 6.2 `openspec validate feat-work-all-day` 通过并归档到 `changes/archive/`
