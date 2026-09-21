## ADDED Requirements

### Requirement: 陈列个人信息
「我的」页面 SHALL 陈列当前用户的头像与标识信息。

#### Scenario: 进入我的
- **WHEN** 用户从底部导航进入「我的」
- **THEN** 页面呈现该用户的头像与标识信息

### Requirement: 修改个人信息
「我的」页面 SHALL 提供修改个人信息的入口。

#### Scenario: 修改入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在可进入个人信息修改的入口

### Requirement: 个人数据统计
「我的」页面 SHALL 呈现当前用户的统计数据，其中 SHALL 至少包含已完成待办的数量、以及当日已完成待办数占当日待办总数的比例。

#### Scenario: 统计口径
- **WHEN** 用户进入「我的」
- **THEN** 页面呈现已完成待办数与「当日已完成 / 当日总数」两项统计

### Requirement: 统计随数据变化
个人统计 SHALL 反映当前数据，SHALL NOT 呈现过期数值。

#### Scenario: 完成一项待办后的统计
- **WHEN** 用户完成一项待办后回到「我的」
- **THEN** 统计数值已包含该项，与当前数据一致
