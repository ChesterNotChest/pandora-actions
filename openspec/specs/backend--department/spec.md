# backend--department Specification

## Purpose

定义部门这一张实体表的标识、名称和负责人，以及创始人建立部门并任命负责人的行为。部门成员归属交由独立用户—部门关系表表达，部门访问规则引用职位—权限实体配置，以负责人作为部门修改的直接关联事实。部门包含团队；部门老总仅能在本人负责部门范围内维护组织关系，范围内查看与增改由权限矩阵决定。部门负责人只能是部门老总且可为空，普通部门成员仍只受职位上限约束；任命或加入不改变职位或矩阵。团队与成员的具体操作分别见 backend--team 与 backend--user-team。

## Requirements

### Requirement: 部门记录标识名称与负责人
系统 SHALL 持久化部门，每条部门记录 SHALL 包含部门 id、部门名与部门负责人 id。负责人可为空；指定负责人时，该标识 SHALL 对应一名已存在用户，且该用户职位 SHALL 为部门老总（`DEPARTMENT_HEAD`）。管理员、创始人、团队长与员工 SHALL NOT 担任部门负责人，管理员与创始人的全局能力 SHALL NOT 豁免该规则。任命 SHALL NOT 自动改变用户职位或权限矩阵。用于选择部门负责人的候选集合 SHALL 按同一职位对应关系过滤；候选过滤不构成授权。普通部门成员的职位上限仍按 `backend--role-permission` 的成员规则判定，不因负责人规则收紧。

#### Scenario: 部门有负责人
- **WHEN** 一个部门被创立
- **THEN** 该部门记录中包含其标识、名称与负责人

#### Scenario: 负责人引用有效用户
- **WHEN** 授权已建立后创建或修改部门时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有部门记录不被修改

#### Scenario: 负责人职位不是部门老总
- **WHEN** 创建或修改部门时指定管理员、创始人、团队长或员工为负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不写入部门，已有部门记录不变

#### Scenario: 未指定负责人
- **WHEN** 创建部门时未提供负责人标识或显式传入 null，或修改部门时清空负责人
- **THEN** 操作成功，部门负责人为空；该空值不使任何非管理员或创始人自动获得该部门的维护范围

#### Scenario: 负责人任命不改变职位
- **WHEN** 一名部门老总被任命为部门负责人
- **THEN** 其职位与权限矩阵行保持不变，部门维护仍按矩阵判定

### Requirement: 创始人创立部门并任命负责人
创始人 SHALL 能创立部门并任命部门负责人；部门操作的访问判定 SHALL 引用 `backend--role-permission` 中的部门配置。任命负责人 SHALL 满足本规格的负责人职位对应规则（只能为部门老总，或为空），创始人或管理员的全局能力 SHALL NOT 豁免该规则，也不得借任命自动改变目标用户职位。

#### Scenario: 创始人创立部门
- **WHEN** 创始人创立一个部门并任命该部门负责人
- **THEN** 该部门存在，且被任命者成为该部门负责人

#### Scenario: 管理员指定不合法负责人也不是豁免
- **WHEN** 管理员或创始人创建或修改部门时指定非部门老总的用户为负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不因管理员或创始人的全局能力而放行

### Requirement: 部门老总只能修改自己负责的部门
部门创建 SHALL 由管理员或创始人执行，部门老总 SHALL NOT 创建部门。部门老总 SHALL 能修改自己负责的部门，其 `crt:edit:dept` SHALL 按部门负责人 id 判定，不要求部门具有创建者字段。负责人为空时 SHALL NOT 视为任意部门老总可维护该部门：部门老总仍须是负责人本人，管理员与创始人保留全局范围。将部门「增改」合为 `edit` 的配置 SHALL NOT 取消创建与修改的操作边界。

#### Scenario: 上级委派
- **WHEN** 部门老总尝试创建部门
- **THEN** 系统拦截，部门须由管理员或创始人建立并委派负责人

#### Scenario: 老总修改本部门
- **WHEN** 部门老总修改自己负责的部门
- **THEN** 系统放行修改

#### Scenario: 老总修改其他部门
- **WHEN** 部门老总尝试修改其他负责人所负责的部门
- **THEN** 系统拦截

#### Scenario: 负责人为空不扩大维护范围
- **WHEN** 一个部门尚未任命负责人，非管理员或创始人尝试修改该部门
- **THEN** 系统按维护范围拦截，不因负责人为空而把部门开放给任意部门老总

### Requirement: 部门任命先锁用户并按用户、部门、团队取锁

创建部门或修改部门并指定负责人时，部门模块 SHALL 在读取被任命用户的职位/状态与写入部门前，通过共享用户生命周期锁端口锁定该用户；随后 SHALL 按既有规则锁定目标部门行（修改时）并读取锁后的部门事实。锁顺序 SHALL 为被任命用户 → 部门行（多个部门按标识升序）→ 团队行（多个团队按标识升序遍历），SHALL NOT 先锁部门再锁用户。

#### Scenario: 离职持锁时任命等待
- **WHEN** 离职事务已持有某用户行锁，另一事务同时将其任命为部门负责人
- **THEN** 任命等待同一用户锁；离职提交后按已离职用户返回 `NOT_FOUND`，部门负责人不被写入

### Requirement: 部门任命锁后使用最新用户职位

锁后 SHALL 使用最新用户事实判定：用户不存在或已离职 SHALL 按 `backend--user` 的引用存在性映射返回 `NOT_FOUND`；职位不是 `DEPARTMENT_HEAD` SHALL 返回 `VALIDATION_FAILED` 并定位 `leaderId`；均 SHALL NOT 写入部门或负责人。

#### Scenario: 锁后职位不合格被拒
- **WHEN** 等待用户锁期间该用户职位已变为非部门老总
- **THEN** 取得锁后按最新职位返回 `VALIDATION_FAILED(leaderId)`，不保存部门名或负责人

### Requirement: 部门任命基线授权与目标依赖错误不变

基线授权 SHALL 先于目标读取；锁前 SHALL NOT 读取目标用户或目标部门来绕过基线授权。目标依赖授权缺失 SHALL 返回 `FORBIDDEN`，无条件授权缺失 SHALL 返回 `NOT_FOUND`。

#### Scenario: 基线授权与目标依赖错误不变
- **WHEN** 无权操作者提交部门修改，或部门老总在目标部门事实建立前请求不存在的部门
- **THEN** 仍先返回 `FORBIDDEN`，不因新增用户锁提前读取目标或改为 `NOT_FOUND`

### Requirement: 离职清空部门负责人并保留部门

离职清理 SHALL 将指向离职用户的所有部门负责人引用置空并保留部门记录；该清理由 `backend--user` 的同一用户锁事务完成，部门模块只提供清理事实，不新增外部清空端点，也不因此放宽负责人只能为部门老总或为空的规则。上述串行化 SHALL NOT 改变同一用户可负责多个部门、负责人可为空、部门创建仍限管理员/创始人、部门老总仅维护本人负责部门及既有 Q101 部门锁规则。

#### Scenario: 任命先提交时离职清空负责人
- **WHEN** 部门负责人任命先取得用户锁并提交，离职随后取得同一用户锁
- **THEN** 离职看到该负责人引用并将其置空，部门记录保留

### Requirement: 部门删除时一并删除下属团队
部门删除 SHALL 沿用全局逻辑删除要求，并将显式归属该部门的所有下属团队一并逻辑删除，SHALL NOT 将团队改属其他部门。部门及团队记录、已有关系 SHALL NOT 被物理删除；该操作 SHALL NOT 删除用户、任务或日志。删除资格仍按本规格引用的部门权限核验，不增加独立授权。

#### Scenario: 删除含团队的部门
- **WHEN** 有权操作者删除一个仍包含团队的部门
- **THEN** 部门及其下属团队一并被标记为已停用，不再计入有效部门数与团队数，其他部门及其团队不受影响

### Requirement: 部门集合读取与部门数计数
部门模块 SHALL 为管理端首页「部门数」提供真实计数，并 SHALL 提供分页的部门集合读取，作为该指标的真实来源：计数 SHALL 只计未逻辑删除的部门记录，SHALL NOT 使用估算、缓存快照，也 SHALL NOT 另建统计表把计数责任移出本表。

集合读取 SHALL 按 `standard--api-read-pattern` 返回识别与选择所需的摘要（部门标识、名称与负责人），支持按名称过滤，并按稳定键排序；空结果 SHALL 是成功的空集合。读取权限按本规格引用的部门查看配置判定，计数与集合 SHALL NOT 绕过该查看范围。

#### Scenario: 逻辑删除不计
- **WHEN** 一个部门被逻辑删除
- **THEN** 部门数不含该记录，其成员关系事实不被物理删除

#### Scenario: 空集合返回零
- **WHEN** 公司尚无部门
- **THEN** 部门数返回零并给出成功空集合，不返回占位或虚构数据

#### Scenario: 集合分页稳定
- **WHEN** 连续两次读取同一批部门
- **THEN** 顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`

### Requirement: 部门业务异常按统一错误族映射
部门模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权部门。校验 SHALL 按字段格式、基准操作资格、目标引用存在性的顺序执行：字段非法最先 `VALIDATION_FAILED`；矩阵 `stp` 或员工/团队长等硬性禁止在读取目标部门前 `FORBIDDEN`；部门老总的维护资格依赖目标负责人事实，目标不存在时 SHALL 返回 `FORBIDDEN`；管理员/创始人的无条件授权才以 `NOT_FOUND` 表达目标不存在。本表未定义状态机或部门名唯一键，SHALL NOT 把重复部门名机械映射为 `STATE_CONFLICT`。

#### Scenario: 部门失败按操作条件映射
- **WHEN** 部门操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 部门名缺失或非法、变更负责人时指定负责人职位不是部门老总 | 指明失败字段（负责人问题为 `leaderId`），不写入，已有部门记录不变；空负责人不归入本行 |
| `NOT_FOUND` | 404 | 按标识读取不存在的部门；管理员/创始人的无条件授权下目标部门或负责人用户不存在 | 拒绝写入且不生成孤立部门；不暴露内部细节；目标依赖授权未建立时不归入本行 |
| `FORBIDDEN` | 403 | 部门老总请求创建部门；部门老总在目标部门事实建立授权前遇不存在/非本人负责部门；员工或团队长等基准无权；无部门增改权限的请求 | 判据是负责人事实，文案不枚举无权部门（与 `NOT_FOUND` 相区分）；目标职位不合法不归入本行 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 创建被拦截与不存在相区分
- **WHEN** 分别读取一个不存在的部门与请求创建一个部门（操作者为部门老总）
- **THEN** 前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 授权已建立后创建或修改部门时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该部门，已有部门记录不被修改

#### Scenario: 字段非法先于授权
- **WHEN** 无权操作者提交部门名为空或超长的请求
- **THEN** 返回 `VALIDATION_FAILED` 并指明字段，不进入目标读取或权限判定

#### Scenario: 基准无权不读目标
- **WHEN** 员工或团队长请求创建、修改或删除部门
- **THEN** 先返回 `FORBIDDEN`，不读取部门或负责人

#### Scenario: 部门老总遇不存在部门
- **WHEN** 部门老总请求修改或删除不存在的部门
- **THEN** 返回 `FORBIDDEN`，不以 `NOT_FOUND` 泄露部门是否存在

#### Scenario: 管理员遇不存在部门
- **WHEN** 管理员或创始人请求修改或删除不存在的部门
- **THEN** 返回 `NOT_FOUND`，不写入或停用任何部门

#### Scenario: 不合法负责人按校验失败处理
- **WHEN** 有部门增改权限的操作者指定非部门老总的用户为部门负责人
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并指明 `leaderId`，不返回 `FORBIDDEN`，不写入部门

#### Scenario: 目标不存在仍为 404
- **WHEN** 授权已建立后创建部门或修改部门负责人时指定的负责人用户不存在，无论其预期职位为何
- **THEN** 仍返回 `NOT_FOUND`（HTTP 404），不因负责人职位校验改为 400

#### Scenario: 持久化失败不改记录
- **WHEN** 部门修改在提交阶段失败
- **THEN** 返回 `INTERNAL_ERROR` 且不含堆栈，名称与负责人保持原值

### Requirement: 部门接口面

部门模块 SHALL 以 `/api/departments` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/departments` | 分页读取部门集合，支持按部门名过滤 |
| `GET` | `/api/departments/count` | 读取部门数，供管理端首页指标 |
| `GET` | `/api/departments/{deptId}` | 读取单个部门详情 |
| `POST` | `/api/departments` | 创建部门并可暂不任命负责人 |
| `PUT` | `/api/departments/{deptId}` | 修改本部门名称与负责人；负责人可清空 |
| `DELETE` | `/api/departments/{deptId}` | 逻辑删除部门并一并逻辑删除下属团队 |

#### Scenario: 集合读取
- **WHEN** 请求 `GET /api/departments`
- **THEN** 返回统一结构，数据字段为分页的部门摘要集合

#### Scenario: 按名称过滤
- **WHEN** 请求 `GET /api/departments?name=<片段>`
- **THEN** 只返回部门名包含该片段的部门；无匹配时返回成功的空集合

#### Scenario: 创建与修改的端点分离
- **WHEN** 部门老总分别请求 `POST /api/departments` 与 `PUT /api/departments/{deptId}`
- **THEN** 前者返回 `FORBIDDEN`，后者在其负责该部门时放行，创建与修改的操作边界在接口层保持分离

#### Scenario: 删除端点
- **WHEN** 有权操作者请求 `DELETE /api/departments/{deptId}`
- **THEN** 返回成功，该部门与其下属团队被标记为已停用，其它部门及团队不受影响

### Requirement: 部门接口错误沿用统一映射
无权限与不存在 SHALL 按本规格既有的部门业务异常映射返回，接口前置于该映射之前 SHALL NOT 有额外的放行分支。

#### Scenario: 接口错误沿用统一映射
- **WHEN** 任一部门接口因无权限或目标不存在而失败
- **THEN** 按部门业务异常映射返回对应 code 与 HTTP 状态，接口层不增加额外放行分支

### Requirement: 部门摘要与详情的字段按场景取用

部门集合读取 SHALL 返回识别与选择所需的摘要字段：部门标识、部门名与负责人标识。单部门读取 SHALL 在摘要之外返回该部门的详细内容：负责人姓名、启用状态与创建时间。两者 SHALL 使用同一对象标识以便对应，字段 SHALL NOT 以「列表不得含详情」为由被机械删减，也 SHALL NOT 把存储字段无差别塞入任一形状。

#### Scenario: 摘要足以识别
- **WHEN** 读取部门集合
- **THEN** 每个条目的部门标识、部门名与负责人标识齐备，足以在选择器中区分并选中一个部门

#### Scenario: 详情补充姓名与状态
- **WHEN** 按部门标识读取详情
- **THEN** 返回负责人姓名、启用状态与创建时间，且部门标识与集合读取中的一致

#### Scenario: 负责人姓名为空
- **WHEN** 一个部门尚未任命负责人
- **THEN** 详情中的负责人标识与姓名均为空，不返回占位或虚构的负责人

### Requirement: 部门集合读取与计数的分页判据

部门集合读取 SHALL 支持分页并按稳定键排序，响应 SHALL 明确给出是否还有下一页，使客户端无须猜测条数即可停止翻页。部门数 SHALL 由独立的计数端点提供，其值 SHALL 与同一查看范围下集合的分页总数一致，SHALL NOT 使用估算、缓存快照或另建的统计表。

#### Scenario: 客户端可判断末页
- **WHEN** 请求部门集合的最后一页
- **THEN** 响应明示没有下一页，客户端据此停止翻页

#### Scenario: 跨页不重不漏
- **WHEN** 逐页遍历部门集合
- **THEN** 各页并集无重复、无遗漏，重复请求同一页得到相同顺序

#### Scenario: 计数与集合人数一致
- **WHEN** 在同一查看范围下分别请求部门数与部门集合的分页总数
- **THEN** 两者相等

### Requirement: 组织接口使用共享认证和零起始分页
接口 SHALL 在 OpenAPI 中声明 Authorization 请求头，用户引用 SHALL 使用共享用户事实的 64 位整数标识。

组织接口 SHALL 通过共享认证边界取得当前操作者，SHALL NOT 信任客户端自报用户标识。用户身份、角色、姓名以及团队成员关系 SHALL 由所属模块通过窄接口提供，组织模块 SHALL NOT 为这些外部事实另建持久化实现。外部依赖未接入时 SHALL 明确拒绝，SHALL NOT 返回伪造的成功结果。

集合分页 SHALL 使用从 0 起的 page（默认 0）和 1–100 的 size（默认 20）；非法参数 SHALL 返回 400。响应 SHALL 使用 items/page/size/total/last，page 与请求一致；空结果和超出末页 SHALL 返回空 items、实际 total 以及 last=true。

#### Scenario: 第一页与无效页码
- **WHEN** 调用方省略 page，或传入负数 page
- **THEN** 省略时读取第 0 页，负数时返回参数错误


## 边界与依赖

成员归属见 `backend--user-department`，团队见 `backend--team`，组织树呈现仍见 `frontend--admin-organization`。部门通过团队所属部门关联包含团队，不在部门表另存重复团队列表。部门老总仅能在本人负责部门范围内按权限矩阵维护组织关系，负责人为空也不扩大该范围；部门成员不得为管理员或创始人，部门负责人只能为部门老总且可为空，均引用 `backend--role-permission` 的组织职位规则。本表不扩大人员资料、任务或审核权限。团队不得改属其他部门；部门删除时下属团队一并逻辑删除，保留记录及关系，不扩大为删除用户或业务数据。本表遵循 `standard--backend-data-model-common` 的全局逻辑删除要求。权限配置见 `backend--role-permission`，不增加创建者列；部门创建仍限管理员或创始人，不因团队操作按权限矩阵放行而放宽。部门集合读取与部门数计数作为管理端首页「部门数」的真实来源，被 `frontend--admin-home` 引用；聚合与分页判据引用 `standard--api-read-pattern` 与 `standard--backend-data-access`，不在部门表另建统计表。负责人任命与离职清理共用 `backend--user` 定义的用户生命周期行锁，锁顺序为用户 → 部门 → 团队；既有 Q101 部门锁不删除、不放宽。离职时部门负责人引用由用户模块在同一事务内清空，部门模块不新增对外清空接口。

## CodeArts 关联

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

接口级要求尚未录入 CodeArts：部门接口面、部门摘要与详情的字段按场景取用、部门集合读取与计数的分页判据；以下仅列出已存在的关联，未覆盖部分以本段为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 部门 | Epic | [71163523 部门管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 部门记录标识名称与负责人、创始人创立部门并任命负责人、部门老总只能修改自己负责的部门（部门 段） |
| 部门 | Feature | [71163526 部门记录与负责人事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163526) | 部门记录标识名称与负责人 |
| 部门 | Story | [71163529 部门记录标识名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163529) | 部门记录标识名称与负责人 |
| 部门 | Feature | [71163532 创立、任命与操作边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163532) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | [71163535 管理员或创始人创立部门并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163535) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | [71163539 部门老总仅修改自己负责的部门](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163539) | 部门老总只能修改自己负责的部门 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 部门集合读取与部门数计数、部门业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 部门业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 部门业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 部门集合读取与部门数计数 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 部门集合读取与部门数计数 |
