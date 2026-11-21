# Spec Delta

## MODIFIED Requirements

### Requirement: 共享人员层级查找
前端 SHALL 提供可复用的只读人员查找组件，部门、团队、人员逐级进入与返回。当前组织归属 MUST 只来自用户列表/详情中的单值 `departmentId/teamId` 与部门/团队实体；目标客户端 MUST NOT 调用 `GET/POST/DELETE /api/user-departments`、`GET/POST/DELETE /api/teams/{teamId}/members` 或 `GET /api/users/{userId}/teams`，也不得把历史多归属当作当前多组织。部门 SHALL 提供全部人员入口，根层 SHALL 提供其他人员，覆盖管理员、创始人、部门直属人员、候选池在职普通人员及其他无部门在职人员。同一列表按人员 id 去重，不同节点只显示其真实当前归属，不复制或伪造唯一归属。组件 SHALL 保留可选 `onPersonTap`、只读浏览、业务范围注入与不提交语义；浏览和选择 MUST NOT 授权任务编辑或审核。

#### Scenario: 部门直属成员
- **WHEN** 人员当前属于部门但未加入团队
- **THEN** 通过部门全部人员仍可找到，不因没有团队而遗漏，也不伪造团队路径

#### Scenario: 其他人员
- **WHEN** 用户进入根层其他人员
- **THEN** 管理员、创始人及无当前有效部门的在职人员可出现；候选池普通人员只按顶层直属展示，用户列表读取失败不冒充无部门或空列表

#### Scenario: 多组织与同页去重
- **WHEN** 同一人员存在历史多组织记录或同一列表返回重复人员 id
- **THEN** 只展示其当前单一部门/团队归属，同一列表只显示一条人员行；不读取旧关系行，也不伪造唯一归属

#### Scenario: 未提供人员点击回调
- **WHEN** 调用方没有注入 `onPersonTap`
- **THEN** 可查询人员行没有业务导航动作或选中态；无权人员无点击动作且不弹提示，部门与团队行仍可逐级进入和返回

#### Scenario: 提供人员点击回调
- **WHEN** 调用方注入 `onPersonTap` 并点击可查询人员行
- **THEN** 只调用一次回调并传入该人员的 `LookupPerson`，不弹出选择结果、不提交组织变更或任务负责人变更，人员查找状态留在原层级

#### Scenario: 回调不是授权范围
- **WHEN** 调用方同时注入 `PeopleLookupScope.allowedPersonIds`
- **THEN** 它只过滤可见候选，不向回调或目标业务传递授权结论；任务维护、审核和结果通知仍由服务端当前事实决定

#### Scenario: 不调用旧关系接口
- **WHEN** 检查人员查找的部门/团队/其他人员查询调用
- **THEN** 只使用用户列表单值标识与部门/团队列表，不调用旧关系或成员接口；旧接口 404 不被 fallback 或缓存掩盖

#### Scenario: 归档与失效组织
- **WHEN** 部门已归档、团队已停用或用户已离职
- **THEN** 该节点/人员不出现在当前有效组织结果；历史任务与审计不进入查找选择器
