# backend--customer-membership Specification

## Purpose

客户会员关系保存客户每次签约的真实会员引用、合同编号、签订日期和资格期间，支持同一客户的多条记录；不在客户表复制当前会员或持久化由日期推算的资格状态。

## Requirements

### Requirement: 客户会员记录独立保存

customer_membership SHALL 保存 id、customer_id、membership_id、contract_no、signed_on、starts_on、ends_on、created_at、updated_at。合同编号必填最多 64 码点，日期为 DATE 且 starts_on≤ends_on；客户、会员引用必须真实。查看维护目录仅创始人；其它人员的合同信息和权益按客户用户的两个 bool 分开投影，不相互推出。

#### Scenario: 多次签约与日期事实
- **WHEN** 创始人为同一客户建立两条不同会员合同后读取
- **THEN** 两条记录分别保留引用、编号与 DATE，不覆盖历史，也不写客户表当前会员

#### Scenario: 两个授权维度独立
- **WHEN** 分别以仅合同 bool 和仅权益 bool 的人员读取同一客户
- **THEN** 前者只得关系标识、合同编号和签订日期；后者只得会员名称、权益内容与资格起止，不互相泄露

#### Scenario: 非法引用日期和编号不写入
- **WHEN** 提交不存在的客户或会员、结束早于开始或 65 码点编号
- **THEN** 返回稳定的引用或字段错误，整单不新增记录

### Requirement: 会员读取投影与历史稳定分页

客户会员 GET SHALL 支持 management、benefits、contracts 三种投影，前者仅创始人，后两者按本人客户用户的对应 bool。各自以 starts_on DESC,id DESC 分页，total仅计授权记录；客户详情仅内嵌各可见投影首批20条和分页元信息，无权组不返回total。普通人仍无维护权和会员定义目录权。

#### Scenario: 投影跨页和维护隔离
- **WHEN** 客户有超过20条签约记录，创始人读management、仅权益bool员工读benefits、仅合同bool员工读contracts的第二页，并分别访问无权投影及写入
- **THEN** 三种投影均按startsOn DESC,id DESC得到正确第二页及total；各只读组仅含授权字段，普通人无权的投影及全部写入拒绝
