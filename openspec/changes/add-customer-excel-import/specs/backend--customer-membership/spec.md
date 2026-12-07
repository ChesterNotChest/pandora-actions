# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: 客户当前会员关系四字段与唯一组合`
- TO: `### Requirement: 客户当前会员关系六字段与唯一组合`

## MODIFIED Requirements

### Requirement: 客户当前会员关系六字段与唯一组合

customer_membership SHALL 只保存 id、customer_id、membership_id、expires_on、benefits_saved_amount、updated_at 六列。expires_on SHALL 为可空 DATE 日历日；benefits_saved_amount SHALL 为可空定点金额，最多 16 位整数和 2 位小数，不存二进制浮点。同一 customer_id 与 membership_id 组合 MUST 唯一，同一客户 MAY 同时拥有多个会员关系。该表只表达当前关系，MUST NOT 保存合同编号、签订/开始日期、资格状态、创建时间、停用标记或历史；移除关系即物理删除该行，不另写停用历史。客户与会员定义引用 MUST 真实，删除仍被引用的会员定义 SHALL 被拒绝。

到期日只记录和展示来源日期，不触发关系失效、自动删除或通知。

#### Scenario: 同一客户多个会员

- **WHEN** 创始人为同一客户加入会员甲和会员乙，并为两条当前关系写入不同的到期日与权益已省金额后读取
- **THEN** 两条当前关系同时存在，`(customer_id, membership_id)` 各唯一；每行保存各自的 DATE 到期日与精确金额；表只有 id、customer_id、membership_id、expires_on、benefits_saved_amount、updated_at，不出现合同编号、资格、停用或历史列

#### Scenario: 重复组合与非法引用

- **WHEN** 重复加入同一客户—会员组合，或提交不存在的客户/会员，或提交超过 2 位小数/负数的权益金额
- **THEN** 重复组合仍只有一行且返回原关系；不存在的引用返回 404；非法金额返回字段校验错误，整单不新增或更新

#### Scenario: 已过期日期仍只读可见

- **WHEN** 当前会员关系的 expires_on 早于业务今天，创始人或获授权普通用户读取客户会员列表/详情
- **THEN** 关系仍存在并返回到期日与金额，不自动删除、停用、屏蔽或新增通知/定时任务；列表总数和详情读取语义不变

### Requirement: 当前会员关系直接增删

创始人 SHALL 通过指定客户与会员定义直接新增或移除当前关系。新增已存在组合 SHALL 幂等返回原关系，不产生第二行；移除 SHALL 物理删除关系行，再次新增形成新关系。新增必须校验客户与会员定义真实；移除不存在的现有组合 SHALL 幂等成功。仅创始人可写，其他职位或无权客户 MUST 拒绝且不写入；手工增删接口 MUST NOT 接受合同编号、日期或资格字段，到期日与权益已省金额只由独立导入链路按显式匹配动作写入。

#### Scenario: 新增幂等与移除重加

- **WHEN** 创始人加入会员甲、重复加入会员甲，再移除甲并重新加入甲
- **THEN** 第一次和重复加入只有一条关系；移除后该行不存在；重新加入产生新的关系标识，expires_on 与 benefits_saved_amount 为 null，更新时间取本次服务端毫秒时刻，不出现停用/历史行

#### Scenario: 非创始人与非法引用拒绝

- **WHEN** 员工或仅有查看权的用户新增/移除关系，或创始人提交不存在的客户/会员
- **THEN** 员工或查看者按授权拒绝，不存在的引用返回 404，数据库关系数不变，也不因拒绝补写日期或金额

### Requirement: 当前会员关系读取与稳定分页

当前会员关系列表 SHALL 支持分页，按 updated_at DESC、id DESC 稳定排序；客户详情 MAY 内嵌首批 20 条及分页元信息。创始人可读任意客户；其他人员仅当本人有效 customer_user.can_view_membership=true 时可读列表。返回项 SHALL 含关系 id、会员 id、名称、到期日、权益已省金额与更新时间，MUST NOT 含合同编号、资格状态或权益正文。到期日 SHALL 以 `YYYY-MM-DD` 返回，金额 SHALL 以最多两位小数的精确十进制字符串返回。客户详情中，有有效客户关系但无该 bool 时 SHALL 成功返回基础字段且不出现 membershipBenefits 键（不是整单 403）；无有效客户关系时详情拒绝。普通人无维护权，会员定义目录仍仅创始人。

#### Scenario: 多会员可见与第二页

- **WHEN** 某客户有 21 条当前会员关系，创始人读取列表和详情，仅有会员权益 bool 的员工读取第二页
- **THEN** 列表按 updated_at DESC、id DESC 稳定返回 21 条并正确分页；详情内嵌首批 20 条及分页元信息；员工只看到名称、到期日、权益已省金额和更新时间，不出现维护动作、权益正文或合同字段

#### Scenario: 无权益授权不泄露

- **WHEN** 有有效客户关系但无 can_view_membership 的员工读取客户详情/列表，或没有有效客户关系的员工读取详情，或普通人尝试增删关系
- **THEN** 前者详情成功但 membershipBenefits 键不存在、列表返回 403 且不返回 total；无关系者详情 403；增删 403 且不产生关系，均不泄露会员数量/名称/金额
