## ADDED Requirements

### Requirement: 当前用户独立任务置顶
受认证用户 SHALL 可通过 PUT /api/tasks/{taskId}/pin 的 pinned 布尔字段保存本人偏好，不接收其他用户标识。置顶及取消 SHALL 复用当前查看权限和未删除校验，重复写幂等，取消为逻辑停用。偏好独立持久化并跨设备读取，SHALL NOT 修改任务、关联、十大任务、通知或其他用户的偏好。

#### Scenario: 隔离与幂等持久化
- **WHEN** 用户A重复置顶再取消置顶同一可见任务，用户B同时读取
- **THEN** A的同一用户任务对仅一行偏好，取消为逻辑停用；新会话可读到A最终状态，B顺序及任务状态、关联、十大任务保持不变

#### Scenario: 授权与非法请求
- **WHEN** 匿名、无查看权限或已删除任务收到置顶请求，或请求缺少pinned、提供null或未知用户字段
- **THEN** 按既有认证、权限、不存在、校验错误合同拒绝，不写偏好或业务数据

### Requirement: 显式个人排序先于分页
GET /api/tasks SHALL 支持 personalOrder（默认false）；普通任务列表显式true时，在既有授权及所有过滤之后、分页之前，先本人有效置顶，再按原四键排序，摘要返回本人pinned状态。非个人请求、目标人员或associatedOnly视图 SHALL 保持原排序且pinned=false。置顶 SHALL NOT 绕过权限、删除、状态、关键词、日期或mineOnly过滤，total口径不变。

#### Scenario: 跨页置顶与过滤
- **WHEN** 本人置顶原在后续页的任务，带personalOrder=true及组合筛选读取第一页
- **THEN** 符合全部筛选的置顶任务出现在未置顶任务之前，组内原四键稳定；不符合筛选或失权/删除的任务不返回，total与分页不重不漏

#### Scenario: 其他视图不变
- **WHEN** 不传personalOrder、另一用户读取，或读取目标人员/associatedOnly视图
- **THEN** 原四键与原授权集合不受A置顶影响，不伪造其他用户置顶状态；个人十大任务的顺序不变

## MODIFIED Requirements

### Requirement: 任务查询先过滤后排序
任务列表与关联任务查询 SHALL 先按场景已确认的状态及可见范围过滤，再排序、分页和统计总数；排序 SHALL NOT 改变集合或纳入场景外状态。
本要求中的原四键顺序及场景默认针对未启用个人排序的请求；显式 personalOrder=true 的普通任务列表 SHALL 在过滤后、分页前先比较本人有效置顶，再按这四键排序。目标人员与 associatedOnly 视图仍按原四键，不应用个人置顶。

任务列表 SHALL 支持可选关键字与日期区间。关键字 SHALL 不区分大小写地包含匹配名称或详情；日期 SHALL 按闭区间相交过滤，即任务结束不早于查询开始、任务开始不晚于查询结束。不传新增参数 SHALL 保持既有行为。

排序 SHALL 依次比较：① 进行中先于已关闭；② 对外截止时刻近者先（全天任务取结束业务日末尾，与读取呈现同一口径）；③ 创建时间新者先；④ 以上各项相同时按任务 id 兜底，使同一输入两次查询得到同一顺序。

排序 SHALL NOT 使用已废除的优先级。任务 id 仅作稳定兜底，不产生业务优先级。创建时刻 SHALL 使用 `standard--backend-data-model-common` 的既有生命周期元数据。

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

#### Scenario: 混合全天与普通任务按对外截止排序
- **GIVEN** 同日的一条全天任务（原始 08:00–09:00）与一条普通任务（08:00–10:00），状态相同
- **WHEN** 读取任务列表并按 `limit` 分页
- **THEN** 普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致

#### Scenario: 同日全天任务的有效截止相同
- **WHEN** 两条全天任务属于同一业务日而原始时分不同
- **THEN** 视为同一有效截止，按创建时间新者先、再按 id 兜底，隐藏的原始时分不参与排序

#### Scenario: 稳定兜底
- **WHEN** 两项任务的结束时间与创建时间都相同
- **THEN** 按任务 id 得到确定顺序，两次查询结果一致；该兜底不产生新的业务优先级

#### Scenario: 排序不使用优先级
- **WHEN** 检查任务查询的比较键
- **THEN** 其中没有优先级，任务也不因任何优先级取值改变次序

### Requirement: 任务筛选、total 与分页使用同一集合

本要求中的原四键顺序及场景默认针对未启用个人排序的请求；显式 personalOrder=true 的普通任务列表 SHALL 在过滤后、分页前先比较本人有效置顶，再按这四键排序。目标人员与 associatedOnly 视图仍按原四键，不应用个人置顶。
权限、逻辑删除、状态、keyword 与日期交集 SHALL 全部 AND；只有同时满足全部条件的任务进入集合。`count` 与取页 SHALL 使用同一谓词，`total` SHALL 是过滤后集合总数，SHALL NOT 是任一单条件计数。结果 SHALL 沿用本规格既有四键排序并以任务 id 兜底，SHALL NOT 按匹配字段数或相关度重排；分页 SHALL 在该集合上执行，SHALL NOT 对 `name`、`detail` 分别分页后拼凑。

#### Scenario: 状态、关键词与日期同时 AND

- **WHEN** 请求同时给出 `status`、`keyword` 和合法日期区间
- **THEN** 只有同时满足查看范围、状态边界、关键词与日期交集的任务进入集合

#### Scenario: total 与分页同一集合

- **WHEN** 对带关键词或日期条件的请求翻页
- **THEN** 各页来自同一过滤后集合，`total` 是该集合总数，跨页不重不漏

### Requirement: 任务集合读取支持我的任务过滤

本要求中的原四键顺序及场景默认针对未启用个人排序的请求；显式 personalOrder=true 的普通任务列表 SHALL 在过滤后、分页前先比较本人有效置顶，再按这四键排序。目标人员与 associatedOnly 视图仍按原四键，不应用个人置顶。
`GET /api/tasks` SHALL 接受可选布尔 `mineOnly`（默认 `false`）。`mineOnly=true` 时集合 SHALL 只含当前操作者创建的任务或当前操作者在 `task_user` 存在有效关联的任务。该条件 SHALL 与权限范围、逻辑删除、`status`、`keyword`、日期交集全部 AND，`count` 与取页 SHALL 使用同一谓词和既有排序。参数 SHALL NOT 扩大查看范围；不提供参数时既有行为不变。

任务总表已清退事件类型分类，公开契约 SHALL NOT 再声明 `eventType`，服务端 SHALL NOT 以该查询参数收窄集合；客户端发送历史参数也不得改变读取结果。

#### Scenario: 我的任务只含我创建或我关联

- **WHEN** 操作者被关联到任务 A、创建了未关联自己的任务 B、并且下级创建了既未关联操作者又不是操作者创建的任务 C，请求 `GET /api/tasks?mineOnly=true`
- **THEN** 集合只返回 A 和 B，C 不出现，`total` 与取页同源

#### Scenario: 组合条件与总数同源

- **WHEN** 请求同时给出 `mineOnly=true`、部分 `status`、`keyword` 与日期交集
- **THEN** 每页与 `count` 使用同一谓词，排序仍为既有四键，分页不因先取回再筛而错位

#### Scenario: 不提供参数时行为不变

- **WHEN** 请求 `GET /api/tasks` 不提供 `mineOnly`
- **THEN** 集合仍按既有权限范围、`associatedOnly`、`associatedUserId`、状态、关键词、日期与排序返回

#### Scenario: 历史事件类型参数不再生效

- **WHEN** 请求携带历史 `eventType=PERSONAL` 或 `COMPANY`
- **THEN** 公开契约不声明该参数，服务端不按事件类型收窄；集合仍按权限范围、`mineOnly`、状态、关键词、日期与排序返回，且结果与该参数不存在时一致
