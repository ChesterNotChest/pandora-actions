# Plan Review

## Review Record

- Change: `add-oss-object-storage`
- Reviewer: 独立 fresh-context reviewer
- Access: 只读；仅写入本文件
- Reviewed plan: `proposal.md`、`specs/backend--user/spec.md`、`specs/standard--backend-containerized-deployment/spec.md`、`specs/standard--backend-object-storage/spec.md`、`design.md`、`test-plan.md`
- Invalidation scope: 任何对 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 或 Coverage note 的语义修改都会使本审查失效；仅在断言不变时重新勾选复选框，或外部运行/日志变化，不会使本审查失效。
- Scope limit: 仅审查计划。实现、task 完成度、测试执行结果与归档就绪不在范围内。
- 核对范围: 69 个 `[X]` 定位器和 35 个 Scenario 已逐项核对，定位器均能对应到现有测试方法；deployment 两项 REMOVED Requirements 未建立场景映射。先前 3 项 Blocking 已通过新增定位器和 Coverage note 闭合；本次未发现剩余 Blocking。

## Findings

### Blocking

- None.

### Non-blocking

- `test-plan.md:70`（幂等删除与上传结果不明）：Scope 写“重复删缺失对象成功”，但 `OssStorageTest.java:249-267` 对不存在的对象只调用一次 DELETE，没有重复删除断言。可将表述收窄为“删除缺失对象成功”，或补一次重复删除调用；这不影响上传结果不明分支的现有断言。
- `test-plan.md:52`（Key 冲突不覆盖不误删）：`collisionNeverDeletesExistingObject` 实际断言冲突后旧引用、旧字节和 DELETE 计数不变；测试未真正触发一次补偿删除，因此“补偿不删除原已存在对象”应改成“冲突不触发 DELETE”，或补充 Coverage note 说明补偿路径未被该用例执行。
- `test-plan.md:99`（枚举失败不执行猜测删除）：Scope 中“测试中创建的待处理对象……均保留”覆盖范围偏宽；`AvatarOssMysqlTest.java:638-664` 没有断言合法孤儿 `valid` 被保留，Coverage note 也只说明未断言合法孤儿被删除。应把 Scope 限定为 malformed、foreign、unresolved 及 list 失败后的 untouched 对象，或把合法孤儿的实际断言状态写清楚。
- `test-plan.md:292`（外部配置决定 OSS 位置与角色凭证）：`test_deployment_contract.py:156-178` 静态检查的是配置占位符、非 root 用户、无代理变量以及 `pandora-rocket`、`oss-cn-shanghai` 等具体值，没有逐项检查角色名。应把“源码与 Jenkins 不写实际 Bucket 或角色名”收窄为这些已检查的静态契约，或补 Coverage note 说明角色名由环境注入、未在静态测试中枚举。

## Verdict

VERDICT: APPROVE

## 2026-12-03 最终闭环（父独立实现审查：APPROVE）

父独立实现审查结论：APPROVE。既有的 3 项 Blocking 已通过按真实测试补列定位和 Coverage note 闭合；deployment 两个 REMOVED Requirements 按授权清退，未保留本地兼容。真实 Jenkins `pandora-actions-dev #134` 在 commit `7fbe8b25e08e2726f7fb2963bead33c07381d9e3` 成功：前端 3633 通过，后端 2163 项 0 failures/0 errors/3 项既有条件 skip，Web、契约导出、生成客户端分析及骨架通过，真实 CD 部署成功且数据库为 V60；部署后 dev running/healthy、证书 health UP、`/admins` 200，生产容器保持 exited。OSS 的 4.1 完整验证条件已成立，原历史意见与验证记录保留。
