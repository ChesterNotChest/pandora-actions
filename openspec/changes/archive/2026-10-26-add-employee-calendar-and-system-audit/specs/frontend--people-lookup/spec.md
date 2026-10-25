## MODIFIED Requirements

### Requirement: 共享人员层级查找
前端 SHALL 提供可复用的只读人员查找组件，部门、团队、人员逐级进入与返回。部门 SHALL 提供全部人员入口，根层 SHALL 提供其他人员，覆盖管理员、创始人及无部门在职人员。多人多组织按真实关系展示，同一列表按人员 id 去重。组件 SHALL 增加可选的 `onPersonTap` 回调：未提供时人员行保持无点击动作；提供时只有人员行调用回调并传入最小 `LookupPerson`，不返回选中结果，不提交、不改变目录层级，分组行的逐级导航不变。`PeopleLookupScope.allowedPersonIds` SHALL NOT 被解释为授权或选人结果。

#### Scenario: 部门直属成员
- **WHEN** 人员属于部门但未加入团队
- **THEN** 通过部门全部人员仍可找到，不因没有团队而遗漏

#### Scenario: 其他人员
- **WHEN** 用户进入根层其他人员
- **THEN** 管理员、创始人及无有效部门的在职人员可出现；部门关系读取失败不冒充无部门或空列表

#### Scenario: 多组织与同页去重
- **WHEN** 同一人员出现在多个组织或同一列表返回重复人员 id
- **THEN** 保留真实归属信息，同一列表只显示一条人员行，不复制或伪造唯一归属

#### Scenario: 未提供人员点击回调
- **WHEN** 调用方没有注入 `onPersonTap`
- **THEN** 人员行没有 `onTap`、选中态或占位提示，部门与团队行仍可逐级进入和返回

#### Scenario: 提供人员点击回调
- **WHEN** 调用方注入 `onPersonTap` 并点击某人员行
- **THEN** 只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更，人员查找状态留在原层级

#### Scenario: 回调不是授权范围
- **WHEN** 调用方同时注入 `PeopleLookupScope.allowedPersonIds`
- **THEN** 它只过滤可见候选，不向回调或目标业务传递授权结论；目标数据仍由服务端授权决定
