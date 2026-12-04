# Proposal

## Why

客户授权目前只有人工撤销（写 `disabled_at` 后逻辑保留），缺少可提前安排、到期自动失效的收回时间。到期后既要在读取时即时失权，又要以受控的后台清理删除关系；同时不能把人工撤销也改成物理删除。

## What Changes

- `customer_user` 新增“收回时间”（暂名 `revoke_at`，UTC 毫秒、可空、可编辑）；NULL 表示长期有效。创建省略或显式 NULL 默认 NULL；更新省略保持，显式 NULL 清空；非空编辑值必须不早于该行 `created_at`，可以早于当前编辑时刻，表示立即失权。
- 查询统一同时满足 `disabled_at` 为空且 `revoke_at` 为空或未到；`now >= 收回时间` 即时失权，不在查询中写库。清空只维护现存行，不恢复 `disabled_at`。
- 自动到期后才允许物理删除该关系；复用现有 Spring `@Scheduled` 做有界批量清理，逐行加锁并用到期谓词复核，避免与延期更新并发时误删。清理只看 `revoke_at` 是否到期，不因此前人工撤销过而永久保留。
- 手工撤销动作继续只写 `disabled_at` 并保留关系行；它本身不获得物理删除能力。只要 `revoke_at` 非空且已到期，之后的到期清理仍会删除该行。
- 拆分创建与更新现有关系：创建新关系单独入口，创建时可以直接设置收回时间；更新只作用于已存在行，唯一 `customer+user` 不允许产生第二行。到期清理先删除后的迟到更新统一返回 404 NOT_FOUND，不得静默重建。
- 创始人授权维护名单区分有效、人工撤销和已到期待清理三种状态，使“已存在只能编辑/重授”有可操作入口；普通读取仍只认有效关系。
- 明确旧 `regrant`/upsert 混用语义：重授只通过独立动作作用于仍存在的行；若收回时间已过，必须在同次重授请求中给出可生效的未来时间或显式 NULL（长期有效）；省略不改变到期值，不能仅清 `disabled_at` 复活到期行。
- 前向迁移只加列/索引，不备份、不做旧库兼容；`disabled_at` 原样保留，不迁移删除任何行。
- 存量行保持 `revoke_at NULL`，不填默认日期、不备份、不做兼容或回填；显式清空不改写 `disabled_at`，也不恢复人工撤销。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--customer-user`: 定义共用的授权有效谓词、收回时间、查询即时失权、仅自动到期的物理删除例外、创建/更新/重授语义；其它调用资源引用该“有效”定义，不复制整段规格。
- `standard--backend-data-model-common`: 仅新增 `customer_user` 自动到期删除的窄例外；手工撤销动作仍只写 `disabled_at`。
- `frontend--field-customer-detail`: 授权维护显示/编辑/清空收回时间，picker 禁用早于 `created_at` 的区间，并区分创建/更新/重授。

## Impact

- 后端改动 `CustomerUser`、`CustomerUserRepository`、`CustomerUserService`、`CustomerRepository`、`CustomerOperations`、`CustomerMembershipService`、`CustomerTaskOperations`、`TaskOperations`、审计快照及新清理服务；新增一次性前向迁移。客户范围、任务候选/绑定、创建任务客户、会员读取都消费同一有效谓词，不各写一份重复规格。
- 授权写接口由混合 upsert 拆为创建与更新现有关系，生成客户端、APP 授权区与测试同步调整；这是对外契约的破坏性变更。
- 清理任务复用现有调度，不引入外部调度器、不新建运维入口、不写备份或兼容表。
- 新列及索引的迁移版本在实施时按当前 head 取下一个可用序号，不预设固定版本；`customer_user.id` 仍为 `BIGINT`，不提前全库 UUID；未来 `refactor-resource-uuid-identifiers` 落地时一起迁移引用类型。
- 不改主规格、不改 `QUESTIONS.md`，不实现、不提交。
