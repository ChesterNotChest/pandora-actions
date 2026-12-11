# Spec Delta

## ADDED Requirements

### Requirement: 客户对接审核动作审计

系统 SHALL 为创始人显式审核员工新增的待审记录使用固定动作码 `CUSTOMER_LIAISON_REVIEW`，目标类型 `CUSTOMER`、目标 id 为客户 id。成功审计与业务同事务，失败在原事务回滚后独立追加；一次成功请求恰好一条成功审计，每个失败请求各一条 success=false。详情白名单仅保存 `liaisonId`、`decision`、`reviewerUserId`；MUST NOT 保存正文、`contentSummary`、作者、`reviewComment` 或自由文本，也 MUST NOT 复用 `AuditSnapshots.liaison`。路径客户与记录不匹配按不存在处理，不写审核审计。非创始人被拒按既有失败审计处理。创始人免审查与创建属于同一请求，MUST NOT 追加 `CUSTOMER_LIAISON_REVIEW`，只追加一条 `CUSTOMER_LIAISON_CREATE`，其 after 含 `status`、`reviewerUserId`、`reviewedAt`。

#### Scenario: 成功一次一条终态审计

- **WHEN** 创始人接受或驳回一条待审对接记录
- **THEN** 只新增一条 `CUSTOMER_LIAISON_REVIEW` 成功审计，targetType=CUSTOMER、targetId 为客户 id，详情键仅为 `liaisonId`、`decision`、`reviewerUserId`，不含正文、`contentSummary`、作者姓名、`authorUserId`、`reviewComment` 或自由文本；不按通知或记录拆多条

#### Scenario: 创始人免审查随创建一次留痕

- **WHEN** 创始人新增一条对接记录并由本人在同一请求内完成免审查
- **THEN** 只新增一条 `CUSTOMER_LIAISON_CREATE` 成功审计，after 快照含 `status=APPROVED`、`reviewerUserId=作者` 与非空 `reviewedAt`；不新增 `CUSTOMER_LIAISON_REVIEW`，不因创建与免审查拆成两条审计

#### Scenario: 每个失败请求各留痕

- **WHEN** 非创始人审核被拒，或审核因记录已处理/并发冲突失败，且多个失败请求先后到达
- **THEN** 业务均不写入，每个失败请求在原事务回滚后各独立追加一条 success=false 记录，安全错误码不被审计错误覆盖；不写成功记录，也不因已有失败审计合并或省略后续失败审计
