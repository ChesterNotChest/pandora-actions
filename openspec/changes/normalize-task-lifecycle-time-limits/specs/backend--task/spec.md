# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: 任务具有起止时间`
- TO: `### Requirement: 任务具有 UTC 起止时刻`

- FROM: `### Requirement: 任务集合读取支持日期交集`
- TO: `### Requirement: 任务集合读取支持时刻交集`

## MODIFIED Requirements

### Requirement: 任务具有 UTC 起止时刻
任务 SHALL 具有开始时间与结束时间（截止时间），二者均为绝对时刻；创建时间与完成时间同为绝对时刻。服务端 SHALL 以 UTC 存储并按 `standard--backend-api-contract` 以显式偏移输入、UTC `Z` 毫秒输出；SHALL NOT 依赖 JVM 或数据库会话默认时区。任务业务日/月判断 SHALL 使用配置业务时区，日期字段不因时区换算改变。

#### Scenario: 起止时刻保持同一瞬时
- **WHEN** 客户端以 `2026-10-01T08:00:00.123+08:00` 提交开始时间并读回
- **THEN** 服务端按 UTC `2026-10-01T00:00:00.123Z` 返回，读回值与提交值表示同一瞬时

#### Scenario: 完成时间按 UTC 记录
- **WHEN** 创建者终止一项进行中任务
- **THEN** 完成时间以 UTC 毫秒时刻记录，不由数据库会话时区改写

#### Scenario: 业务日与时区分离
- **WHEN** 配置业务时区为 `+08:00`，任务时刻跨过 UTC 日界但未跨业务日界
- **THEN** 任务业务日归属按配置时区判定，时刻本身仍按 UTC 返回

### Requirement: 任务集合读取支持时刻交集

`GET /api/tasks` SHALL 接受可选 `rangeStart`、`rangeEnd`，格式为带显式 UTC offset 的 ISO 8601 时刻（`Z` 或 `±HH:MM`），小数秒不超过 3 位；缺失 offset 或超过毫秒精度 SHALL 返回 `VALIDATION_FAILED`。两者 SHALL 成对提供；只给一端、格式无法解析或 `rangeStart` 晚于 `rangeEnd` SHALL 返回 `VALIDATION_FAILED`（HTTP 400）并定位 `rangeStart`/`rangeEnd`。两者都存在时 SHALL 按闭区间交集过滤：`task.startTime <= rangeEnd` 且 `task.endTime >= rangeStart`；边界相等 SHALL 视为相交。

#### Scenario: 时刻闭区间交集

- **WHEN** 请求 `GET /api/tasks?rangeStart=2026-10-01T00:00:00.000%2B08:00&rangeEnd=2026-10-31T23:59:59.999%2B08:00`
- **THEN** 任务开始时间不晚于 `rangeEnd` 且结束时间不早于 `rangeStart` 的任务进入集合，边界相等也视为相交

#### Scenario: 日期参数成对且顺序合法

- **WHEN** 只提供 `rangeStart`、只提供 `rangeEnd`、时间格式非法、缺失 offset、超过毫秒精度，或 `rangeStart` 晚于 `rangeEnd`
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并定位 `rangeStart`/`rangeEnd`，不返回任务集合

### Requirement: 完成率分子仅统计已关闭任务
任务完成率 SHALL 按部署配置的业务时区（UTC offset，默认 `+08:00`）自然月统计；未提供 `month` 时 SHALL 使用该业务时区的当前年月，并接受合法的 `YYYY-MM` 历史月份。月份边界 SHALL 先按该时区确定，再换算为 UTC 瞬时查询。统计以结束时间归属月份：分子为截止日在该月且已由进行中终止为已关闭的任务，分母为该月进行中与已关闭任务之和；待审核与已驳回 SHALL 同时排除，分母为零时不显示 0%。公司接口 `GET /api/tasks/completion-rate` SHALL 统计全公司未逻辑删除任务，不按调用者可见范围、创建者或关联人收窄，且仍需认证，认证失败不返回统计结果。个人 AI 页只统计本人有效关联且可查看任务，归属 `frontend--field-ai`；两口径相互独立，不新增个人接口。

#### Scenario: 审核驳回不增加完成任务数
- **WHEN** 上级驳回一项待审核任务
- **THEN** 该任务状态为已驳回，不增加完成率分子

#### Scenario: 完成率排除未进入执行的任务
- **WHEN** 统计对象只有待审核或已驳回任务
- **THEN** 分母为零并显示暂无可统计任务，不将这些任务算作未完成

#### Scenario: 完成率按截止月份归属
- **WHEN** 一项任务的截止日在本月而创建时间在上月
- **THEN** 该任务计入本月分母，并按当前状态决定是否计入分子

#### Scenario: 不传月份取配置业务时区当前年月
- **WHEN** 调用方请求公司完成率但未提供 `month`
- **THEN** 统计月为配置业务时区的当前年月，统计范围仍是全公司

#### Scenario: 公司完成率跨创建者且不按可见范围收窄
- **WHEN** 同一统计月内有多名创建者的任务，且调用者只能看到其中一部分
- **THEN** 公司完成率仍统计全部未逻辑删除任务，不按调用者可见范围、创建者或关联人收窄

#### Scenario: 历史月份仍是公司范围
- **WHEN** 调用方传入合法的 `YYYY-MM` 历史月份
- **THEN** 返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围

#### Scenario: 公司聚合与个人 AI 任务统计相互独立
- **WHEN** 同一月份同时查看公司完成率与个人 AI 页任务统计
- **THEN** 公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口

#### Scenario: 非法月份被拒
- **WHEN** `month` 不是合法的 `YYYY-MM`
- **THEN** 返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果

### Requirement: 任务查询先过滤后排序
任务列表与关联任务查询 SHALL 先按场景已确认的状态及可见范围过滤，再排序、分页和统计总数；排序 SHALL NOT 改变集合或纳入场景外状态。

任务列表 SHALL 支持可选关键字与日期区间。关键字 SHALL 不区分大小写地包含匹配名称或详情；日期 SHALL 按闭区间相交过滤，即任务结束不早于查询开始、任务开始不晚于查询结束。不传新增参数 SHALL 保持既有行为。

排序 SHALL 依次比较：① 进行中先于已关闭；② 结束时间（截止时间）近者先；③ 创建时间新者先；④ 结束时间与创建时间均相同时按任务 id 兜底，使同一输入两次查询得到同一顺序。

排序 SHALL NOT 使用已废除的优先级。任务 id 仅作稳定兜底，不产生业务优先级。创建时刻 SHALL 使用 `standard--backend-data-model-common` 的既有生命周期元数据，SHALL NOT 为排序新增业务列。

首页「公司十大任务」专用读取的有效关联、配置业务时区业务日边界与截止时间排序引用 `backend--task-user`；该场景不改变本条既有查询、集合与排序口径。

#### Scenario: 过滤后再排序
- **WHEN** 调用方先按场景过滤出进行中与已关闭的任务集合
- **THEN** 先得到该集合再排序，待审核与已驳回任务不因排序需要被纳入该集合

#### Scenario: 日历范围只返回相交任务
- **WHEN** 读取某一闭区间内的日历任务
- **THEN** 返回与该区间有任意时间交集的可见任务，完全落在区间外的任务不进入分页与总数

#### Scenario: 关键字过滤后分页
- **WHEN** 以关键字读取任务列表
- **THEN** 名称或详情包含关键字的可见任务进入结果，分页总数与过滤后的集合一致

#### Scenario: 进行中先于已关闭
- **WHEN** 集合中同时存在进行中任务与已关闭任务
- **THEN** 进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转

#### Scenario: 截止时间与创建时间
- **WHEN** 两项任务同属进行中或同属已关闭
- **THEN** 结束时间较早者在前；结束时间相同时创建时间较新者在前

#### Scenario: 稳定兜底
- **WHEN** 两项任务的结束时间与创建时间都相同
- **THEN** 按任务 id 得到确定顺序，两次查询结果一致；该兜底不产生新的业务优先级

#### Scenario: 排序不使用优先级
- **WHEN** 检查任务查询的比较键
- **THEN** 其中没有优先级，任务也不因任何优先级取值改变次序

## ADDED Requirements

### Requirement: 任务名称与详情按 UTF-16 单元限长
任务名称 SHALL 按提交值的 Java `String.length()`（UTF-16 码元）不超过 200；详情 SHALL 同样不超过 20,000。创建、一般编辑与驳回重提 SHALL 使用同一上限；超限 SHALL 返回 `VALIDATION_FAILED` 并定位 `name`/`detail`，SHALL NOT 截断或部分写入。OpenAPI 元数据与前端计数 SHALL 使用同一单位，不按 Unicode 码点或字素另算。

#### Scenario: 名称 200/201 边界
- **WHEN** 创建、编辑或重提任务的名称按 UTF-16 单元为 200，或为 201
- **THEN** 200 接受，201 返回 `VALIDATION_FAILED(name)` 且不写入任务

#### Scenario: 详情 20,000/20,001 边界
- **WHEN** 创建、编辑或重提任务的详情按 UTF-16 单元为 20,000，或为 20,001
- **THEN** 20,000 接受，20,001 返回 `VALIDATION_FAILED(detail)` 且不写入任务

#### Scenario: 按 UTF-16 单元而非码点计数
- **WHEN** 名称包含 100 个代理对字符（共 200 个 UTF-16 单元），或包含 101 个（共 202 个）
- **THEN** 前者按 200 接受，后者按 201 以上拒绝，不把代理对按单个码点少算

#### Scenario: 三个写入入口一致
- **WHEN** 创建、一般编辑与驳回重提分别收到超限名称或详情
- **THEN** 三个入口都按同一 200/20,000 口径拒绝并指明字段，不出现某入口放宽
