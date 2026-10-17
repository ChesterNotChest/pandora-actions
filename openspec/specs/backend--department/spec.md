# backend--department Specification

## Purpose

定义部门这一张实体表的标识、名称和负责人，以及创始人建立部门并任命负责人的行为。部门成员归属交由独立用户—部门关系表表达，部门访问规则引用职位—权限实体配置，以负责人作为部门修改的直接关联事实。部门包含团队，部门老总直接维护本部门下属团队及负责人，团队成员关系由团队长维护。

## Requirements

### Requirement: 部门记录标识名称与负责人
系统 SHALL 持久化部门，每条部门记录 SHALL 包含部门 id、部门名与部门负责人 id。部门负责人 id SHALL 对应一名用户。

#### Scenario: 部门有负责人
- **WHEN** 一个部门被创立
- **THEN** 该部门记录中包含其标识、名称与负责人

#### Scenario: 负责人引用有效用户
- **WHEN** 创建或修改部门时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有部门记录不被修改

### Requirement: 创始人创立部门并任命负责人
创始人 SHALL 能创立部门并任命部门负责人；部门操作的访问判定 SHALL 引用 `backend--role-permission` 中的部门配置。

#### Scenario: 创始人创立部门
- **WHEN** 创始人创立一个部门并任命该部门负责人
- **THEN** 该部门存在，且被任命者成为该部门负责人

### Requirement: 部门老总只能修改自己负责的部门
部门创建 SHALL 由管理员或创始人执行，部门老总 SHALL NOT 创建部门。部门老总 SHALL 能修改自己负责的部门，其 `crt:edit:dept` SHALL 按部门负责人 id 判定，不要求部门具有创建者字段。将部门「增改」合为 `edit` 的配置 SHALL NOT 取消创建与修改的操作边界。

#### Scenario: 上级委派
- **WHEN** 部门老总尝试创建部门
- **THEN** 系统拦截，部门须由管理员或创始人建立并委派负责人

#### Scenario: 老总修改本部门
- **WHEN** 部门老总修改自己负责的部门
- **THEN** 系统放行修改

#### Scenario: 老总修改其他部门
- **WHEN** 部门老总尝试修改其他负责人所负责的部门
- **THEN** 系统拦截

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
部门模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权部门。本表未定义状态机或部门名唯一键，SHALL NOT 把重复部门名机械映射为 `STATE_CONFLICT`。

#### Scenario: 部门失败按操作条件映射
- **WHEN** 部门操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 部门名缺失或非法、负责人标识缺失 | 指明失败字段，不写入，已有部门记录不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的部门；创建或修改时指定的负责人用户不存在 | 拒绝写入且不生成孤立部门；不暴露内部细节 |
| `FORBIDDEN` | 403 | 部门老总请求创建部门；部门老总修改非本人负责的部门；无部门增改权限的请求 | 判据是负责人事实，文案不枚举无权部门（与 `NOT_FOUND` 相区分） |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 创建被拦截与不存在相区分
- **WHEN** 分别读取一个不存在的部门与请求创建一个部门（操作者为部门老总）
- **THEN** 前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 创建或修改部门时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该部门，已有部门记录不被修改

#### Scenario: 持久化失败不改记录
- **WHEN** 部门修改在提交阶段失败
- **THEN** 返回 `INTERNAL_ERROR` 且不含堆栈，名称与负责人保持原值

## 边界与依赖

成员归属见 `backend--user-department`，团队见 `backend--team`，组织树呈现仍见 `frontend--admin-organization`。部门通过团队所属部门关联包含团队，不在部门表另存重复团队列表。部门老总只直接维护本人负责部门下的团队及负责人，不直接维护普通团队成员关系。团队不得改属其他部门；部门删除时下属团队一并逻辑删除，保留记录及关系，不扩大为删除用户或业务数据。本表遵循 `standard--backend-data-model-common` 的全局逻辑删除要求。权限配置见 `backend--role-permission`，不增加创建者列；部门创建仍限管理员或创始人，不因团队操作按权限矩阵放行而放宽。部门集合读取与部门数计数作为管理端首页「部门数」的真实来源，被 `frontend--admin-home` 引用；聚合与分页判据引用 `standard--api-read-pattern` 与 `standard--backend-data-access`，不在部门表另建统计表。

## CodeArts 关联

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 部门 | Epic | [71163523 部门管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 部门记录标识名称与负责人、创始人创立部门并任命负责人、部门老总只能修改自己负责的部门、部门删除时一并删除下属团队（部门 段） |
| 部门 | Feature | [71163526 部门记录与负责人事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163526) | 部门记录标识名称与负责人 |
| 部门 | Story | [71163529 部门记录标识名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163529) | 部门记录标识名称与负责人 |
| 部门 | Feature | [71163532 创立、任命与操作边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163532) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门、部门删除时一并删除下属团队 |
| 部门 | Story | [71163535 管理员或创始人创立部门并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163535) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门、部门删除时一并删除下属团队 |
| 部门 | Story | [71163539 部门老总仅修改自己负责的部门](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163539) | 部门老总只能修改自己负责的部门 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 部门集合读取与部门数计数、部门业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 部门业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 部门业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 部门集合读取与部门数计数 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 部门集合读取与部门数计数 |
