# backend--journal Specification

## Purpose

定义逐天日志这一张实体表的身份、原文和创建人，以人和日期确定唯一记录。日志模块负责近三天改写、历史读取、日期区间查询及向报告模块提供已保存原文，日志的页面表现由页面规格负责。

## Requirements

### Requirement: 日志记录标识原文日期和创建人
系统 SHALL 持久化日志，每条日志 SHALL 包含日志 id、日志原文、日期和创建人 id。创建人 id SHALL 指向存在的用户，日期 SHALL 是业务日期而非文本中的日期；原文 SHALL 保持用户提交的内容，SHALL NOT 用 AI 改写结果替换。

#### Scenario: 读取日志身份与内容
- **WHEN** 读取一条日志
- **THEN** 能确定其标识、原文、业务日期与创建人，原文与已接受的用户输入一致

#### Scenario: 创建人不存在
- **WHEN** 新建日志所指向的用户不存在
- **THEN** 写入失败，不生成孤立日志

### Requirement: 日志以人加日期为单位持久化
日志 SHALL 以「创建人 id、日期」作为逻辑唯一键。同一人同一天重复提交或并发提交 SHALL NOT 产生第二条日志；当天改写 SHALL 更新同一条记录，保留日志 id、创建人和日期。

#### Scenario: 同一人同一天唯一
- **WHEN** 同一创建人在同一天已有日志并再次提交
- **THEN** 当天允许改写时更新已有记录，不产生第二条

#### Scenario: 并发保存
- **WHEN** 同一创建人同一天的两个写入同时到达
- **THEN** 存储仍只有一条该人该日的日志

#### Scenario: 当天已逻辑删除日志再次提交
- **WHEN** 有写权限的操作者重新提交当前业务日期已逻辑删除的日志
- **THEN** 系统 SHALL 恢复同一日志 id，保存新提交原文并取消逻辑删除，保留创建人与日期；并发提交仍只有一条记录，历史日期 SHALL NOT 通过重新提交恢复

### Requirement: 日志近三天可改写、窗口外只读
日志模块 SHALL 以部署配置的业务时区（默认 +08:00）确定当前日期 D。已有且未逻辑删除的日志 SHALL 在 [D-2,D] 三个自然日内允许修改或整篇重写原文，包含今天、昨天、前天；更早或未来日志 SHALL 只读。新建及已删除日志恢复 SHALL 仅允许当前业务日期。修改 SHALL 保留日志 id、创建人和业务日期，SHALL NOT 通过修改日期或创建人绕过限制；权限矩阵放行仍须满足此日期限制。

#### Scenario: 近三天重写
- **WHEN** 有写权限的操作者修改今天、昨天或前天的有效日志
- **THEN** 更新同一日志的原文，身份和日期不变

#### Scenario: 窗口外不可编辑
- **WHEN** 请求修改 D-3 或更早日志、未来日志，包括管理员请求
- **THEN** 返回 STATE_CONFLICT，原文不变且不触发报告

#### Scenario: 过去日期缺失或删除
- **WHEN** 请求补写或恢复此前日期缺失或已删除的日志
- **THEN** 返回 STATE_CONFLICT，不新建或恢复记录

#### Scenario: 跨日校验
- **WHEN** 写入期间服务端业务日变化
- **THEN** 在写入前、取得行锁后及原文变更后按实时窗口复核；仍在窗口内可修改，越界则事务回滚


### Requirement: 日志读写采用日志资源权限
日志模块 SHALL 根据创建人提供资源归属事实，并引用 `backend--role-permission` 的 `jrnl` 查看和增改配置。非管理员 SHALL 只能写自己的日志；请求中的创建人 SHALL NOT 代替经过认证的操作者身份。

#### Scenario: 查看下级日志
- **WHEN** 配置为自己或下级的操作者读取严格低于其职位的用户日志
- **THEN** 按职位层级和日志创建人放行，无需以共同部门替代职位比较

#### Scenario: 非管理员写他人日志
- **WHEN** 非管理员请求创建或改写另一名用户的日志
- **THEN** 按日志增改的自己准则拒绝，不保存原文或触发报告

### Requirement: 日志原文保存独立于报告生成
用户提交的日志原文 SHALL 在报告模型调用前保存。原文保存失败 SHALL NOT 触发报告；报告生成或写入失败 SHALL NOT 回滚原文保存。原文独立事务提交成功后，日志模块 SHALL 只投递报告后台任务，HTTP SHALL NOT 等待模型；响应 SHALL 返回 `saved=true` 与 `generation.accepted/state`，`accepted` 或 `IN_PROGRESS` SHALL NOT 表述为已生成。队列拒绝或任务异常 SHALL 记录 `FAILED`，SHALL NOT 回滚原文；后台失败由报告读取的 `lastAttempt` 呈现。

原文已提交而报告生成未完成或失败时，保存响应 SHALL 保持 `success=true`、`saved=true`，并单独返回 `generation`；SHALL NOT 用旧报告冒充本次生成成功。普通原文写入失败 SHALL NOT 返回保存成功载荷。

#### Scenario: 报告失败不丢失输入
- **WHEN** 已保存日志后的后台报告生成失败
- **THEN** 日志原文和日期归属仍可查询，保存响应仍为 `saved=true`，失败由报告读取的 `lastAttempt` 单独呈现

#### Scenario: 原文保存失败
- **WHEN** 日志写入因权限、日期或存储失败而未提交
- **THEN** 不用未保存内容投递报告，不返回原文保存成功

#### Scenario: 保存不等待模型
- **WHEN** 原文已提交且后台任务投递成功
- **THEN** HTTP 在模型调用完成前返回 `saved=true` 与 `generation.accepted=true/state=IN_PROGRESS`，不返回本次报告内容

#### Scenario: 队列拒绝保留原文
- **WHEN** 有界执行器拒绝后台任务
- **THEN** `generation.accepted=false/state=FAILED`，日志原文仍可查询，不回滚保存结果

### Requirement: 日志不产生 AI 拆解的衍生记录
日志模块 SHALL 将已保存的原文直接作为报告输入，SHALL NOT 调用 AI 对原文分条、拆解任务或生成衍生日志表记录。保留用户引用任务的能力 SHALL NOT 依赖 AI 拆解，也 SHALL NOT 使 AI 自动建立任务关联。

#### Scenario: 用户提交包含多个工作事项
- **WHEN** 用户保存含多个工作事项的原文
- **THEN** 原文整体保存并供报告分析，不产生 AI 拆出的日志条

### Requirement: 日志按创建人及日期区间查询
日志模块 SHALL 支持按创建人和业务日期区间查询，并逐条核验查看权限。最近十天查询 SHALL 取当前业务日期及此前九天，按日期倒序返回实际存在的日志；没有日志的日期 SHALL NOT 伪造记录补齐十条。

#### Scenario: 最近十天中有缺席日期
- **WHEN** 查询本人最近十天且只有四个日期保存了日志
- **THEN** 返回这四条及各自日期，不把十天解释为任意最近十条

#### Scenario: 日期区间越界
- **WHEN** 日期区间起点晚于终点
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

### Requirement: 日志按业务日期提供绿墙聚合读数
日志模块 SHALL 为管理端首页绿墙提供只读聚合：按配置业务时区的业务日期统计每日的有效原文日志条数，一个业务日期对应一个聚合值，作为绿墙的真实来源。只计未逻辑删除且已保存原文的日志记录；同一创建人同一业务日期的多次改写 SHALL 只计一次（复用本规格「创建人 id、日期」唯一键），SHALL NOT 因改写增加计数。

聚合 SHALL 只覆盖当前操作者按 `backend--role-permission` 的 `jrnl` 查看准则可见的范围，SHALL NOT 用聚合值绕过或扩大日志查看范围；聚合读数 SHALL NOT 返回单条日志原文、创建人明细或任何可定位到个人的记录，也 SHALL NOT 为此新建统计表、汇总实体或缓存快照。

#### Scenario: 同人同日重写只计一次
- **WHEN** 同一名创建人同一业务日期先保存日志再改写同一篇原文
- **THEN** 该业务日期的聚合值仍为一，不因改写增加

#### Scenario: 逻辑删除不计
- **WHEN** 一条日志记录被逻辑删除
- **THEN** 该业务日期的聚合值不含该记录

#### Scenario: 只给聚合不给明细
- **WHEN** 调用方读取绿墙聚合
- **THEN** 只得到按业务日期的条数，拿不到单条原文或创建人明细

#### Scenario: 聚合不扩大查看范围
- **WHEN** 操作者按 `jrnl` 查看准则只能看到自己或下级的日志
- **THEN** 聚合值只反映该可见范围，不用公司口径的聚合绕过日志查看范围

### Requirement: 日志业务异常按统一错误族映射
日志模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权日志。原文保存成功后的报告失败 SHALL 作为独立的后台结果标识，SHALL NOT 把已提交原文的保存结果改为失败。

#### Scenario: 日志失败按操作条件映射
- **WHEN** 日志操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 日期区间起点晚于终点、日期或原文格式非法、创建人标识缺失 | 指明失败字段；不返回无边界的全部日志 |
| `NOT_FOUND` | 404 | 按标识读取不存在的日志；创建人或被查询用户不存在 | 不暴露内部细节；不生成孤立日志 |
| `FORBIDDEN` | 403 | 非管理员请求创建或改写他人日志；查看被拦截 | 拒绝且不保存原文、不触发报告；与不存在相区分，文案不枚举无权日志 |
| `STATE_CONFLICT` | 409 | 修改近三天窗口外日志、补写或恢复过去日期日志（含管理员请求）；写入期间窗口越界 | 「当前状态不允许」，历史原文与归属不变；同日同人的当天改写是成功幂等更新，不返回重复冲突 |
| `INTERNAL_ERROR` | 500 | 原文保存或事务提交失败 | 不返回堆栈或异常类名；不用未保存内容触发报告，不返回保存成功 |

#### Scenario: 窗口外改写被拒且与不存在区分
- **WHEN** 分别请求改写一条近三天窗口外的日志与一条不存在的日志
- **THEN** 前者返回 `STATE_CONFLICT` 并保持历史原文，后者返回 `NOT_FOUND`，两者 code 不同

#### Scenario: 当天重写是成功而非冲突
- **WHEN** 创建人在同一天再次提交同一篇日志
- **THEN** 更新同一条记录并返回成功，不返回 `STATE_CONFLICT`，也不产生第二条日志

#### Scenario: 报告失败不改变原文保存结果
- **WHEN** 原文已保存成功而随后的后台报告生成失败
- **THEN** 保存响应仍为 `saved=true`，报告失败由报告读取的 `lastAttempt=FAILED` 呈现，原文保存结果仍为成功且原文可查询

#### Scenario: 原文保存失败不触发报告
- **WHEN** 日志写入因权限、日期或存储原因未提交
- **THEN** 按对应失败 code 返回，不返回原文保存成功，也不用未保存内容触发 `backend--ai-report` 的生成

### Requirement: 日志按下级范围提供只读列表

日志模块 SHALL 提供只读列表 `GET /api/journals/subordinates`，接受可选 `creatorKeyword`（创建人姓名或账号字面子串）、`start`、`end`（业务日期，缺省为当前业务日期及此前九个业务日）、`page`（默认 0）与 `size`（默认 20，1–100）。

集合 SHALL 只包含当前操作者按 `backend--role-permission` 的 `jrnl` 查看准则可见、且创建人不是本人的日志；即管理员覆盖全部创建人，其余职位覆盖严格低于其职位的用户。准则为无查看权时 SHALL 返回权限拒绝。列表 SHALL 逐条包含日志标识、正文、创建人标识、创建人姓名、创建人职位名称与业务日期；分页与 `total` SHALL 使用同一谓词，排序 SHALL 按业务日期倒序并以日志标识兜底。

本接口 SHALL 始终排除本人，仅提供读取，不扩大权限；查看范围沿用现有矩阵（管理员 `mng`，其他职位 `hie`）。

#### Scenario: 上级读到下级日志

- **WHEN** 职位为团队长的操作者请求 `GET /api/journals/subordinates`
- **THEN** 返回其下属在最近十个业务日的日志，按日期倒序，每条带创建人姓名与职位名称

#### Scenario: 本人日志不在该列表

- **WHEN** 操作者本人在同一日期区间有日志，且其下属也有日志
- **THEN** 结果只包含下属日志，本人日志仍通过按创建人查询的既有接口读取

#### Scenario: 无下属职位得到空集合

- **WHEN** 职位为员工的操作者请求该列表
- **THEN** 返回空集合与 `total=0`，不返回权限拒绝

#### Scenario: 日期区间非法

- **WHEN** `start` 晚于 `end` 或日期无法解析
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

#### Scenario: 无查看权

- **WHEN** 操作者的 `jrnl` 查看准则为不通过
- **THEN** 返回权限拒绝，不返回任何日志

### Requirement: 下级日志按人员日期筛选
下级日志列表 SHALL 接受可选 creatorKeyword、start、end。人员条件按创建人姓名/账号忽略大小写的字面子串匹配，空串等价未筛选；日期缺省最近十个业务日。数据和 total SHALL 使用相同授权、人员、日期和排除本人条件，按业务日期倒序及 id 倒序分页；逆序日期拒绝，任何筛选均不可扩大权限。
#### Scenario: 人员与日期共同过滤
- **WHEN** 用户设置人员关键词与有效日期范围
- **THEN** 仅返回符合条件的可见非本人日志，total 与分页同源

### Requirement: 下级日志摘要整页携带标签
下级日志分页响应 SHALL 在授权、人员日期筛选及分页后，为整页 JournalScopeView 批量装配有序 tags；无标签返回空数组，不逐条查询。客户端 SHALL 直接使用摘要中的标签，不逐条发出标签请求；真实批量读取失败 SHALL 保留错误，不伪装为空标签。
#### Scenario: 单次批量读取与错误边界
- **WHEN** 一页可见下级日志包含有标签与无标签记录
- **THEN** 服务端只对该页 id 进行一次批量标签查询，客户端只发出一次列表请求；批量查询失败时返回真实错误

## 边界与依赖

用户身份和职位来自 `backend--user`，权限来自 `backend--role-permission`，已保存原文供 `backend--ai-report` 使用。全局逻辑删除及多公司预留引用 `standard--backend-data-model-common`；物理字段、实体和仓储拆分遵循 `standard--backend-data-access`。业务时区须由部署显式配置（默认 `+08:00`）并由服务端统一使用，客户端本地日期不作为写入判据。日志引用任务保留需求，本轮不新增或迁移其独立关系表。绿墙按业务日期聚合的读取口径由本规格负责，管理端首页 `frontend--admin-home` 只引用该读数，聚合与分页判据引用 `standard--api-read-pattern`，不在日志表另建统计表。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 日志 | Epic | [71163459 日志管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志近三天可改写、窗口外只读、日志读写采用日志资源权限、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录、日志按创建人及日期区间查询、日志按业务日期提供绿墙聚合读数（日志 段） |
| 日志 | Feature | [71163462 逐日日志写入与保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462) | 日志记录标识原文日期和创建人、日志以人加日期为单位持久化、日志近三天可改写、窗口外只读、日志原文保存独立于报告生成、日志不产生 AI 拆解的衍生记录 |
| 日志 | Story | [71163466 记录日志原文、业务日期与创建人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163466) | 日志记录标识原文日期和创建人 |
| 日志 | Story | [71163470 当天日志写入、改写与历史原文保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470) | 日志以人加日期为单位持久化、日志近三天可改写、窗口外只读 |
| 日志 | Story | [71163475 先保存原文再触发报告，报告失败不回滚](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163475) | 日志原文保存独立于报告生成 |
| 日志 | Story | [71163478 原文整体保存不做 AI 拆解](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163478) | 日志不产生 AI 拆解的衍生记录 |
| 日志 | Feature | [71163484 日志访问权限与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 日志读写采用日志资源权限、日志按创建人及日期区间查询、日志按业务日期提供绿墙聚合读数 |
| 日志 | Story | [71163487 日志读写权限与资源归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163487) | 日志读写采用日志资源权限 |
| 日志 | Story | [71163490 最近十天查询与主页最近日志显示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 日志按创建人及日期区间查询、日志按业务日期提供绿墙聚合读数 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 日志业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 日志业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 日志业务异常按统一错误族映射 |
