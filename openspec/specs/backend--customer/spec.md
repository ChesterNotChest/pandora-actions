# backend--customer Specification

## Purpose

定义客户基础资料及企业或个人类型，个人客户接口由创始人全量维护，其他人员按显式关联浏览。管理员仅在客户导入预览和提交时获得专用准入；所有受限字段由服务端在返回前裁剪，不借用组织树或任务审核资格扩大授权。

## Requirements

### Requirement: 客户基础字段与类型

客户 SHALL 保存 id、name、customer_type、contact_name、contact_phone、address、notes、created_at、updated_at。类型 SHALL 为 ENTERPRISE 或 PERSONAL；ORDINARY 不再合法，MUST NOT 作为兼容值接受或返回；客户表不得重复保存会员 id。名称 trim 后必填且最多 128 码点；联系人 64、电话 11、地址 512、备注 2000，均按 Unicode 码点校验。电话可空；非空时 trim 后 MUST 匹配 `^1[3-9][0-9]{9}$`；空串/纯空白清除，更新缺省保持。非法类型、超限、非法电话或未知写字段 MUST 整单拒绝。时间为 UTC 毫秒。

#### Scenario: 客户类型往返
- **WHEN** 创始人创建企业或个人客户后读取
- **THEN** 类型、名称和合法可选字段准确返回，类型分别为 ENTERPRISE 和 PERSONAL；合法手机号以 trim 后值返回；不出现客户表会员 id 或资格缓存

#### Scenario: 字段边界与整单拒绝
- **WHEN** 名称输入 128 和 129 码点，或类型为空、提交旧值 ORDINARY 和非法枚举，或电话分别提交 11 位合法号码、`111`、12 位数字，并同时修改其它字段
- **THEN** 128 码点名称和 11 位合法手机号接受；类型为空、ORDINARY 或非法枚举返回 VALIDATION_FAILED 并定位 customerType；所有非法输入整单其它字段不写入

### Requirement: 客户范围与字段裁剪

客户查看/编辑 SHALL 使用 cust 矩阵。创始人 view/edit=mng，其余在职人员 view=slf、edit=stp。slf 仅依据本人有效 customer_user，不沿 hier 扩展。id、name、customerType 为基本可见字段；`activityParticipationCount`、`noWinCount` 分别仅在 `can_view_activity_participation_count=true`、`can_view_no_win_count=true` 时出现，无对应授权时键不存在；创始人全量可见；contact/address/notes 仍按原三项 bool 投影；`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅当 can_view_membership=true 时出现，无该 bool 时两个键均不存在。客户不再有 `membershipBenefits` 关系列表。

#### Scenario: 创始人全量且普通关联只读

- **WHEN** 创始人无关联而管理员仅关联一个客户，二者列举并尝试修改
- **THEN** 创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN。任务内客户投影 SHALL 复用相同字段组与六项授权裁剪，保留既有任务查看及本人有效客户关系的双重前提，不扩大创始人或审核人的任务内客户范围。列表、搜索、详情和 total SHALL 使用同一授权集合；不返回隐藏字段、隐藏关联计数或无权客户摘要。

#### Scenario: 逐组字段不泄露

- **WHEN** 普通人员只有联系方式和会员权益为 true
- **THEN** 仅客户标识/名称/类型、联系人/联系电话、会员到期日和权益已返金额可见；地址、备注及未授权的两个统计键不序列化；不出现 membershipBenefits 键

#### Scenario: 撤销后分页与详情一致

- **WHEN** 创始人撤销关联后原用户搜索、翻页及使用旧详情地址
- **THEN** 列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权

#### Scenario: 两个统计分别按授权裁剪

- **WHEN** 普通关联用户的两个统计开关分别为全关、仅活动参与次数开、仅未中奖次数开、全开
- **THEN** 列表、搜索、详情及任务内客户集合各只返回对应已授权的统计键，未授权键不存在；不以 0 冒充隐藏值，total 与客户关联范围不因统计开关改变，创始人仍读取全部统计

### Requirement: 客户会员日期、权益返利与统计字段

客户 SHALL 新增可空 `membershipExpiresOn`（DATE 日历日）、可空 `benefitsReturnedAmount`（非负 JSON 十进制字符串，最多 16 位整数和 2 位小数）、非负 `activityParticipationCount` 与 `noWinCount`（默认 0）。普通客户新建、读取和编辑 SHALL 沿用现有 `cust` 权限，四项字段维护不得增加额外写入门槛。唯一例外是仅管理员可访问的客户导入 preview 和 commit。预览仅返回 `backend--customer-import` 规定的最小投影，MUST NOT 授予管理员一般客户列表、详情或搜索权限。金额不使用浮点，到期日不转成时刻。会员身份 SHALL 仅由到期日派生：空日期或早于当前业务日期为非会员，当天及之后为会员；SHALL NOT 新增独立的会员身份数据库字段、接口字段或编辑开关。会员到期 SHALL NOT 改变六项授权 bool，亦不触发客户或授权失效、删除、屏蔽或通知。

#### Scenario: 正常维护会员日期、返利与统计

- **WHEN** 创始人通过客户新建/编辑写入到期日、权益已返金额和两个统计值，再读取
- **THEN** 值按 DATE、精确十进制和整数返回；空到期日为 null，不表示永久会员；空日期、昨日为非会员，今日、明日为会员；负金额、17 位整数或超过 2 位小数的金额返回字段错误且不写入；过期日期仍可读，六项授权 bool 不变，不新增独立会员身份字段

### Requirement: 客户源订单时间只读元数据

客户 SHALL 新增只读 `sourceOrderAt`（UTC 毫秒），仅由管理员的客户 Excel 导入提交按订单时间推导写入；普通客户新建/编辑 DTO MUST NOT 接受该字段，普通写请求 MUST 返回 VALIDATION_FAILED 并定位该字段且整单不写入。读回为 UTC 毫秒，不能被普通编辑反向改写。该字段是导入判新元数据，不改变既有会员到期日、权益返利和两个统计的维护权限。

#### Scenario: sourceOrderAt 只读

- **WHEN** 普通客户新建/编辑尝试提交 sourceOrderAt，或导入后读取该字段
- **THEN** 普通写请求返回 VALIDATION_FAILED 并定位该字段，整单不写入；只有导入可写入该元数据，读回为 UTC 毫秒且不能反向改写

### Requirement: 按客户名称生成稳定目录

客户目录 SHALL 仅依据去除首尾空白的客户名称分组，英文字母忽略大小写，汉字使用固定的拼音首选读音，其他首字符归 #。A–Z 在前，# 在后。组内按名称拼音、原名、客户标识稳定排序。

#### Scenario: 中英文及特殊名称

- **WHEN** 目录同时含张三、alice、阿明、3号店、符号开头、多音字开头以及同名客户，联系人与客户名称不同
- **THEN** 张三在 Z，alice 和阿明在 A，数字和符号在 #；多音字只入一个固定组，同名以标识区分，重复分页顺序一致，联系人和会员状态不影响分组

#### Scenario: 历史数据和各写入路径一致

- **WHEN** 已有客户升级后，分别新建、改名及通过 Web 导入客户
- **THEN** 历史与新增客户均可定位，名称变化后新查询只在新组命中，失败写入不改变原分组

### Requirement: 目录排序数据一次性前向迁移

客户目录 SHALL 在业务关闭期间完成历史数据回填、全量校验与最终约束建立。任一环节失败 MUST 保持关闭，仅允许向前恢复。启动校验失败不得降级运行。

#### Scenario: 存量客户升级与重复启动

- **WHEN** 从变更前的结构升级包含历史客户的数据库，成功后再次执行迁移
- **THEN** 所有客户获得完整且正确的排序键，空键和非法键均为零，客户标识、业务数据和授权不变，最终约束和全列索引生效，目标版本只成功执行一次，第二次无重复写入

#### Scenario: 迁移中断或目标结构异常

- **WHEN** 回填或校验失败，或启动时目标约束缺失
- **THEN** 应用不得开放，明确报告失败原因，修复并向前完成目标校验后才可开放，禁止运行时兼容或切换旧路径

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

### Requirement: 客户类型旧值单向硬迁移

客户表 customer_type 的旧值 ORDINARY SHALL 通过一次性单向 Flyway 迁移改写为 PERSONAL，并替换 CHECK 约束为仅允许 ENTERPRISE/PERSONAL。迁移 SHALL 保留客户标识、业务字段、授权、目录排序键和 updated_at；MUST NOT 创建兼容映射、双写、回退或备份表/备份值。旧值写入 MUST 被 API 拒绝并由数据库约束拒绝，启动后仅保留新字面量。

#### Scenario: 存量旧值硬迁移与约束

- **WHEN** 从含 ORDINARY 与 ENTERPRISE 客户及关联数据的旧库升级并再次执行迁移
- **THEN** 所有旧 ORDINARY 改写为 PERSONAL，无旧值残留；客户 ID、业务字段、授权、目录键和 updated_at 不变；数据库 CHECK 拒绝 ORDINARY、接受 ENTERPRISE/PERSONAL；迁移仅执行一次且无备份表或回退路径

#### Scenario: 旧字面量写入拒绝

- **WHEN** 通过普通创建、编辑提交 ORDINARY，导入请求携带 ORDINARY，或直接 SQL 提交 ORDINARY
- **THEN** 普通创建/编辑 API 返回 VALIDATION_FAILED 并定位 customerType；导入请求按现有 DTO/Jackson 绑定失败映射整单返回 VALIDATION_FAILED 并定位 body，不新增逐行解析；直接 SQL 被 CHECK 拒绝；均无兼容读取或双写，目标记录与关联不变

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 客户 | Epic | [71310015 客户资料与访问](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310015) | 客户基础字段与类型、客户范围与字段裁剪 |
| 客户 | Feature | [71310016 客户资料、范围与 App 交互](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310016) | 客户基础字段与类型、客户范围与字段裁剪 |
| 客户 | Story | [71310017 客户基础资料与类型](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310017) | 客户基础字段与类型 |
| 客户 | Story | [71310018 客户范围、字段裁剪与详情编辑](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310018) | 客户范围与字段裁剪 |
