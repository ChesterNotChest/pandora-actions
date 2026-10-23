## REMOVED Requirements

### Requirement: 首页顶部无完整页眉与紧凑新建入口

**Reason**: 首页不再提供新建任务入口，原要求的三条场景都以「顶部操作区是否有新建动作」为对象，继续保留会与新行为矛盾。

**Migration**: 见本变更新增的「首页顶部无完整页眉且不提供新建入口」。新建入口只保留在日历页眉。

## ADDED Requirements

### Requirement: 首页顶部无完整页眉且不提供新建入口

首页顶部 SHALL NOT 使用完整页眉，SHALL 保留 24px 紧凑留白使四区起点与其他页一致。

首页 SHALL NOT 提供新建任务入口：SHALL NOT 渲染圆形加号、SHALL NOT 提供其命中区。外壳注入的新建动作在首页 SHALL NOT 被渲染或触发。

新建任务入口只保留在日历页眉，首页与日历页 SHALL NOT 出现两个入口。

#### Scenario: 首页不出现加号
- **WHEN** 打开首页
- **THEN** 顶部只有 24px 留白，没有圆形加号，也没有「新建任务」语义提示

#### Scenario: 外壳注入动作也不渲染
- **WHEN** 外壳向首页注入 `openTaskCreate`
- **THEN** 首页仍不渲染该入口，点击顶部留白不触发任何新建动作

#### Scenario: 四区起点不变
- **WHEN** 首页渲染完成
- **THEN** 四宫格顶部紧接 24px 留白，与撤销入口前的布局一致；安全区仍完整保留且不挤压四区
