# Tasks

## 1. 契约修复

- [x] 1.1 核对 `GET /api/journals` 后端必填参数与生成客户端签名。
- [x] 1.2 人员查找日志探测注入 `BusinessTime`，显式发送当前业务日的 `start`/`end`。
- [x] 1.3 任务详情组织范围预判捕获 `AppFailure`，失败按不可审核处理，不阻断详情。

## 2. 测试

- [x] 2.1 增加日志探测 HTTP 契约测试：断言 `start`/`end` 非空、可解析且起不晚于止。
- [x] 2.2 增加任务详情组织接口失败测试：部门老总与团队长均能读到详情，且无审核动作。
- [x] 2.3 运行相关 Flutter 测试、格式检查与静态分析。

## 3. 规格同步

- [x] 3.1 更新 `frontend--people-lookup` delta：必填日期区间与错误分类。
- [x] 3.2 更新 `frontend--field-task-detail` delta：新增预判失败只收窄、不阻断详情的要求。
- [x] 3.3 运行 OpenSpec strict 校验并归档本 change。
