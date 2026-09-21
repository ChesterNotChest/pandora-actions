## ADDED Requirements

### Requirement: 任务的可见属性
任务 SHALL 具有名称、进度、详情、关联人、截止时间、紧急程度。

#### Scenario: 查看一个任务
- **WHEN** 用户查看任一任务
- **THEN** 可见其名称、进度、详情、关联人、截止时间与紧急程度

### Requirement: 任务具有来源与优先级
任务 SHALL 具有来源，取值 SHALL 为「公司」或「个人」；任务 SHALL 具有优先级，取值 SHALL 为「高」或「低」。

#### Scenario: 来源取值
- **WHEN** 创建或查看一个任务
- **THEN** 其来源为公司或个人其中之一

#### Scenario: 优先级取值
- **WHEN** 创建或查看一个任务
- **THEN** 其优先级为高或低其中之一

### Requirement: 任务的关联人为多对多
任务与用户之间的关联 SHALL 为多对多：一个任务 SHALL 可关联多名用户，一名用户 SHALL 可关联多个任务。

#### Scenario: 一个任务多名关联人
- **WHEN** 为同一任务指定多名关联人
- **THEN** 系统接受该关联，且每名关联人都能在其任务列表中看到该任务

### Requirement: 创建者标记完成
任务的创建者 SHALL 能够将该任务标记为完成。

#### Scenario: 创建者标记完成
- **WHEN** 任务的创建者将该任务标记为完成
- **THEN** 该任务的状态变为已完成

#### Scenario: 非创建者不能标记完成
- **WHEN** 一名用户不是该任务的创建者
- **THEN** 该用户无法将该任务标记为完成

### Requirement: 任务状态
任务 SHALL 具有状态，取值 SHALL 为「进行中」或「已关闭」。

#### Scenario: 状态取值
- **WHEN** 查看任一任务
- **THEN** 其状态为进行中或已关闭其中之一

### Requirement: 任务具有起止时间
任务 SHALL 具有开始时间与结束时间（截止时间）。

#### Scenario: 起止时间
- **WHEN** 查看任一任务
- **THEN** 可见其开始时间与结束时间
