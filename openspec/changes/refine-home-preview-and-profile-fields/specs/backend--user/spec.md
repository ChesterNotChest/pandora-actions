# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: 本人资料更新仅写四个字段`
- TO: `### Requirement: 本人资料更新仅写三个字段`

## MODIFIED Requirements

### Requirement: 本人资料更新仅写三个字段

本人资料更新 SHALL 只写入电话号码、邮箱与 MBTI 三个字段。自助修改的请求形状 SHALL NOT 包含姓名、身份证号、职位与生日。请求体携带的未知字段仍按 `backend--user`「请求体未知字段被拒绝」处理：整单返回 400 `VALIDATION_FAILED`，服务端不读取、不写入这些字段 —— 旧客户端携带生日的请求将整单被拒，生日不可再经本人路径改写。管理端人员更新仍按管理形状保留生日与职位。

姓名与身份证号只出现在管理端形状中，「仅管理员可改」由形状与服务层的字段读取范围共同保证，SHALL NOT 依赖前端隐藏控件实现。

#### Scenario: 本人更新三个字段

- **WHEN** 本人提交电话号码、邮箱或 MBTI
- **THEN** 只写这三个字段，其余字段（含生日）保持原值

#### Scenario: 本人资料提交不改变身份或职位

- **WHEN** 本人请求体携带 `realName`、`idCard`、`birthday` 或 `position`
- **THEN** 整单返回 HTTP 400 与 `VALIDATION_FAILED`，三个可写字段也不写入；不得忽略未声明字段后继续保存

#### Scenario: 管理员本人资料入口同样受限

- **WHEN** 管理员走本人的自助入口提交姓名、身份证号或生日
- **THEN** 同样整单拒绝 —— 改身份字段与生日只能走管理端更新接口

## ADDED Requirements

### Requirement: 用户详情返回在职天数派生字段

用户详情（含本人资料读取与更新响应）SHALL 返回派生字段 `employmentDays`：以账号 `created_at` 对应的东八区业务日历日与读取当日东八区日历日的自然日差计算，同日为 0，不得为负。该值 SHALL 在每次读取时实时派生，SHALL NOT 落库、SHALL NOT 出现在任何写请求形状中，也不随请求携带的资料字段变化。管理端与本人读取同一详情形状，字段口径一致。

#### Scenario: 按创建时间派生

- **WHEN** 账号创建于东八区 2026-01-01，用户在东八区 2026-01-10 读取本人资料
- **THEN** `employmentDays` 为 9；同日读取时为 0

#### Scenario: 只读派生不落库

- **WHEN** 用户更新本人资料
- **THEN** 响应中的 `employmentDays` 按当前时刻重新派生，数据库不新增在职天数列，任何请求都无法写该字段
