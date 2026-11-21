## Purpose

补齐通知—人员收件关系的公共数据约束：收件有效性以持久列表达、由修正刷新翻转，历史读态与投递事实保留，迁移一次性且不可重写。

## ADDED Requirements

### Requirement: 通知收件关系保留历史并维护收件有效标记
`notification_user` SHALL 以「通知、人员」唯一关系持久化投递时间与个人读态、删除态，并 SHALL 由一次新增迁移（本变更落地为 V51）新增 `delivery_active` 布尔列（NOT NULL，默认有效）表达收件有效性。迁移 SHALL 使既有行全部保持有效且 SHALL NOT 改写任何既有读态、删除态或投递时间。收件修正刷新 SHALL 只翻转 `delivery_active`：SHALL NOT 物理删除关系行（不适用 `user_team` 窄接口例外），SHALL NOT 改写投递时间、读态与删除标记。已执行的迁移 SHALL NOT 被改写，重复执行 SHALL NOT 重复变更该列。

#### Scenario: V51 既有行默认有效
- **WHEN** V51 迁移在已存在数据的 `notification_user` 表上执行
- **THEN** 各行 `delivery_active` 为有效，读态、删除态与投递时间保持原值

#### Scenario: 刷新不删除不重写历史
- **WHEN** 收件有效标记被修正刷新翻转
- **THEN** 关系行保留，读态、删除标记与投递时间保持原值

#### Scenario: 迁移不可重写
- **WHEN** V51 已执行后应用再次启动
- **THEN** 该列不被重复改写，既有行的有效标记与读态不变
