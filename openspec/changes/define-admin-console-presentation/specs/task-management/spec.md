## ADDED Requirements

### Requirement: 公司成员均可创建任务

任一公司成员 SHALL 能够创建任务，SHALL NOT 因职位高低而被排除。

#### Scenario: 普通员工创建任务
- **WHEN** 职位为员工的用户创建任务
- **THEN** 系统接受该任务

### Requirement: 上级可向下级无条件派发任务

用户的上级 SHALL 能够向其下级派发任务，且该派发 SHALL NOT 需要下级确认。

#### Scenario: 上级派发
- **WHEN** 上级向下级派发一项任务
- **THEN** 该任务直接归属该下级，无需其确认

#### Scenario: 派发产生的任务来源为公司
- **WHEN** 上级向下级派发一项任务
- **THEN** 该任务的来源为公司

#### Scenario: 本人创建的任务来源为个人
- **WHEN** 用户创建一项仅供自己的任务
- **THEN** 该任务的来源为个人
