# Spec Delta

## MODIFIED Requirements

### Requirement: 创始人只读导入预览

系统 SHALL 提供 `POST /api/customers/import/preview`，仅允许创始人 `cust edit=mng`。请求只接受 Web 已映射、已去重的客户行：原 Excel 行号、客户名称、类型、备注、会员到期日、权益已返金额、活动参与次数、未中奖次数和由下单时间推导的 `sourceOrderAt`；MUST NOT 包含序号、联系方式/收货人/地址、会员名称或关系动作。服务端 SHALL 按 trim 后精确客户名称匹配并返回逐行状态 `CREATE|UPDATE|SKIP|CONFLICT`、matchedCustomerId、既有类型/备注、既有判新键/updatedAt、逐行错误和摘要。预览 MUST NOT 写入任何业务表、文件或批次。同名客户多于一个时 MUST 返回歧义，不自动选择。

#### Scenario: 创始人预览创建、更新、跳过和歧义

- **WHEN** 创始人提交含新名称、唯一既有名称、较旧唯一既有名称和重复既有名称的行
- **THEN** 分别返回 CREATE、UPDATE、SKIP、CONFLICT 及 matchedCustomerId/既有键/错误；数据库客户、授权、对接和任务均不变化，重复名称不被任选

#### Scenario: 非创始人预览拒绝

- **WHEN** 管理员、员工或仅客户查看者调用预览
- **THEN** 返回 FORBIDDEN，不返回匹配、数量或草稿内容，且没有写入
