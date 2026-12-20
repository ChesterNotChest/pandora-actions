# Spec Delta

## MODIFIED Requirements

### Requirement: 客户名称与字段写入边界

导入 SHALL 以「会员备注」映射的客户名称、按 trim 后显式二进制/大小写重音敏感规则匹配唯一客户，且与文件内去重规则一致；「会员名称」/「用户名称」MUST NOT 参与匹配或去重。MUST NOT 增加客户名称唯一约束。新客户使用当前服务端正常 ID 生成，类型默认 PERSONAL（个人）、备注 null、联系方式/电话/地址留空；既有客户名称、联系方式/电话/地址/备注和类型/备注未被草稿主动编辑时保持原值。导入只接受 PERSONAL/ENTERPRISE；ORDINARY 等旧值沿用现有 DTO/Jackson 请求体绑定失败规则整单拒绝（`VALIDATION_FAILED`，`error.fields.body`），不新增逐行解析，不得兼容或双写。导入 MUST NOT 因源手机号/收货人/地址无关而清空既有值，也不检查这些源列。除 sourceOrderAt 为导入只读元数据外，客户名称/类型/备注/到期日/返利/统计均通过 `cust` 权限维护；`preview`/`commit` 的仅管理员授权是本条的唯一例外，非导入客户字段维护仍走 `cust`，不改变客户 `cust` 矩阵、其它客户 API 或测试 fixture 的创始人写读权限。

#### Scenario: 新客户默认与既有资料保留

- **WHEN** 新客户导入且源联系人/电话/地址/序号缺失或非法，或既有客户导入同行
- **THEN** 新客户以正常 ID 创建，类型为个人（PERSONAL）、备注/联系方式/地址为空；既有客户联系方式、地址、备注保持原值；无关源列不导致行拒绝

#### Scenario: 同名歧义与精确比较

- **WHEN** 库内存在 trim 后同名但大小写/重音不同的客户，或恰好多个同名客户
- **THEN** 大小写/重音按精确规则区分；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID

#### Scenario: 既有类型与备注主动编辑

- **WHEN** 导入较新同名客户行，分别未编辑类型/备注、主动改为企业并改备注、主动清空备注
- **THEN** 未编辑时请求省略对应字段并保留旧值；主动编辑时仅写入所选类型（PERSONAL/ENTERPRISE）或新备注，显式 notes=null 清空备注；各情况的联系方式、电话和地址均保持原值

#### Scenario: 旧类型字面量沿用现有请求体拒绝

- **WHEN** 管理员调用预览或提交且请求体含 customerType=ORDINARY
- **THEN** 在进入导入服务前沿用现有 DTO/Jackson 枚举绑定失败返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.body` 存在；不返回逐行 rows/summary，不创建或更新任何客户，不新增 `rows.<行号>.customerType` 或逐行解析，不兼容或双写
