## MODIFIED Requirements

### Requirement: 公共能力按实际职责关联

服务端技术标准、跨页面公共界面等非业务规格 SHALL 按实际职责关联公共模块或相关业务需求。`backend--` 承载业务表模块，`standard--backend-` 承载后端公共技术约束；SHALL NOT 仅凭门类改变已有需求项的模块或父级。条款归并或改名 SHALL 同步当前来源映射并保留真实工作项 ID；同一目标规格中的同一工作项只保留一行，覆盖范围按条款合并。`standard--` 与 `procedure--` 规格 SHALL 仅在纳入需求管理范围时设置关联区。历史归档和固定提交上的反链 SHALL NOT 为迁移而追改。

#### Scenario: 关联接口契约公共能力
- **WHEN** 将接口契约规格纳入 CodeArts 管理
- **THEN** 关联承载该公共能力的需求项，保留原规格职责，不虚构接口契约业务表
