# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: 实体只做逻辑删除，`user_team` 关系行按窄接口物理删除`
- TO: `### Requirement: 实体与关系只做逻辑删除并保留历史`

## MODIFIED Requirements

### Requirement: 实体与关系只做逻辑删除并保留历史
对业务规格允许删除或停用的实体，数据表 SHALL 只允许逻辑删除（以 `DISABLED` 一类标记表达），SHALL NOT 做物理删除。`user_team`、`user_department` 历史关系行 SHALL 一律保留并置失效，SHALL NOT 提供物理删除窄接口；本次组织改造不恢复任何物理删除例外。数据访问层 SHALL NOT 提供按主键、批量或全表的物理删除能力。评论仍按 `backend--comment` 为不可删除记录；历史 disabled 仅作只读过滤。

#### Scenario: 删除即标记
- **WHEN** 按业务规格合法删除或停用任一实体或关系
- **THEN** 该记录被标记为已停用/失效，记录仍在存储中；部门归档同样不删除任务、团队或历史关系

#### Scenario: 数据访问层仅保留窄删除
- **WHEN** 检查数据访问层暴露的接口
- **THEN** 不存在针对实体表、用户—部门或用户—团队关系的物理删除方法；显式移除也只置失效

#### Scenario: 显式手动关系行物理移除
- **WHEN** 授权操作者显式手动移除一条有效的 `user_team` 或 `user_department` 成员关系
- **THEN** 关系行被置为失效并保留，用户与团队/部门实体保留；不存在物理移除路径

#### Scenario: 自动失效不是物理删除
- **WHEN** 离职、团队停用、部门归档或组织移动触发团队/部门关系自动失效
- **THEN** 关系行置为失效并保留，不调用物理删除窄接口

#### Scenario: 评论无逻辑删除回退
- **WHEN** 检查任务或日志评论的接口、客户端、服务、仓储和实体
- **THEN** 不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写的历史数据过滤标记
