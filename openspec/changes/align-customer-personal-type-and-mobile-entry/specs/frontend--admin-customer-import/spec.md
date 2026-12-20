# Spec Delta

## MODIFIED Requirements

### Requirement: 紧凑草稿与客户匹配状态

草稿 SHALL 展示客户名称、客户类型、备注、会员到期日、权益已返金额、活动参与次数和未中奖次数，MUST NOT 展示下单时间列或库内下单时间；客户名称取会员备注映射值，备注为客户 `notes` 且不同于源会员备注。客户类型/备注可编辑，新客户默认个人/null，既有客户仅按 preview 投影回填。客户类型选项以「个人」「企业」展示并对应 PERSONAL/ENTERPRISE，MUST NOT 显示「普通」或提交 ORDINARY。表格 SHALL 固定表头、4 logical px 内边距、字号 14、可横向/纵向滚动并支持原地编辑；首列仅 X 图标及 tooltip/无障碍语义。唯一匹配行浅绿，未匹配无特殊色；不得出现会员三色、绑定图标、序号或联系方式/地址列。

#### Scenario: 单元格编辑与默认值

- **WHEN** 管理员打开含新客户和既有客户的草稿并编辑备注、到期日或金额
- **THEN** 新客户类型初始个人、备注空；既有客户类型/备注回填；点击单元格只改该格，其他行不变

#### Scenario: 会员备注不落入客户备注列

- **WHEN** 源会员备注为「张三」且新客户打开草稿
- **THEN** 客户名称列显示「张三」，备注列为空；既有客户备注列显示 preview 回填值，不显示源会员备注

#### Scenario: 草稿只使用预览投影

- **WHEN** 管理员打开含既有客户的草稿，且其没有该客户的普通读取权限
- **THEN** 页面只用 preview 的 `existing.customerType`/`existing.notes`/`existing.membershipExpiresOn`/`existing.updatedAt` 和 `matchedCustomerId` 完成回填、判新展示与提交复核；不展示 `existing.sourceOrderAt`；不调用客户列表/详情/搜索接口，不显示 preview 之外的客户资料，也不因导入获得额外读取范围

#### Scenario: 草稿不展示下单时间

- **WHEN** 管理员打开含合法源下单时间和既有客户的草稿并预览
- **THEN** 表头与数据行均没有下单时间列，既有客户信息行只显示库内到期日，不显示库内下单时间

#### Scenario: X 图标与客户匹配行色

- **WHEN** 查看匹配、未匹配和排除行
- **THEN** 匹配行浅绿、未匹配无特殊底色；首列只有 X 图标且无可见小字；排除行有明确文字提示，不能只依赖颜色

#### Scenario: 客户类型选项与线值

- **WHEN** 管理员在新客户草稿打开客户类型下拉，并分别选择个人或企业后预览/提交
- **THEN** 下拉仅有「个人」「企业」两项，新客户默认选中「个人」；提交与预览载荷分别携带 PERSONAL 或 ENTERPRISE，界面不出现「普通」且从不发送 ORDINARY
