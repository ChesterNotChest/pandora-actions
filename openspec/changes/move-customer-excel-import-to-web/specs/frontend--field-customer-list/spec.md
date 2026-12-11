# Spec Delta

## MODIFIED Requirements

### Requirement: 客户列表与创始人动作

客户列表 SHALL 使用服务端授权集合分页，展示名称与企业/普通类型；其它字段仅按返回投影展示。创始人提供新建客户、客户资料手工维护入口；其他人含管理员仅看本人关联且无写入口。会员目录入口和 `memb` 权限 SHALL 退役。查询失败显示可重试，不拼接无权数据或在前端过滤后伪造 total。

#### Scenario: 创始人与管理员看到不同集合

- **WHEN** 切换创始人和仅关联两名客户的管理员
- **THEN** 前者列全量且有新建客户、资料维护动作，无会员目录动作、无 Excel 导入动作；后者仅两名客户、类型可见且无写入口

#### Scenario: 列表失败分页与搜索

- **WHEN** 搜索名称并翻页，随后请求失败
- **THEN** 保留已加载内容和搜索条件，显示重试；数量以服务端响应为准

## REMOVED Requirements

### Requirement: 创始人客户 Excel 导入入口与必需列

- Reason: Excel 导入入口与必需列搬迁到管理端 Web 的 `frontend--admin-customer-import`，APP 客户列表不再承载导入。
- Migration: 导入改由管理员在管理端 Web 客户导入页选择 `.xlsx` 完成；APP 端不再显示「导入」入口，创始人不再通过 APP 或 Web 导入，但仍按既有 `cust` 矩阵新建/维护客户。

### Requirement: 精确解析与客户固定映射

- Reason: 本地解析与源列映射随导入整体搬迁到 `frontend--admin-customer-import`。
- Migration: 解析与映射行为在管理端 Web 导入页保留，APP 不再保留解析实现。

### Requirement: 同名判新与行级冲突

- Reason: 同名判新与行级冲突属于导入草稿交互，随导入搬迁到 `frontend--admin-customer-import`。
- Migration: 判新与冲突交互在管理端 Web 导入页保留，APP 不再保留。

### Requirement: 紧凑草稿与客户匹配状态

- Reason: 紧凑草稿与匹配状态属于导入草稿交互，随导入搬迁到 `frontend--admin-customer-import`。
- Migration: 草稿交互在管理端 Web 导入页保留，APP 不再保留。

### Requirement: 预览提交与创建/更新/跳过恢复

- Reason: 预览提交与创建/更新/跳过恢复属于导入提交交互，随导入搬迁到 `frontend--admin-customer-import`。
- Migration: 提交交互在管理端 Web 导入页保留（成功清空草稿且不刷新 APP 客户列表），APP 不再保留。
