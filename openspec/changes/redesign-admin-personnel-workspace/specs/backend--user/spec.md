# Spec Delta

## MODIFIED Requirements

### Requirement: 人员列表支持内容关键词搜索

`GET /api/users` SHALL 接受可选查询参数 `keyword`。同一个去除首尾空白后的关键词 SHALL 在 `realName`、`username`、`phone` 三个字段之间做不区分大小写的字面子串 OR；缺省或空白 SHALL 不施加内容限制。除显式 `ALL` 外，状态、用户查看权限与逻辑删除（`DISABLED`）等条件 SHALL 与该内容条件 AND；`ALL` 仍与权限、关键词及其它筛选 AND。`%`、`_` 等字符 SHALL 按普通字面字符匹配，SHALL NOT 作为正则或通配符生效。结果 SHALL 按 `userId` 去重、缺省按 userId 升序，显式排序使用本规格人员表格查询规则，并稳定分页；`total` SHALL 只计最终集合。密码、散列、认证信息及职位枚举等未声明字段 SHALL NOT 参与内容搜索；人员列表摘要形状不变。

#### Scenario: 姓名、登录名、电话分别命中
- **WHEN** 同一个关键词分别只出现在一名人员的姓名、登录名或电话号码中
- **THEN** 三类人员都出现在结果中，任一字面命中即可

#### Scenario: 同一人员多字段命中只返回一次
- **WHEN** 同一人员的姓名和登录名都包含关键词
- **THEN** 该人员按 `userId` 去重后只出现一次

#### Scenario: 关键词与状态和权限 AND
- **WHEN** 请求同时给出关键词与状态，或操作者没有用户查看权限
- **THEN** 只返回同时满足状态与权限条件的人员；无查看权限时按既有权限失败处理，不从搜索接口泄露对象

#### Scenario: 分页和 total 使用同一最终集合
- **WHEN** 同一关键词匹配多个人员并分页读取
- **THEN** 各页按既有稳定排序且不重不漏，`total` 等于最终集合数量，而不是某个字段的命中次数

#### Scenario: 空关键词不限制内容
- **WHEN** `keyword` 缺省、为空串或仅含空白
- **THEN** 不施加内容限制，状态、权限与逻辑删除条件照常生效

#### Scenario: 特殊字符按字面匹配
- **WHEN** `keyword` 包含 `%`、`_` 等字符
- **THEN** 只有字段中真实包含该字面字符的人员命中，不展开为通配符或正则

#### Scenario: 不搜索密码、散列、认证信息与职位枚举
- **WHEN** 关键词只命中密码散列、令牌/认证信息或职位名，而姓名、登录名、电话均不含该词
- **THEN** 不返回任何人员，搜索字段不因这些未声明属性扩大

### Requirement: 人员列表状态 ALL 使用统一查询

`GET /api/users` 的 `status` SHALL 接受 `ENABLED`、`DISABLED`、`ALL`；缺省或空白 SHALL 为 `ENABLED`。`ALL` SHALL 在服务端同一条查询、同一服务端稳定排序、同一关键词谓词与同一 count/`total` 查询中同时包含两种状态，SHALL NOT 由客户端先按状态分别分页再拼接。`ALL` 仍 SHALL 与查看权限、关键词及其它筛选条件 AND。非法状态 SHALL 返回 `VALIDATION_FAILED` 并定位 `status`。

#### Scenario: 缺省仍只看在岗
- **WHEN** 请求未给出 `status` 或给出空白
- **THEN** 按 `ENABLED` 读取，不因新增 `ALL` 改变既有默认

#### Scenario: ALL 一次查询包含两种状态
- **WHEN** 请求 `status=ALL` 且同一关键词同时命中在岗与离职人员
- **THEN** 两类人员出现在同一分页结果中，按 `userId` 去重并统一排序，`total` 是该最终集合的数量

#### Scenario: 非法状态被拒
- **WHEN** 请求 `status=ARCHIVED` 等未声明取值
- **THEN** 返回 `VALIDATION_FAILED` 并定位 `status`，不执行搜索、不返回部分结果

## ADDED Requirements

### Requirement: 人员表格查询支持列筛选排序

GET /api/users SHALL 在既有 keyword/status 外支持 realName、username、phone 字面包含及 positions 多选；新增 statuses 多选与 status 不得同时提交。不同列与 keyword、权限 AND，同列多值 OR。sortBy 仅 realName/position/username/phone/status/userId，sortDirection 仅 ASC/DESC；缺省 userId ASC，补 userId ASC 同值排序。文本上限 realName32、username64、phone32、keyword128 码点。非法参数返回字段校验错误；集合与 total 同条件，无客户端拼页。

#### Scenario: 组合过滤与稳定分页
- **WHEN** 同名同职位人员跨页，叠加列条件与 keyword 后按姓名排序
- **THEN** 结果为所有条件交集，页间不重不漏，count 同谓词且姓名同值按 userId 升序

#### Scenario: 白名单与字面筛选
- **WHEN** 提交非法排序列、status 与 statuses 并存，或含百分号下划线的列筛选
- **THEN** 非法参数整次拒绝不拼 SQL；合法文本按字面处理，既有调用无新参仍 userId ASC
