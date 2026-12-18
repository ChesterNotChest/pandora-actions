# standard--scope-boundaries Specification

## Purpose
系统做什么、不做什么：以汇总展示既有信息为主、只服务内部人员、提供任务上级审核、不做通用流程执行与地图，排期只呈现；并定下单公司前提下预留多公司余地、权限按职位角色判定这两条边界。

## Requirements

### Requirement: 以信息汇总展示为主职责
系统 SHALL 以汇总并展示既有信息为主要职责，SHALL NOT 要求用户先完成录入才能获得有效信息。

#### Scenario: 主页呈现聚合信息
- **WHEN** 用户进入主页
- **THEN** 页面呈现的是由既有任务与日志汇总而来的信息，页面可提供既有私有每日事项的新增入口，不要求用户先录入才展示聚合信息

#### Scenario: 无数据时不阻塞
- **WHEN** 用户进入主页且系统中尚无该用户相关数据
- **THEN** 系统呈现空态，而不是强制引导用户先录入

### Requirement: 服务对象为内部人员
系统 SHALL 只面向组织内部人员提供服务，SHALL NOT 提供面向组织外部人员的自助注册、订购或试用入口。

#### Scenario: 不存在对外自助入口
- **WHEN** 检查系统全部可达的公开入口
- **THEN** 不存在面向组织外部人员的注册、订购或试用流程

#### Scenario: 账号由内部建立
- **WHEN** 需要为某人开通账号
- **THEN** 该账号由具备管理权限的内部人员建立，而非本人自助注册

### Requirement: AI 分析属于核心链路
系统 SHALL 提供基于用户日志内容的 AI 分析能力，并 SHALL 产出供用户阅读的分析结果。

AI 分析 SHALL 属于**核心链路**：外部分析服务不可用时，系统 SHALL NOT 被要求降级运行 —— 允许直接失败。

#### Scenario: 由日志产生分析结果
- **WHEN** 用户已存在日志数据并触发分析
- **THEN** 系统产出与该用户日志内容相关的分析结果

#### Scenario: 分析服务不可用
- **WHEN** 外部分析服务不可用
- **THEN** 系统可以失败，不要求提供降级路径或替代结果

### Requirement: 只做任务的呈现与操作，不含流程执行
系统对任务与日志 SHALL 提供操作与展示，并 SHALL 支持任务创建后的上级审核。系统 SHALL NOT 扩展为通用审批流转或签核平台；审核限于任务的待审核接受/驳回与待验收接受/驳回，不新增多级审批链或其他对象的流程执行。

#### Scenario: 任务上级审核
- **WHEN** 需要上级审核的用户创建任务
- **THEN** 任务进入待审核并允许有资格的上级接受或驳回

#### Scenario: 审核不变成通用工作流
- **WHEN** 检查任务审核能力
- **THEN** 只包含该任务的上级审核与验收，不包含通用流程编排或逐级签核

### Requirement: 排期只做呈现
系统 SHALL 提供以日期为维度组织任务的排期视图。排期 SHALL 只做呈现：系统 SHALL NOT 允许在排期中直接改动排期本身（改期、调整、取消），对任务的改动 SHALL 发生在任务上。

#### Scenario: 按日期查看任务
- **WHEN** 用户打开视图页面
- **THEN** 系统以日期为维度组织并展示任务

#### Scenario: 排期中不能直接改期
- **WHEN** 用户尝试在排期视图中直接改动时间或排期
- **THEN** 系统不提供该能力；改动需在任务本身进行

### Requirement: 不提供地点与地图能力
系统 SHALL NOT 提供地理位置、地图渲染或基于位置的导航能力。

#### Scenario: 不存在地图与定位
- **WHEN** 检查系统全部页面的功能清单
- **THEN** 不存在地图渲染、坐标展示、定位或路径导航功能

#### Scenario: 名称含「地图」的分析页面不属于本条的禁止范围
- **WHEN** 检查名为「AI 地图」或「数据地图」的页面
- **THEN** 其职责是日志数据的分析呈现，不含地理坐标或地图渲染，故不违反本要求

### Requirement: 只服务单个公司，但预留多公司的余地
系统 SHALL 只服务于单个公司。当前版本 SHALL NOT 启用跨公司或多租户的数据隔离，SHALL NOT 提供公司或租户的切换入口。

但数据模型与接口 SHALL **预留**将来支持多公司的余地。预留的含义是请求上下文与数据访问边界不写死不可扩展的单公司假设；当前 SHALL NOT 预先增加恒定租户列或对外暴露租户参数。

> 这与本 capability 初稿相反。初稿写的是「SHALL NOT 实现跨公司或多租户的数据隔离机制」并据此要求数据模型不含租户维度 —— 需求方明确要求保留余地，故改为预留。当前选择架构扩展点而非物理租户列；真正启用多公司时再以显式变更增加租户标识、约束和隔离规则。

#### Scenario: 当前不提供公司切换
- **WHEN** 用户登录后查看任何界面
- **THEN** 不存在公司或租户的切换入口

#### Scenario: 数据模型留有位置
- **WHEN** 审查数据模型与接口
- **THEN** 请求上下文与数据访问边界可扩展租户事实，当前不增加租户列、租户参数或切换入口

### Requirement: 基于角色的权限管理
系统 SHALL 依据用户的职位角色判定其对资源的操作权限。

#### Scenario: 权限按角色判定
- **WHEN** 用户请求访问或修改某一资源
- **THEN** 系统依据该用户的职位角色决定放行或拦截，而不是仅依据是否已登录

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | AI 分析属于核心链路、不提供地点与地图能力、以信息汇总展示为主职责、只做任务的呈现与操作，不含流程执行、只服务单个公司，但预留多公司的余地、基于角色的权限管理、排期只做呈现、服务对象为内部人员 |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Story | [71163335 单公司前提与多公司预留](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163335) | 只服务单个公司，但预留多公司的余地 |
| 公共能力 | Feature | [71163338 系统范围与能力边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163338) | AI 分析属于核心链路、不提供地点与地图能力、以信息汇总展示为主职责、只做任务的呈现与操作，不含流程执行、基于角色的权限管理、排期只做呈现、服务对象为内部人员 |
| 公共能力 | Story | [71163341 汇总展示为主且只服务内部人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163341) | 以信息汇总展示为主职责、服务对象为内部人员 |
| 公共能力 | Story | [71163344 明确 AI 核心链路及失败边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163344) | AI 分析属于核心链路 |
| 公共能力 | Story | [71163347 任务审核在范围内、排期只做呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163347) | 只做任务的呈现与操作，不含流程执行、排期只做呈现 |
| 公共能力 | Story | [71163350 不提供地点与地图能力](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163350) | 不提供地点与地图能力 |
| 公共能力 | Story | [71163353 权限按职位角色判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163353) | 基于角色的权限管理 |
