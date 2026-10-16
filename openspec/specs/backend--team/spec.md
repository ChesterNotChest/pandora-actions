# backend--team Specification

## Purpose

定义团队这一张实体表的标识、名称与负责人，以及团队创建与负责人任命按团队权限判定的行为。团队没有部门字段，也不被要求绑定部门或归属某个部门；成员关系由独立用户—团队关系表维护，部门与团队是两个独立的组织维度。

## Requirements

### Requirement: 团队记录标识名称与负责人
系统 SHALL 持久化团队，每条团队记录 SHALL 包含团队 id、团队名与团队负责人 id。团队负责人 id SHALL 对应一名用户。

#### Scenario: 团队有负责人
- **WHEN** 一个团队被创建
- **THEN** 该团队记录中包含其标识、名称与负责人

#### Scenario: 负责人引用有效用户
- **WHEN** 创建或修改团队时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有团队记录不被修改

### Requirement: 团队与部门之间没有硬关联
团队 SHALL NOT 持有指向部门的字段，也 SHALL NOT 被要求绑定部门或归属某个部门。团队的存在、查看与增改 SHALL NOT 以部门归属、部门成员关系或用户—部门关系为前提；团队 SHALL NOT 因推导不出部门归属而被隐藏、拒绝写入或拒绝呈现。

若调用方需要知道一个团队与哪些部门有关，只能把团队负责人自身的用户—部门关系作为该**负责人**的事实提供，SHALL NOT 将其强制解释为团队必需的部门归属字段，也 SHALL NOT 据此限制团队操作。

#### Scenario: 团队不持部门字段
- **WHEN** 检查团队的记录
- **THEN** 其中没有指向部门的字段，也没有任何必需绑定的部门归属

#### Scenario: 无部门归属不影响团队成立与呈现
- **WHEN** 一个团队没有可推导的部门归属
- **THEN** 该团队仍以自身标识、名称与负责人参与组织关系，不被隐藏，也不因缺少部门归属被拒绝增改

#### Scenario: 负责人部门关系是负责人自身的事实
- **WHEN** 需要知道一个团队与哪些部门有关
- **THEN** 经 `backend--user-department` 读取该团队负责人自身的部门关系，不写入团队部门字段，也不把它当作团队操作的前提

### Requirement: 部门负责人创建团队并任命负责人
团队的创建与团队负责人任命 SHALL 按 `backend--role-permission` 中的 `team` 资源准则判定：管理、创始、部门老总按该资源的完全放行准则可创建与任命，团队长按资源本身关联人（负责人）事实判定，员工按拦截准则拒绝。部门老总 SHALL 能创建团队并任命团队负责人，SHALL NOT 以其部门归属、是否为某部门成员或「先入本部门」为额外前提；组织操作 SHALL NOT 借部门限制绕回被废除的本级范围要求。

#### Scenario: 部门负责人创建团队
- **WHEN** 部门老总创建一个团队并任命团队负责人
- **THEN** 该团队存在，且不要求创建者与被任命者先属于同一部门

#### Scenario: 缺少团队增改权限被拦截
- **WHEN** 员工尝试创建团队或任命团队负责人
- **THEN** 按 `team` 资源的拦截准则拒绝，不因其部门归属而例外放行

### Requirement: 团队组织操作按团队权限判定
团队的组织操作（创建、负责人任命与增改）SHALL 按 `backend--role-permission` 的 `team` 资源准则与资源本身关联人（负责人）事实判定，SHALL NOT 以「本级」、部门归属或部门成员关系作为额外范围约束。

#### Scenario: 负责人事实决定团队增改
- **WHEN** 一名用户不是团队负责人，且其职位对 `team` 增改的准则为资源本身关联人
- **THEN** 该操作被拦截，判据是负责人事实，不引入部门归属比较

### Requirement: 团队模块提供组织关系事实
团队模块 SHALL 提供团队的负责人事实与成员关系事实；部门与团队 SHALL 作为并列的组织维度分别提供，团队 SHALL NOT 因没有部门归属而被省略。组织层级 SHALL 依据人员、部门、团队及各自的归属关系推导，SHALL NOT 依据部门对团队的硬包含关系，也 SHALL NOT 把团队部门归属设为推导的必需环节。用户—团队模块负责成员关系，团队模块 SHALL NOT 用负责人字段替代成员关系。

#### Scenario: 负责人与成员事实分别提供
- **WHEN** 调用方需要一个团队的负责人与成员
- **THEN** 分别得到负责人事实与 `backend--user-team` 的成员关系，不要求提供团队部门归属

#### Scenario: 负责人多部门归属保持原事实
- **WHEN** 团队负责人关联多个部门
- **THEN** 将这些部门关系作为该负责人的事实提供给调用方，不自行写入或挑选团队部门字段

### Requirement: 团队集合读取与团队数计数
团队模块 SHALL 为管理端首页「团队数」提供真实计数，并 SHALL 提供分页的团队集合读取，作为该指标的真实来源：计数 SHALL 只计未逻辑删除的团队记录，SHALL NOT 使用估算、缓存快照，也 SHALL NOT 另建统计表把计数责任移出本表。团队数与部门数 SHALL 彼此独立，团队 SHALL NOT 因没有可推导的部门归属而被计数排除或被集合读取过滤掉。

集合读取 SHALL 按 `standard--api-read-pattern` 返回识别与选择所需的摘要（团队标识、名称与负责人），支持按名称过滤，并按稳定键排序；空结果 SHALL 是成功的空集合。读取权限按本规格引用的团队查看配置判定，计数与集合 SHALL NOT 绕过该查看范围，也 SHALL NOT 以部门归属或「本级」范围作为附加前提。

#### Scenario: 无部门归属不影响团队数与读取
- **WHEN** 一个团队没有可推导的部门归属
- **THEN** 该团队仍计入团队数并出现在集合读取中，不被隐藏或排除

#### Scenario: 逻辑删除不计
- **WHEN** 一个团队被逻辑删除
- **THEN** 团队数不含该记录

#### Scenario: 集合分页稳定
- **WHEN** 连续两次读取同一批团队
- **THEN** 顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`

### Requirement: 团队业务异常按统一错误族映射
团队模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权团队。本表未定义状态机或团队名唯一键，SHALL NOT 把重复团队名机械映射为 `STATE_CONFLICT`；缺少部门归属 SHALL NOT 被映射为任何失败。

#### Scenario: 团队失败按操作条件映射
- **WHEN** 团队操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 团队名缺失或非法、负责人标识缺失 | 指明失败字段，不写入，已有团队记录不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的团队；创建或修改时指定的负责人用户不存在 | 拒绝写入且不生成孤立团队；不暴露内部细节 |
| `FORBIDDEN` | 403 | 员工请求创建团队或任命负责人；团队长对非本人负责的团队按资源本身关联人准则被拦截 | 判据是负责人事实，不引入部门归属或「本级」范围，文案不枚举无权团队 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 创建拦截只判负责人事实
- **WHEN** 员工请求创建一个团队
- **THEN** 返回 `FORBIDDEN`，判据是 `team` 资源的拦截准则与负责人事实，而不是部门归属范围

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 创建或修改团队时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该团队，已有团队记录不被修改

#### Scenario: 缺部门归属不产生失败
- **WHEN** 一名部门老总创建一个没有部门归属的团队
- **THEN** 创建成功，不返回 `STATE_CONFLICT`、`FORBIDDEN` 或前提不满足

## 边界与依赖

团队成员见 `backend--user-team`，负责人自身的部门关系见 `backend--user-department`，树形呈现仍见 `frontend--admin-organization`。团队权限使用 `backend--role-permission` 的权威团队列，不扩大任何职位的放行准则，也不改动部门的创建边界。本轮已决：团队不绑定部门，创建与任命不再要求「先加入本部门」，用户—部门关系与用户—团队关系相互独立、均为多对多。本表遵循 `standard--backend-data-model-common` 的全局实体逻辑删除要求。团队集合读取与团队数计数作为管理端首页「团队数」的真实来源，被 `frontend--admin-home` 引用；聚合与分页判据引用 `standard--api-read-pattern` 与 `standard--backend-data-access`，不在团队表另建统计表。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 团队 | Epic | [71163524 团队业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163524) | 团队记录标识名称与负责人、团队与部门之间没有硬关联、部门负责人创建团队并任命负责人、团队组织操作按团队权限判定、团队模块提供组织关系事实（团队 段） |
| 团队 | Feature | [71163527 团队实体与归属事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163527) | 团队记录标识名称与负责人、团队与部门之间没有硬关联、团队模块提供组织关系事实 |
| 团队 | Story | [71163530 团队记录的标识、名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163530) | 团队记录标识名称与负责人 |
| 团队 | Story | [71163533 团队不持部门字段且不绑定部门归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163533) | 团队与部门之间没有硬关联 |
| 团队 | Story | [71163536 对外提供负责人与组织关系事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163536) | 团队模块提供组织关系事实 |
| 团队 | Feature | [71163537 本级创建与任命](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163537) | 部门负责人创建团队并任命负责人、团队组织操作按团队权限判定 |
| 团队 | Story | [71163540 部门负责人创建团队并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163540) | 部门负责人创建团队并任命负责人、团队组织操作按团队权限判定 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 团队集合读取与团队数计数、团队业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 团队业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 团队业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 团队集合读取与团队数计数 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 团队集合读取与团队数计数 |
