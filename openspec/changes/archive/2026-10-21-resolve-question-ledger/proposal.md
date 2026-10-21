## Why

用户于 2026-10-18 选定处理已有需求和工程约定对应的问题。台账中同时存在已解决、误报、实现缺陷和真正待确认的业务规则，需要以可验证结果分别收敛。

## What Changes

- 将分页、接口来源和存量数据库命名约定写入公共规格。
- 任务接口、公司十大任务、组织一致性及报告尝试持久化由并行变更实现。
- 仅清退有现行需求依据且已验证的条目；新业务决策继续保留，Q-95 的手动触发和重试继续搁置。

## Capabilities

### Modified Capabilities

- `standard--backend-api-contract`：统一接口工程约定。
- `standard--backend-data-access`：兼容存量物理命名。

## Impact

不推送、部署或修改远端需求系统。数据库验证使用本任务独立 MySQL 容器与测试库，不访问部署数据库。具体结果见 tasks.md 与 verification.md。
