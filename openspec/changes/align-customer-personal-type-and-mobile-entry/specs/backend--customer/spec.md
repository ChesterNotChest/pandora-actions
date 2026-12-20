# Spec Delta

## MODIFIED Requirements

### Requirement: 客户基础字段与类型

客户 SHALL 保存 id、name、customer_type、contact_name、contact_phone、address、notes、created_at、updated_at。类型 SHALL 为 ENTERPRISE 或 PERSONAL；ORDINARY 不再合法，MUST NOT 作为兼容值接受或返回；客户表不得重复保存会员 id。名称 trim 后必填且最多 128 码点；联系人 64、电话 11、地址 512、备注 2000，均按 Unicode 码点校验。电话可空；非空时 trim 后 MUST 匹配 `^1[3-9][0-9]{9}$`；空串/纯空白清除，更新缺省保持。非法类型、超限、非法电话或未知写字段 MUST 整单拒绝。时间为 UTC 毫秒。

#### Scenario: 客户类型往返
- **WHEN** 创始人创建企业和个人客户后读取
- **THEN** 类型、名称和合法可选字段准确返回，类型分别为 ENTERPRISE 和 PERSONAL；合法手机号以 trim 后值返回；不出现客户表会员 id 或资格缓存

#### Scenario: 字段边界与整单拒绝
- **WHEN** 名称输入 128 和 129 码点，或类型为空、提交旧值 ORDINARY 和非法枚举，或电话分别提交 11 位合法号码、`111`、12 位数字，并同时修改其它字段
- **THEN** 128 码点名称和 11 位合法手机号接受；类型为空、ORDINARY 或非法枚举返回 VALIDATION_FAILED 并定位 customerType；所有非法输入整单其它字段不写入

### Requirement: 可见目录分页与分组位置

服务端 SHALL 按原客户查看权限、名称关键词和可选客户类型筛选计算目录分页与非空组位置。客户类型筛选接受 `PERSONAL` 或 `ENTERPRISE`，缺省为全部；分组、总数、记录与 total SHALL 遵循同一可见范围、同一关键词和同一类型筛选；客户字段投影与原列表一致。类型筛选只收窄范围，MUST NOT 扩大权限或改变名称分组、排序与权限矩阵；非法类型 MUST 返回 VALIDATION_FAILED。

#### Scenario: 可见范围与名称匹配

- **WHEN** 创始人及仅关联部分客户的管理员分别查询，含仅联系人匹配、未授权、已撤销关联及无会员信息的客户
- **THEN** 只返回当前可见且名称匹配的客户；分组和总数不包含隐藏客户，未授权字段缺席，无会员信息仍可见基本资料；无查看权时拒绝读取

#### Scenario: 全局位置与分页边界

- **WHEN** 跨页查询含空组及 # 的目录，再查询无结果及非法页码或页大小
- **THEN** 每个非空组给出从零开始的首条全局位置和数量，各页分组信息一致，分页总数等于组数量之和；空结果无分组；默认第 0 页每页 20，页码非负且每页 1 至 100，越界返回参数错误，原列表契约不变

#### Scenario: 客户类型筛选与权限关键词同源

- **WHEN** 创始人及仅关联部分客户的管理员分别按 PERSONAL、ENTERPRISE、缺省全部及名称关键词查询客户目录
- **THEN** 仅返回当前可见、名称匹配且类型符合的记录；sections 的 count/firstOffset 与 result.total 之和一致，关键词与类型为 AND，隐藏客户及未授权字段不出现，缺省返回全部可见；非法类型返回 VALIDATION_FAILED 且不读取数据

## ADDED Requirements

### Requirement: 客户类型旧值单向硬迁移

客户表 customer_type 的旧值 ORDINARY SHALL 通过一次性单向 Flyway 迁移改写为 PERSONAL，并替换 CHECK 约束为仅允许 ENTERPRISE/PERSONAL。迁移 SHALL 保留客户标识、业务字段、授权、目录排序键和 updated_at；MUST NOT 创建兼容映射、双写、回退或备份表/备份值。旧值写入 MUST 被 API 拒绝并由数据库约束拒绝，启动后仅保留新字面量。

#### Scenario: 存量旧值硬迁移与约束

- **WHEN** 从含 ORDINARY 与 ENTERPRISE 客户及关联数据的旧库升级并再次执行迁移
- **THEN** 所有旧 ORDINARY 改写为 PERSONAL，无旧值残留；客户 ID、业务字段、授权、目录键和 updated_at 不变；数据库 CHECK 拒绝 ORDINARY、接受 ENTERPRISE/PERSONAL；迁移仅执行一次且无备份表或回退路径

#### Scenario: 旧字面量写入拒绝

- **WHEN** 通过普通创建、编辑提交 ORDINARY，导入请求携带 ORDINARY，或直接 SQL 提交 ORDINARY
- **THEN** 普通创建/编辑 API 返回 VALIDATION_FAILED 并定位 customerType；导入请求按现有 DTO/Jackson 绑定失败映射整单返回 VALIDATION_FAILED 并定位 body，不新增逐行解析；直接 SQL 被 CHECK 拒绝；均无兼容读取或双写，目标记录与关联不变
