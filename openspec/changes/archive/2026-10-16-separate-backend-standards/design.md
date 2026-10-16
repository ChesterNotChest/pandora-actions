## Context

用户已确认以分工为边界：业务模块拥有完整业务合同，共用的后端技术约束归标准。原先整体改名 8 份的提案已改为按条款归并。迁移前工作区的 49 份主规格全文及 359 个入库文件的 SHA256 保存在 `.cache/openspec/separate-backend-standards/baseline.json`；Git 基线版本和逐条映射随验证记录保留。

## Goals / Non-Goals

- 业务模块可独立承接其输入输出、失败、防护及跨模块衔接；一个权威落点，其余引用。
- 技术规范用 `standard--backend-...` 区分职责；不按代码分层决定业务条款的文档归属。
- 不增加业务规则、表字段或接口，不改职位矩阵、管理端准入和远端 CodeArts 工作项；前端分类不在本次范围。

## Decisions

### 业务条款归并

- 原 `backend--security` 全部条款及数据访问中的「密码的散列转换与持久化集中在一处」归入 `backend--user`，与已有密码、退出条款按行为并集合并。保留算法、一次性交付、频控、防枚举、会话到期/撤销等完整验收条件。
- 职位集合、权限矩阵与管理端准入继续以 `backend--role-permission` 为权威；用户模块只规定凭据校验及其与准入的先后顺序。
- `backend--journal` 的「日志原文保存独立于报告生成」是保存先于模型调用、保存失败不触发、报告失败不回滚的权威合同。报告规格通过引用验收其输入与失败效果；通用错误标准只定义错误族并引用该业务衔接。

### 技术标准迁移

| 原标识 | 新标识 | 范围 |
|---|---|---|
| `backend--server-foundation` | `standard--backend-server-foundation` | 分层、响应、错误族、健康与环境配置 |
| `backend--data-access` | `standard--backend-data-access` | 除密码专属条款外的连接、目录、单表文件、迁移与查询 |
| `backend--data-model-common` | `standard--backend-data-model-common` | 逻辑删除、不可变创建时间、多公司架构预留 |
| `backend--api-contract` | `standard--backend-api-contract` | 导出、共享客户端生成与契约 CI |
| `backend--transport-security` | `standard--backend-transport-security` | TLS、证书与启用配置 |
| `backend--containerized-deployment` | `standard--backend-containerized-deployment` | 单容器、运行镜像、注入配置与持久化 |
| `backend--admin-web-hosting` | `standard--backend-admin-web-hosting` | 静态托管、深链回退及路径配对 |
| `backend--security` | `backend--user` | 全部认证合同归并后删除旧主规格 |

### 引用与追踪

逐条映射写入 `migration-map.json`，同名搬移按原名保留；合并条目记录每个原场景的新落点。所有现行规格、索引、代码注释与本地清单同步。历史归档、固定提交链接与远端对象不改；清单 `source_revision` 继续表示既有远端反链提交，迁移后的 `sources` 表示当前本地规格落点，二者含义在 CodeArts 文档中说明。旧缓存是历史证据，不覆盖为伪造的新远端核验结果。

## Risks / Trade-offs

- 场景重名或合并可能丢约束：以迁移前快照逐条映射并人工复核，DSH 独立审阅。
- 同一 Story 在多份旧规格中的来源可能合并：来源按目标规格聚合，Requirement 去重，保留全部既有 ID、层级、父级和模块。
- 缓存仍使用旧名：通过显式、可审计的本地迁移映射兼容读取，不改冻结历史或声称已实时核验远端。

## Migration Plan

先归并用户合同并迁移技术标准，再更新现行引用、命名规则、追踪来源和审计登记。执行严格规格验证、逐条要求/场景核对、历史哈希与工作项身份不变核对、追踪工具回归后归档。回退可按 Git 基线和迁移前工作区快照恢复，保留本轮之前已有改动。
