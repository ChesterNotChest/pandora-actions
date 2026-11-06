# Spec Delta

## MODIFIED Requirements

### Requirement: 本人资料更新仅写三个字段

本人资料更新 SHALL 只写入邮箱、电话号码与 MBTI 三个字段。自助修改的请求形状 SHALL NOT 包含姓名、身份证号、职位与生日；请求即使携带生日字段，系统 SHALL 视为未知字段忽略，SHALL NOT 改写既有生日。管理端人员更新仍按管理形状保留生日与职位。

#### Scenario: 本人不再改生日

- **WHEN** 用户提交不含生日的资料更新
- **THEN** 邮箱、电话与 MBTI 按请求更新，生日保持原值

#### Scenario: 携带生日被忽略

- **WHEN** 旧客户端或脚本在本人资料更新请求中携带生日字段
- **THEN** 生日字段被忽略，既有生日不变，其余合法字段照常更新

## ADDED Requirements

### Requirement: 用户详情返回在职天数派生字段

用户详情（含本人资料读取与更新响应）SHALL 返回派生字段 `employmentDays`：以账号 `created_at` 对应的东八区业务日历日与读取当日东八区日历日的自然日差计算，同日为 0，不得为负。该值 SHALL 在每次读取时实时派生，SHALL NOT 落库、SHALL NOT 出现在任何写请求形状中，也不随请求携带的资料字段变化。管理端与本人读取同一详情形状，字段口径一致。

#### Scenario: 按创建时间派生

- **WHEN** 账号创建于东八区 2026-01-01，用户在东八区 2026-01-10 读取本人资料
- **THEN** `employmentDays` 为 9；同日读取时为 0

#### Scenario: 只读派生不落库

- **WHEN** 用户更新本人资料
- **THEN** 响应中的 `employmentDays` 按当前时刻重新派生，数据库不新增在职天数列，任何请求都无法写该字段
