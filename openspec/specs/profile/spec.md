# profile Specification

## Purpose
员工端的「我的」页面：陈列个人信息与职称并提供修改入口，以及活跃度热力图与工作量展示；统计口径待定，数值须随当前数据变化。

## Requirements

### Requirement: 陈列个人信息
「我的」页面 SHALL 陈列当前用户的头像、标识信息与**职称**。

#### Scenario: 进入我的
- **WHEN** 用户从底部导航进入「我的」
- **THEN** 页面呈现该用户的头像、标识信息与职称

### Requirement: 修改个人信息
「我的」页面 SHALL 提供修改个人信息的入口。

#### Scenario: 修改入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在可进入个人信息修改的入口

### Requirement: 展示活跃度与工作量
「我的」页面 SHALL 保留活跃度贡献热力图与工作量展示。两项统计的计算口径 SHALL 以 QUESTIONS.md Q-60 的后续答复为准，SHALL NOT 自行采用未确认的计算公式或以虚构数值填充。

#### Scenario: 展示保留
- **WHEN** 审查「我的」页面设计
- **THEN** 仍有活跃度贡献热力图与工作量展示位置，计算口径等待 Q-60 答复

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 统计数据更新
- **WHEN** 按最终确认的统计口径计算所需的数据发生变化后回到「我的」
- **THEN** 展示数值与当前数据一致
