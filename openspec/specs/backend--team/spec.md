# backend--team Specification

## Purpose

定义团队的标识、名称、负责人和所属部门。每个团队归属一个部门；部门老总仅能在本人负责部门范围内维护团队组织，团队长可按权限矩阵修改本人负责团队的名称并维护其成员关系，但不得创建团队、任命负责人或改属部门；范围内查看与增改由权限矩阵决定。团队负责人只能是团队长且可为空，团队成员仍只受职位上限约束；任命或加入不改变职位或矩阵。成员关系由用户—团队关系表表达。

## Requirements

### Requirement: 团队记录标识名称与负责人
系统 SHALL 持久化团队，每条团队记录 SHALL 包含团队 id、团队名、团队负责人 id 与所属部门 id。负责人可为空；指定负责人（使负责人标识发生变化）时，该标识 SHALL 引用已存在用户，且该用户职位 SHALL 为团队长（`TEAM_LEAD`）。管理员、创始人、部门老总与员工 SHALL NOT 担任团队负责人，管理员与创始人的全局能力 SHALL NOT 豁免该规则；任命 SHALL NOT 自动改变用户职位或权限矩阵。负责人标识与现值一致时不构成本次指定。所属部门 SHALL 引用一个已存在部门。普通团队成员的职位上限仍按 `backend--role-permission` 的成员规则判定，不因负责人规则收紧。

#### Scenario: 团队有负责人
- **WHEN** 一个团队被创建
- **THEN** 该团队记录中包含其标识、名称、负责人与所属部门

#### Scenario: 创建时必须任命负责人
- **WHEN** 创建请求缺少负责人标识或将其置为 null
- **THEN** 返回 `VALIDATION_FAILED`（400）并指明 `leaderId`，不创建团队；修改接口既有的 null 清空负责人语义不因此改变

#### Scenario: 负责人引用有效用户
- **WHEN** 授权已建立后创建团队或修改团队负责人时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有团队记录不被修改

#### Scenario: 负责人职位不是团队长
- **WHEN** 创建团队或修改团队负责人时指定管理员、创始人、部门老总或员工为负责人
- **THEN** 返回 `VALIDATION_FAILED` 并指明 `leaderId`，不写入团队，已有团队记录不变

#### Scenario: 部门老总不能兼任团队负责人
- **WHEN** 创建团队或修改团队负责人时指定部门老总为团队负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不写入团队，已有团队记录不变

### Requirement: 团队归属一个部门
每个团队 SHALL 通过所属部门 id 归属一个部门，一个部门 SHALL 能包含多个团队。团队部门归属 SHALL 取自显式关联，SHALL NOT 从负责人自身的用户—部门关系推导或替代。团队创建后 SHALL NOT 改属其他部门，管理员与创始人也不得绕过。团队负责人及成员的用户—部门归属 SHALL 包含团队所属部门；创建团队或任命负责人时 SHALL 校验该一致性，不符合时返回 `VALIDATION_FAILED`，保持原记录不变。创建团队或变更负责人 SHALL 先锁定所属部门行，再以数据库当前读校验负责人归属；用户—部门关系移除 SHALL 锁定同一部门行。并发交错不得留下负责人不属于团队所属部门的团队；SHALL NOT 仅依赖应用内锁或事务注解。

#### Scenario: 团队具有明确部门
- **WHEN** 新建团队
- **THEN** 必须指定一个已存在部门；缺失部门引用返回 VALIDATION_FAILED；不存在的部门对无条件授权者返回 NOT_FOUND、对目标依赖授权者返回 FORBIDDEN，均不写入团队

#### Scenario: 负责人有多个部门关系
- **WHEN** 团队负责人关联多个部门
- **THEN** 团队仍按自身所属部门确定唯一归属，不随负责人关系复制或自动改属

#### Scenario: 创建团队与移除负责人部门关系并发交错
- **WHEN** 创建团队并指定负责人，与移除该负责人在团队所属部门的用户—部门关系并发提交
- **THEN** 两条路径按同一部门数据库锁串行；后进入者看到已提交状态，不得留下负责人不属于部门的团队

#### Scenario: 禁止团队改属
- **WHEN** 任意角色请求将已有团队改属其他部门
- **THEN** 返回 `FORBIDDEN`，团队所属部门及现有关系保持不变

### Requirement: 团队负责人及成员受职位规则约束
团队负责人 SHALL 为团队长且可为空；团队成员 SHALL NOT 为管理员、创始人或部门老总。该规则引用 `backend--role-permission` 的组织职位规则。任命负责人或加入团队 SHALL NOT 改变其职位或权限矩阵；管理员与创始人的全局能力 SHALL NOT 豁免负责人职位对应规则。团队成员关系的写入校验见 `backend--user-team`；用于选择团队负责人或成员的候选集合 SHALL 按同一规则过滤，候选过滤不构成授权。

#### Scenario: 不合法负责人被拒绝
- **WHEN** 有团队增改权限的操作者指定非团队长的用户为团队负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不返回 `FORBIDDEN`，不写入团队

#### Scenario: 管理员指定不合法负责人也被拒绝
- **WHEN** 管理员创建团队或修改团队负责人时指定非团队长的用户为负责人
- **THEN** 同样返回 `VALIDATION_FAILED`，不因管理员全局能力而放行

#### Scenario: 负责人任命不改变职位
- **WHEN** 一名团队长被任命为团队负责人
- **THEN** 其职位与权限矩阵行保持不变，团队维护仍按矩阵判定

#### Scenario: 负责人为空不扩大维护范围
- **WHEN** 一个团队尚未任命负责人，非管理员或创始人尝试按团队长身份维护该团队
- **THEN** 拒绝该操作，不因负责人为空而视为其负责人或开放维护范围

#### Scenario: 目标不存在仍为 404
- **WHEN** 授权已建立后创建团队或修改团队负责人时指定的负责人用户不存在，无论其预期职位为何
- **THEN** 仍返回 `NOT_FOUND`（HTTP 404），不因负责人职位校验改为 400

### Requirement: 部门负责人创建团队并任命负责人
管理员与创始人 SHALL 保留全局团队创建与负责人任命能力，但该全局能力 SHALL NOT 豁免负责人必须为团队长的职位对应规则。部门老总 SHALL 只能在本人负责的部门下创建团队、修改团队并任命团队负责人，SHALL NOT 维护其他部门团队。团队长 SHALL 按 `backend--role-permission` 的团队增改矩阵判定（当前权威值为 `crt:edit:team`），且仅能修改本人负责团队的名称：SHALL NOT 创建团队、任命或改任团队负责人、清空负责人、修改团队部门归属或修改其他团队；员工 SHALL 被拒绝。

#### Scenario: 部门老总维护下属团队长
- **WHEN** 部门老总为本人负责部门下的团队任命负责人
- **THEN** 允许操作，指定负责人须为已存在且职位为团队长的用户

#### Scenario: 越出本部门被拒绝
- **WHEN** 部门老总为其他部门创建团队或任命团队负责人
- **THEN** 返回 FORBIDDEN，团队及负责人保持原值

#### Scenario: 团队长不能自行任命或改属
- **WHEN** 团队长请求创建团队、改任或清空负责人、改变所属部门或修改其他团队
- **THEN** 拒绝该操作，不以其为现任负责人而放行

#### Scenario: 团队长修改本人负责团队名称
- **WHEN** 团队长按团队增改矩阵修改本人负责团队的团队名，且请求中的负责人标识与团队现值一致
- **THEN** 允许修改名称，负责人与所属部门保持原值；不因修改端点同时承载负责人字段而按任命拒绝

### Requirement: 团队任命先锁用户并按用户、部门、团队取锁

创建团队或修改团队并指定负责人变化时，团队模块 SHALL 在读取被任命用户的职位/状态与写入团队前，通过共享用户生命周期锁端口锁定该用户；随后 SHALL 按既有规则锁定团队所属部门行、读取锁后的部门与团队事实。锁顺序 SHALL 为被任命用户 → 部门行（按标识升序）→ 团队行（按标识升序），SHALL NOT 先锁部门再锁用户。

#### Scenario: 离职持锁时团队任命等待
- **WHEN** 离职事务已持有某用户行锁，另一事务同时将其任命为团队负责人
- **THEN** 任命等待同一用户锁；离职提交后按已离职用户返回 `NOT_FOUND`，团队负责人不被写入

### Requirement: 团队任命锁后使用最新用户职位

锁后 SHALL 使用最新用户事实判定：用户不存在或已离职 SHALL 按 `backend--user` 的引用存在性映射返回 `NOT_FOUND`；职位不是 `TEAM_LEAD` SHALL 返回 `VALIDATION_FAILED` 并定位 `leaderId`；均 SHALL NOT 写入团队名或负责人。

#### Scenario: 锁后职位不合格被拒
- **WHEN** 等待用户锁期间该用户职位已变为非团队长
- **THEN** 取得锁后按最新职位返回 `VALIDATION_FAILED(leaderId)`，不保存团队名或负责人

### Requirement: 团队任命基线授权与目标依赖错误不变

基线授权 SHALL 先于目标读取；锁前 SHALL NOT 读取目标用户或目标团队来绕过基线授权。目标依赖授权缺失 SHALL 返回 `FORBIDDEN`，无条件授权缺失 SHALL 返回 `NOT_FOUND`。

#### Scenario: 团队长边界不变
- **WHEN** 团队长请求创建团队、改任/清空负责人或修改非本人负责团队
- **THEN** 仍按本规格返回 `FORBIDDEN`，共享用户锁不扩大其权限

### Requirement: 离职清空团队负责人并保留团队

离职清理 SHALL 将指向离职用户的所有团队负责人引用置空，并按 `backend--user-team` 既有删除语义删除其有效团队成员关系；团队记录保留。该清理由 `backend--user` 的同一用户锁事务完成，团队模块不新增外部清空端点。上述串行化 SHALL NOT 改变团队负责人只能为团队长或为空、同一用户可负责多个团队、团队长仅可修改本人负责团队名称而不得创建/任命/改任/清空负责人、负责人未变化不按任命处理，以及既有 Q101 部门锁规则。

#### Scenario: 任命先提交时离职清空负责人
- **WHEN** 团队负责人任命先取得用户锁并提交，离职随后取得同一用户锁
- **THEN** 离职看到该负责人引用并将其置空，团队记录保留

### Requirement: 团队组织操作按团队权限判定
团队组织操作 SHALL 同时核验权限矩阵基础准则与本规格的操作边界。部门老总的团队增改完全放行配置 SHALL NOT 绕过本人负责部门范围；团队长的负责人准则 SHALL 支持本人负责团队的名称修改与成员关系维护，不授予团队创建、负责人任命、负责人清空或部门改属资格。修改团队 SHALL 按字段与操作判定：有效变化仅限名称时按矩阵放行；负责人标识与现值不一致（含 null 清空）即视为任命或改任，团队长 SHALL 被拒绝；负责人标识与现值一致 SHALL NOT 被误判为任命。团队所属部门标识一旦出现即视为改属，按本规格拒绝，管理员与创始人亦然。

#### Scenario: 基础准则不能绕过操作边界
- **WHEN** 部门老总以团队增改完全放行为由维护其他部门团队
- **THEN** 仍按组织范围拒绝

#### Scenario: 负责人未变不按任命处理
- **WHEN** 有团队修改权限的操作者在改名请求中回传与团队现值相同的负责人标识
- **THEN** 该负责人字段不构成本次任命，不重新按负责人职位对应规则或部门归属校验；团队名称按请求更新

#### Scenario: 团队长改任或清空负责人被拒绝
- **WHEN** 团队长请求将本人负责团队的负责人改为其他用户或 null
- **THEN** 返回 `FORBIDDEN`，团队名称、负责人与所属部门均不变

#### Scenario: 团队长不能修改其他团队
- **WHEN** 团队长请求修改非本人负责团队
- **THEN** 返回 `FORBIDDEN`，目标团队不变，不泄露无权团队细节

#### Scenario: 员工不能修改团队
- **WHEN** 员工请求修改任意团队的名称或负责人
- **THEN** 按团队增改矩阵的拦截准则返回 `FORBIDDEN`，团队保持不变

### Requirement: 团队模块提供组织关系事实
团队模块 SHALL 提供所属部门与负责人事实，组织树 SHALL 按部门、其下团队、团队负责人及成员呈现。成员关系 SHALL 引用 backend--user-team，SHALL NOT 用负责人字段替代；用户自身部门关系仍由 backend--user-department 提供。

#### Scenario: 分别提供组织事实
- **WHEN** 调用方读取团队组织关系
- **THEN** 得到显式所属部门、负责人及独立成员关系，不以用户自身部门关系替代团队部门归属

### Requirement: 团队集合读取与团队数计数
团队模块 SHALL 为管理端首页「团队数」提供真实计数，并 SHALL 提供分页的团队集合读取，作为该指标的真实来源：计数 SHALL 只计未逻辑删除的团队记录，SHALL NOT 使用估算、缓存快照，也 SHALL NOT 另建统计表把计数责任移出本表。团队数 SHALL 按团队记录计数，不因多条成员关系重复计数；已有无部门团队不纳入本规格的迁移兼容范围；本规格不新增迁移，也不执行真实数据库清洗。

集合读取 SHALL 按 `standard--api-read-pattern` 返回识别与选择所需的摘要（团队标识、名称、负责人与所属部门），支持按名称过滤，并按稳定键排序；空结果 SHALL 是成功的空集合。读取权限按本规格引用的团队查看配置判定，计数与集合 SHALL NOT 绕过该查看范围，SHALL NOT 将组织维护范围自动当作查看范围。

#### Scenario: 成员关联不重复计数
- **WHEN** 同一团队关联多名成员
- **THEN** 团队数只计该团队一次

#### Scenario: 逻辑删除不计
- **WHEN** 一个团队被逻辑删除
- **THEN** 团队数不含该记录

#### Scenario: 集合分页稳定
- **WHEN** 连续两次读取同一批团队
- **THEN** 顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`

### Requirement: 团队业务异常按统一错误族映射
团队模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权团队。校验 SHALL 按字段格式、基准操作资格、目标引用存在性的顺序执行：字段非法最先 `VALIDATION_FAILED`；矩阵 `stp` 或员工硬性禁止在读取目标团队/部门前 `FORBIDDEN`；目标依赖授权（部门老总、团队长）无法由目标事实建立时按 `FORBIDDEN`，无条件授权者（管理员/创始人）才以 `NOT_FOUND` 表达目标不存在。本表未定义状态机或团队名唯一键，SHALL NOT 把重复团队名机械映射为 `STATE_CONFLICT`；新建或修改团队缺失所属部门 SHALL 按字段校验失败处理。

#### Scenario: 团队失败按操作条件映射
- **WHEN** 团队操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 团队名缺失或非法、所属部门标识缺失或非法、变更负责人时指定负责人职位不是团队长 | 指明失败字段（负责人问题为 `leaderId`），不写入，已有团队记录不变；空负责人不归入本行 |
| `NOT_FOUND` | 404 | 按标识读取不存在的团队；基准授权为无条件（管理员/创始人）时目标团队/部门不存在；授权已建立后指定负责人用户不存在 | 拒绝写入且不生成孤立团队；不暴露内部细节；目标依赖授权未建立时不归入本行 |
| `FORBIDDEN` | 403 | 任意角色请求团队改属；员工或矩阵 `stp` 的基准无权；部门老总/团队长在目标事实建立授权前遇不存在目标；部门老总越出本人负责部门维护团队；团队长请求创建、改任或清空负责人、修改其他团队 | 拒绝且记录不变，不枚举无权团队；目标职位不合法不归入本行 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 员工创建被拦截
- **WHEN** 员工请求创建一个团队
- **THEN** 返回 `FORBIDDEN`，不因其关联部门或团队而放行

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 授权已建立后创建团队或修改团队负责人时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该团队，已有团队记录不被修改

#### Scenario: 字段非法先于授权
- **WHEN** 无权操作者提交缺少团队名或缺少所属部门的请求
- **THEN** 返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定

#### Scenario: 基准无权不读目标
- **WHEN** 员工或团队长请求创建/修改团队
- **THEN** 先返回 `FORBIDDEN`，不读取部门或团队

#### Scenario: 部门老总遇不存在部门或团队
- **WHEN** 部门老总创建团队时部门不存在，或修改时团队不存在/不在本人部门
- **THEN** 返回 `FORBIDDEN`，不泄露目标存在性

#### Scenario: 管理员遇不存在目标
- **WHEN** 管理员或创始人创建团队时部门不存在，或修改时团队不存在
- **THEN** 返回 `NOT_FOUND`，不写入团队

#### Scenario: 不合法负责人按校验失败处理
- **WHEN** 有团队增改权限的操作者指定非团队长的用户为团队负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不返回 `FORBIDDEN`，不写入团队

#### Scenario: 创建缺少部门
- **WHEN** 新建团队未提供所属部门
- **THEN** 返回 VALIDATION_FAILED，不创建团队

### Requirement: 团队接口面

团队模块 SHALL 以 `/api/teams` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/teams` | 分页读取团队集合，支持按团队名过滤 |
| `GET` | `/api/teams/count` | 读取团队数，供管理端首页指标 |
| `GET` | `/api/teams/{teamId}` | 读取单个团队详情 |
| `POST` | `/api/teams` | 在已存在部门下创建团队，可暂不任命负责人 |
| `PUT` | `/api/teams/{teamId}` | 修改本团队名称与负责人；团队长仅可修改本人负责团队的团队名 |
| `DELETE` | `/api/teams/{teamId}` | 逻辑删除团队 |

#### Scenario: 集合读取
- **WHEN** 请求 `GET /api/teams`
- **THEN** 返回统一结构，数据字段为分页的团队摘要集合

#### Scenario: 按名称过滤
- **WHEN** 请求 `GET /api/teams?name=<片段>`
- **THEN** 只返回团队名包含该片段的团队；无匹配时返回成功的空集合

#### Scenario: 员工创建被拦截
- **WHEN** 职位为员工的用户请求 `POST /api/teams`
- **THEN** 返回 `FORBIDDEN`，不创建团队

### Requirement: 团队创建与修改请求形状
创建请求 SHALL 携带所属部门标识；负责人标识 MAY 缺省或为 null，表示创建时暂不任命。修改请求 SHALL NOT 携带所属部门标识。请求中 SHALL NOT 存在任何可改变已有团队部门归属的字段取值。暂不任命不改变后续指定或更换负责人时的存在性、团队长职位对应与团队部门归属校验。

#### Scenario: 创建必须给出部门
- **WHEN** 请求 `POST /api/teams` 未携带所属部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不创建团队

#### Scenario: 创建时暂不任命负责人
- **WHEN** 请求 `POST /api/teams` 未提供负责人标识或显式传入 null
- **THEN** 创建成功，团队负责人为空；之后可通过修改接口指定或更换负责人

#### Scenario: 团队长改名复用修改接口
- **WHEN** 团队长修改本人负责团队名称
- **THEN** 通过既有 `PUT /api/teams/{teamId}` 完成，不新增改名端点；请求中的负责人标识须与团队现值一致

### Requirement: 改属请求在接口层被拒绝

修改团队与创建团队 SHALL 在接口层区分：修改请求中出现的所属部门标识 SHALL 被判定为改属请求，SHALL 返回 `FORBIDDEN`，SHALL NOT 静默忽略该字段后按名称与负责人更新成功。团队所属部门 SHALL 只能由创建时指定，此后不再变化。

#### Scenario: 修改请求携带部门标识
- **WHEN** 任意职位用户请求 `PUT /api/teams/{teamId}` 且请求体携带所属部门标识
- **THEN** 返回 `FORBIDDEN`，团队名称、负责人与所属部门均保持原值

#### Scenario: 修改请求不携带部门标识
- **WHEN** 有资格的操作者请求 `PUT /api/teams/{teamId}` 且请求体不含所属部门标识
- **THEN** 按团队名称与负责人更新，所属部门保持原值

#### Scenario: 管理员也不能改属
- **WHEN** 管理员请求将已有团队改属另一个部门
- **THEN** 返回 `FORBIDDEN`，不因完全放行准则而放行

### Requirement: 团队摘要与详情的字段按场景取用

团队集合读取 SHALL 返回识别与选择所需的摘要字段：团队标识、团队名、团队负责人标识与所属部门标识。单团队读取 SHALL 在摘要之外返回该团队的详细内容：负责人姓名、所属部门名称、启用状态与创建时间。两者 SHALL 使用同一对象标识以便对应，SHALL NOT 以负责人自身的用户—部门关系替代团队所属部门。

#### Scenario: 摘要含显式部门
- **WHEN** 读取团队集合
- **THEN** 每个条目带有团队标识、团队名、负责人标识与所属部门标识

#### Scenario: 详情补充名称与状态
- **WHEN** 按团队标识读取详情
- **THEN** 返回负责人姓名、所属部门名称、启用状态与创建时间，团队标识与集合读取中的一致

#### Scenario: 负责人多部门仍按显式归属
- **WHEN** 团队负责人关联多个部门
- **THEN** 详情中的所属部门仍为团队的显式归属，不随负责人的部门关系变化

### Requirement: 团队集合读取与计数的分页判据

团队集合读取 SHALL 支持分页并按稳定键排序，响应 SHALL 明确给出是否还有下一页。团队数 SHALL 由独立的计数端点提供，其值 SHALL 只计未逻辑删除的团队记录，SHALL NOT 因成员关系重复计数，SHALL NOT 使用估算、缓存快照或另建的统计表。

#### Scenario: 客户端可判断末页
- **WHEN** 请求团队集合的最后一页
- **THEN** 响应明示没有下一页，客户端据此停止翻页

#### Scenario: 成员关联不重复计数
- **WHEN** 同一团队关联多名成员
- **THEN** 团队数只计该团队一次

#### Scenario: 计数与集合总数一致
- **WHEN** 在同一查看范围下分别请求团队数与团队集合的分页总数
- **THEN** 两者相等

### Requirement: 组织接口使用共享认证和零起始分页
接口 SHALL 在 OpenAPI 中声明 Authorization 请求头，用户引用 SHALL 使用共享用户事实的 64 位整数标识。团队更新契约 SHALL NOT 包含 deptId 字段；服务端 SHALL 拒绝手工提供该字段的请求，并保留负责人 null 表示清空的语义。团队长改名时 SHALL 回传与团队现值一致的负责人标识，SHALL NOT 以省略或 null 表达「不修改负责人」。

组织接口 SHALL 通过共享认证边界取得当前操作者，SHALL NOT 信任客户端自报用户标识。用户身份、角色、姓名以及团队成员关系 SHALL 由所属模块通过窄接口提供，组织模块 SHALL NOT 为这些外部事实另建持久化实现。外部依赖未接入时 SHALL 明确拒绝，SHALL NOT 返回伪造的成功结果。

集合分页 SHALL 使用从 0 起的 page（默认 0）和 1–100 的 size（默认 20）；非法参数 SHALL 返回 400。响应 SHALL 使用 items/page/size/total/last，page 与请求一致。

#### Scenario: 第一页与无效页码
- **WHEN** 调用方省略 page，或传入负数 page
- **THEN** 省略时读取第 0 页，负数时返回参数错误

#### Scenario: 空结果与超出末页
- **WHEN** 集合为空，或请求超出末页
- **THEN** 返回空 items、实际 total 与 last=true


## 边界与依赖

团队所属部门见 backend--department，成员关系见 backend--user-team，用户自身部门关系见 backend--user-department，组织树见 frontend--admin-organization。本次管理仅指团队组织关系维护与负责人任命，不扩大人员资料、任务或审核权限；团队成员关系维护按 backend--user-team 的组织范围与权限矩阵判定，不因负责人任命改变职位或矩阵。负责人及成员必须具有团队所在部门的用户—部门关系；负责人须为团队长，成员不得为管理员、创始人或部门老总，引用 `backend--role-permission` 的组织职位规则；团队不得改属。已有无部门团队不在本规格的迁移兼容范围；本规格不新增迁移，也不执行真实数据库清洗。所属部门被逻辑删除时，下属团队 SHALL 一并逻辑删除，不改属其他部门；团队记录及已有关系不作物理删除，不扩大为删除用户、任务或日志。本表仍遵循 standard--backend-data-model-common 的逻辑删除要求；计数与分页引用 standard--api-read-pattern、standard--backend-data-access，供 frontend--admin-home 使用，不另建统计表。负责人任命与离职清理共用 `backend--user` 定义的用户生命周期行锁，锁顺序为用户 → 部门 → 团队；既有 Q101 部门锁规则不删除、不放宽。离职时团队负责人引用由用户模块在同一事务内清空，团队模块不新增对外清空接口。

## CodeArts 关联

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

接口级要求尚未录入 CodeArts：团队接口面、改属请求在接口层被拒绝、团队摘要与详情的字段按场景取用、团队集合读取与计数的分页判据；以下仅列出已存在的关联，未覆盖部分以本段为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 团队 | Epic | [71163524 团队管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 团队记录标识名称与负责人、团队归属一个部门、部门负责人创建团队并任命负责人、团队组织操作按团队权限判定、团队模块提供组织关系事实（团队 段） |
| 团队 | Feature | [71163527 团队信息与负责人关系](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163527) | 团队记录标识名称与负责人、团队归属一个部门、团队模块提供组织关系事实 |
| 团队 | Story | [71163530 团队记录的标识、名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163530) | 团队记录标识名称与负责人 |
| 团队 | Story | [71163533 团队归属一个部门且禁止改属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163533) | 历史要求已由“团队归属一个部门”替代，远端待同步 |
| 团队 | Story | [71163536 对外提供负责人与组织关系事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163536) | 团队模块提供组织关系事实 |
| 团队 | Feature | [71163537 团队创建与负责人任命](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163537) | 部门负责人创建团队并任命负责人、团队组织操作按团队权限判定 |
| 团队 | Story | [71163540 按团队权限创建团队并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163540) | 部门负责人创建团队并任命负责人、团队组织操作按团队权限判定 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 团队集合读取与团队数计数、团队业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 团队业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 团队业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 团队集合读取与团队数计数 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 团队集合读取与团队数计数 |
