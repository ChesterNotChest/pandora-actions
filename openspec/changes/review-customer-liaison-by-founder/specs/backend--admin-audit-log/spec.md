# Spec Delta

## ADDED Requirements

### Requirement: 客户对接审核动作审计

系统 SHALL 为创始人审核客户对接记录使用固定动作码 `CUSTOMER_LIAISON_REVIEW`，目标类型为 `CUSTOMER`、目标 id 为该客户 id。成功审计与业务同事务，失败在原事务回滚后独立追加；一次成功请求 SHALL 恰好产生一条成功审计、不按记录或通知拆分，每个失败请求各按既有失败审计追加一条 success=false 记录，不设「审计总数至多一条」的跨请求限制。详情 SHALL 含对接记录 id、审核决定与审核人有界摘要，不含正文、姓名快照或自由文本。非创始人审核被拒时按既有失败审计处理，不伪造审核人或决定。

#### Scenario: 成功一次一条终态审计

- **WHEN** 创始人接受或驳回一条待审对接记录
- **THEN** 只新增一条 `CUSTOMER_LIAISON_REVIEW` 成功审计，targetType=CUSTOMER、targetId 为客户 id，详情含记录 id 与决定；不按通知或记录拆多条

#### Scenario: 每个失败请求各留痕

- **WHEN** 非创始人审核被拒，或审核因记录已处理/并发冲突失败，且多个失败请求先后到达
- **THEN** 业务均不写入，每个失败请求在原事务回滚后各独立追加一条 success=false 记录，安全错误码不被审计错误覆盖；不写成功记录，也不因已有失败审计合并或省略后续失败审计
