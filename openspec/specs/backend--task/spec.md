# backend--task Specification

## Purpose

任务表的字段、四状态及上级审核合同：创建按起始层进入待审核或进行中，严格较高职位审核接受或驳回，创建者仅终止进行中任务；保留来源派生、优先级和时间约束，进度与完成率口径仍待确认。

## Scope

- 规格类型：单表。
- 对应对象：任务。
- 实现状态：本次仅对齐规格，未实施业务代码或数据库。

## Requirements

### Requirement: 任务以总体为单位持久化
系统 SHALL 持久化任务，一条任务 SHALL 记录其名称、来源、优先级、创建者、开始时间、结束时间、**完成时间**与状态。

#### Scenario: 一条任务的完整记录
- **WHEN** 一项任务被创建
- **THEN** 其名称、来源、优先级、创建者、开始时间、结束时间与状态均被记录

#### Scenario: 完成时间
- **WHEN** 一项进行中的任务被创建者终止（标记完成）
- **THEN** 其完成时间被记录为该任务从进行中转为「已关闭」的时刻，审核驳回只记录为已驳回，不记录完成时间

### Requirement: 任务的三组取值集合
任务 SHALL 具有三组受限取值：来源 SHALL 为「公司」或「个人」；优先级 SHALL 为「高」或「低」；状态 SHALL 为「待审核」、「已驳回」、「进行中」或「已关闭」。状态转换 SHALL 引用 `backend--task`，审核驳回 SHALL 记录为已驳回，SHALL NOT 记录为已关闭。

#### Scenario: 取值不越界
- **WHEN** 写入一项任务的优先级或状态
- **THEN** 取值落在上述集合内，其它取值被拒绝

### Requirement: 来源不是任务的存储列
「来源」SHALL 由「创建者是谁」与「当前用户是谁」两个事实算出，SHALL NOT 作为任务的固有属性存储。

同一项由上级创建并派发的任务，对下级算「公司」、对上级本人算「个人」—— 这是需求方确认的预期行为，也是「来源不能是存储列」的直接证据：一列数据无法同时是这两个值。

> 需求材料把「来源」列为任务表的一个字段。本条是对该字段的**再解释**：它描述的是一个判定，不是一个持久化属性。表结构上不设该列。

#### Scenario: 同一条任务两个来源
- **WHEN** 同一项上级创建并派发的任务分别对上级与下级求其来源
- **THEN** 对下级的值为公司，对上级本人的值为个人

### Requirement: 进度不由任务承载
任务 SHALL NOT 持久化「进度」字段。

#### Scenario: 任务无进度存储列
- **WHEN** 检查任务的持久化字段
- **THEN** 其中没有进度字段

### Requirement: 任务的来源是相对当前用户的判定
任务的来源 SHALL 取值「公司」或「个人」，其含义是**该任务相对于某个用户**属于公司任务还是个人任务：

- 他人派发给该用户的 → 「公司」
- 该用户自己创建的 → 「个人」

来源 SHALL NOT 被理解为任务的固有属性。同一条任务对不同的人可以是不同的来源 —— 上级派发给下级的任务，对下级是「公司」，对上级自己则是「个人」（因为创建者是他本人），后者是需求方明确确认的预期行为。

> 需求材料把「来源」列为任务表的一个字段。按上述语义，它不是一个存储列，而是由「创建者是谁」与「当前用户是谁」两个事实算出来的判定。数据模型上的处理见 `backend--data-model-common`。

#### Scenario: 对下级是公司任务
- **WHEN** 一名下级查看上级派发给自己的任务
- **THEN** 该任务对其来源为公司

#### Scenario: 对上级本人是个人任务
- **WHEN** 一名上级查看自己创建并派发出去的任务
- **THEN** 该任务对其来源为个人

### Requirement: 任务具有优先级
任务 SHALL 具有优先级，取值 SHALL 为「高」或「低」。这是任务上唯一一处「优先级」的含义。

#### Scenario: 优先级取值
- **WHEN** 创建或查看一个任务
- **THEN** 其优先级为高或低其中之一

### Requirement: 任务状态
任务 SHALL 具有状态，取值 SHALL 为「待审核」、「已驳回」、「进行中」或「已关闭」。需要审核的创建 SHALL 进入待审核，无需审核的创建 SHALL 按既有审核起始层配置进入进行中。状态转换 SHALL 遵循下表，一般编辑 SHALL NOT 直接改写状态：

| 当前状态 | 动作 | 操作者约束 | 目标状态 |
|---|---|---|---|
| 创建 | 创建需要审核的任务 | 具备创建权限的公司成员 | 待审核 |
| 创建 | 创建无需审核的任务 | 按审核起始层配置免审核的公司成员 | 进行中 |
| 待审核 | 接受 | 严格高于创建者职位的上级 | 进行中 |
| 待审核 | 驳回 | 严格高于创建者职位的上级 | 已驳回 |
| 进行中 | 终止（既有标记完成动作） | 任务创建者 | 已关闭 |

已驳回与已关闭 SHALL 保持不同语义；当前状态机不提供从这两个状态再次审核或终止的转换。驳回后是否允许再次提交见 QUESTIONS.md Q-62。

#### Scenario: 状态取值
- **WHEN** 查看任一任务
- **THEN** 其状态属于上述四种，不将待审核伪装为进行中，也不将已驳回伪装为已关闭

#### Scenario: 待审核不能直接完成
- **WHEN** 创建者尝试将待审核任务标记完成
- **THEN** 拒绝该状态转换，审核动作仍须由有资格的上级执行

### Requirement: 创建者终止进行中的任务
任务的创建者 SHALL 能够终止进行中的任务，沿用既有标记完成动作，使其转为已关闭并记录完成时间。待审核、已驳回或已关闭的任务 SHALL NOT 通过此动作进入新的完成状态；上级驳回属于审核动作，SHALL NOT 被当作任务完成。

#### Scenario: 创建者标记完成
- **WHEN** 进行中任务的创建者执行终止（标记完成）
- **THEN** 状态转为已关闭并记录完成时间

#### Scenario: 非创建者不能标记完成
- **WHEN** 一名用户不是任务创建者且请求标记完成
- **THEN** 该用户无法执行标记完成，不因此禁止其有资格时审核待审核任务

#### Scenario: 已驳回任务不能被终止为已关闭
- **WHEN** 创建者尝试终止已驳回任务
- **THEN** 拒绝转换，保持已驳回，不记录完成时间

### Requirement: 完成率分子仅统计已关闭任务
任务完成率的分子 SHALL 仅计入由进行中终止为已关闭的任务，SHALL NOT 将待审核、已驳回或进行中任务计为完成。统计分母及日期窗口见 QUESTIONS.md Q-64，未决前 SHALL NOT 自行选择新的口径。

#### Scenario: 审核驳回不增加完成任务数
- **WHEN** 上级驳回一项待审核任务
- **THEN** 该任务状态为已驳回，不增加完成率分子

### Requirement: 任务具有起止时间
任务 SHALL 具有开始时间与结束时间（截止时间）。

#### Scenario: 起止时间
- **WHEN** 查看任一任务
- **THEN** 可见其开始时间与结束时间

### Requirement: 公司成员均可创建任务
任一公司成员 SHALL 能够创建任务，SHALL NOT 因职位高低而被排除。创建成功 SHALL NOT 等同于审核通过；默认所有拥有上级的职位创建任务都须上级审核。审核范围 SHALL 采用本规格的起始层配置，资格 SHALL 引用 `backend--role-permission`。

#### Scenario: 普通员工创建任务
- **WHEN** 职位为员工的用户创建任务
- **THEN** 系统接受并保存为待审核，关联用户可以按查看权限看到真实状态

#### Scenario: 最高层创建任务
- **WHEN** 职位为管理员或创始人的用户创建任务
- **THEN** 因其没有更高职位，任务进入进行中

### Requirement: 上级可向下级无条件派发任务
用户的上级 SHALL 能够向其下级派发任务，且该派发 SHALL NOT 需要下级确认。任务创建者本人需要上级审核时 SHALL 仍保持待审核，向下级派发 SHALL NOT 自动免除创建者的审核义务。来源仍由创建者与查看者关系决定。

#### Scenario: 上级派发
- **WHEN** 上级向下级派发任务
- **THEN** 保存下级关联且不需要下级确认，任务是否待审核按创建者职位配置判定

#### Scenario: 派发产生的任务对下级是公司任务
- **WHEN** 上级向下级派发一项任务
- **THEN** 该任务对下级而言来源为公司

#### Scenario: 本人创建的任务对本人是个人任务
- **WHEN** 用户创建一项仅供自己的任务
- **THEN** 该任务对创建者本人而言来源为个人；需要上级审核时仍进入待审核

### Requirement: 审核范围按职位起始层配置
任务创建审核 SHALL 以一个集中配置的起始职位层级确定范围，默认从部门老总开始，包含团队长和员工；管理员与创始人没有更高职位，SHALL 不要求审核。改变起始层 SHALL 影响后续创建的任务，不改写已有任务状态。该配置 SHALL NOT 用部门成员关系或前端隐藏按钮替代服务端判定。

#### Scenario: 默认全部有上级职位需要审核
- **WHEN** 部门老总、团队长或员工分别创建任务
- **THEN** 三者的任务都进入待审核

#### Scenario: 调整从团队长开始审核
- **WHEN** 配置起始层调整为团队长后，部门老总和员工分别新建任务
- **THEN** 老总任务直接进行中，员工任务待审核，原有任务状态不被自动改变

### Requirement: 上级审核是有状态约束的独立动作
审核 SHALL 只作用于待审核任务，并按 `backend--role-permission` 比较操作者和创建者的职位。接受 SHALL 转为进行中，驳回 SHALL 转为已驳回；驳回 SHALL NOT 填写表示实际完成的完成时间。一般编辑 SHALL NOT 直接改写审核状态或绕过审核。多个审核请求 SHALL 对同一待审核状态执行原子转换，已离开待审核后 SHALL NOT 再被审核改变。

#### Scenario: 上级通过
- **WHEN** 有审核资格的上级接受待审核任务
- **THEN** 任务原子转为进行中，已有任务—用户关系保持不变

#### Scenario: 上级驳回
- **WHEN** 有审核资格的上级驳回待审核任务
- **THEN** 任务原子转为已驳回，原文及关联保留，不把驳回记录为完成

#### Scenario: 并发通过与驳回
- **WHEN** 两名上级同时审核同一待审核任务
- **THEN** 仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定

#### Scenario: 一般编辑不能代替审核
- **WHEN** 创建者通过一般编辑请求将待审核任务设为进行中
- **THEN** 拒绝该状态变更，不以创建者编辑权限绕过上级审核

### Requirement: 任务进度展示口径待定
任务 SHALL 保留进度展示位置，但计算口径仍待 QUESTIONS.md Q-61 确认。未确认时 SHALL 标明“统计口径待定”，不输出零值、虚构百分比、日志数量或其他未经确认的公式；SHALL NOT 新增任务进度存储列。

#### Scenario: 进度口径未确认
- **WHEN** 任务详情展示进度区域且尚无已确认算法
- **THEN** 显示口径待定状态，不生成进度数值

## Related Specifications

- [关联用户](../backend--task-user/spec.md)
- [权限与审核资格](../backend--role-permission/spec.md)
- [全局数据约定](../backend--data-model-common/spec.md)

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、进度不由任务承载、任务的来源是相对当前用户的判定、任务具有优先级、任务状态、创建者终止进行中的任务、完成率分子仅统计已关闭任务、任务具有起止时间、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作、任务进度展示口径待定 |
| 任务 | Feature | [71163454 任务记录与受限取值](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163454) | 任务以总体为单位持久化、任务的三组取值集合、来源不是任务的存储列、任务的来源是相对当前用户的判定、任务具有优先级、任务具有起止时间 |
| 任务 | Story | [71163456 任务完整记录与起止时间](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163456) | 任务以总体为单位持久化、任务具有起止时间 |
| 任务 | Story | [71163460 任务三组受限取值](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163460) | 任务的三组取值集合、任务具有优先级 |
| 任务 | Story | [71163464 来源由创建者与当前用户判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163464) | 来源不是任务的存储列、任务的来源是相对当前用户的判定 |
| 任务 | Feature | [71163468 创建与审核状态机](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163468) | 任务状态、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按职位起始层配置、上级审核是有状态约束的独立动作 |
| 任务 | Story | [71163473 公司成员创建与向下级派发任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163473) | 公司成员均可创建任务、上级可向下级无条件派发任务 |
| 任务 | Story | [71163477 审核起始层集中配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163477) | 审核范围按职位起始层配置 |
| 任务 | Story | [71163481 任务状态与上级审核独立动作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163481) | 任务状态、上级审核是有状态约束的独立动作 |
| 任务 | Feature | [71163485 终止与完成率](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163485) | 创建者终止进行中的任务、完成率分子仅统计已关闭任务 |
| 任务 | Story | [71163489 创建者终止进行中的任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163489) | 创建者终止进行中的任务 |
| 任务 | Story | [71163493 完成率分子仅计已关闭任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163493) | 完成率分子仅统计已关闭任务 |
| 任务 | Feature | [71163497 进度不落列与口径待定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163497) | 进度不由任务承载、任务进度展示口径待定 |
| 任务 | Story | [71163501 任务不持久化进度且展示口径待定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163501) | 进度不由任务承载、任务进度展示口径待定 |
