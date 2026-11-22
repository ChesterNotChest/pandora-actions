# Design

## Decisions

### D6 单值归属、负责人槽与命令接口

- `app_user.department_id`、`team_id` 是当前归属唯一权威；目标 schema 不建 `user_department`/`user_team`。团队非空时部门必须等于团队部门；部门清空时团队必须清空。
- 一个用户至多一个部门、一个团队、一个负责人槽（部门或团队合计）。部门负责人合法状态：在职、`department_id=dept`、`team_id` 为空；团队负责人合法状态：在职、`team_id=team`、`department_id=team.department_id`。
- 归属命令（唯一写入口）：
  - `PUT /api/users/{userId}/department`，body `{departmentId}`：目标状态固定为“部门直属普通栈”：`department_id=目标部门`、`team_id=NULL`、释放该用户全部部门/团队负责人槽、角色员工。即使目标部门与当前部门相同，只要仍有团队或负责人槽，本次就是真实降任/移动并触发修正；只有完整目标已成立才幂等 no-op。
  - `DELETE /api/users/{userId}/department`：清空部门与团队、释放全部负责人槽、回池、角色员工；完整目标已成立才幂等 no-op。
  - `PUT /api/users/{userId}/team`，body `{teamId}`：目标状态固定为“团队普通栈”：`team_id=目标团队`、`department_id=team.dept_id`、释放全部部门/团队负责人槽、角色员工。即使目标团队与当前团队相同，只要仍有负责人槽，本次就是真实降任并触发修正；完整目标已成立才幂等 no-op。
  - `DELETE /api/users/{userId}/team`：只清 `team_id`、保留部门、释放团队负责人槽，并按最终槽位派生角色；若原 team 为空且用户仍是部门负责人，no-op 保留部门槽与部门老总角色，不得误降任。
- 负责人命令（唯一写入口）：
  - `PUT /api/departments/{deptId}/leader`，body `{userId}`；`DELETE /api/departments/{deptId}/leader`。
  - `PUT /api/teams/{teamId}/leader`，body `{userId}`；`DELETE /api/teams/{teamId}/leader`。
  - 负责人命令释放目标组织旧负责人槽、被任命者原部门/团队负责人槽与不匹配归属，写新槽与派生角色；清空命令保留成员归属并派生员工。
- 普通栈移动与降任 MUST 是单条归属命令：UI 不得先 `DELETE .../leader` 再 `PUT department/team`，否则会产生半移动。归属命令只在完整目标状态已成立时 no-op；首次把同组织负责人拖入普通栈是真实降任，必须触发“组织事实 → 任务负责人顺延 → 审核重算 → 通知刷新”。
- 部门/团队创建与名称修改请求不再有 `leaderId`；携带返回 400。用户创建/更新请求不再接受部门/团队字段；携带返回 400。部门/团队命令请求只接受一个标识字段，其他字段整单拒绝。
- 任命同时校验源槽位与目标组织维护授权。合法调任必须释放原槽位、清理旧团队/旧归属后再写新槽位，角色按新槽派生；不能因“已有其他负责人槽位”或“当前部门不同”拒绝。部门老总调任团队长、团队负责人调任部门负责人均先释放旧槽。
- 普通成员栈、部门普通栈、用户池拖拽、移除成员、跨部门移动、离职、复职、团队停用和部门归档都必须在同一事务释放不再匹配的领导槽并把普通成员角色派生为员工。只清字段不释放槽位属于非法半写。
- 创始人、管理员不可进入部门/团队、不可任职负责人、不可离职；角色字段只读。合法在职普通人和现任负责人可被任命，不要求预先拥有目标角色。
- 锁序统一为：用户行（按 id 升序）→ 部门行（按 id 升序）→ 团队行（按 id 升序）→ 任务行（按 id 升序）。锁后重读数据库当前事实，不复用锁前一级缓存。组织归档使用同一锁序和同一修正器；并发冲突以回滚/重试收敛。
- 历史多部门、多团队、多槽、团队部门不一致属于迁移异常；迁移阻断并输出清单。普通读取不得自动择一或修复。

### D7 旧归属模型退役与一次性迁移

**原则**：旧表是模型退役，不是业务实体物理删除。导出到既有审计通道，异常逐项裁决，成功后才删表；运行时没有旧表、旧 API、旧字段、旧客户端或双写。前向一次性迁移不是运行时兼容。

1. **迁移前预检工具（Flyway 之前，失败即停）**：`pandora_server/scripts/legacy-affiliation-preflight.py` 连接目标库，只读统计 `user_department`/`user_team` 行、有效/失效行、每人部门/团队数、团队部门一致性、负责人槽匹配、任务创建人部门候选、任务唯一部门候选、通知行、任务版本；创建临时 `legacy_affiliation_decision`/`legacy_task_department_decision` 并写入异常候选，导出旧行到 `business_audit_log`。存在未裁决/`BLOCK` 时退出非零，禁止进入 Flyway。A 在 `Jenkinsfile` 增加 Flyway/应用启动前置 stage，执行同一预检命令；非零即终止发布。运维补齐裁决并重跑预检，预检退出 0 后才允许部署。
2. **审计导出与幂等**：预检工具每行旧归属写入 `business_audit_log`，目标/关联/动作/快照如下表；重跑按动作、目标、关联与旧行键检查已存在，避免重复审计；V49 只校验导出完整，不重复写。导出失败即中止。
3. **异常裁决**：临时裁决表结构为 `legacy_affiliation_decision`（user_id、source_department_id、source_team_id、decision、decided_by、decided_at、note）和 `legacy_task_department_decision`（task_id、candidate_department_id、decision、decided_by、decided_at、note）。每条异常必须有一条 `USE_*`/`CLEAR`/`BLOCK` 裁决；未裁决或 `BLOCK` 中止。裁决表只在迁移期存在，成功后删除。
4. **单值回填**：V49 在加列前重新校验预检裁决并读取裁决表，按裁决写 `app_user.department_id/team_id`；团队必须属于所选部门；释放/重建负责人槽与角色（部门负责人→部门老总，团队负责人→团队长，其他普通成员→员工；管理员/创始人保留）。多部门/多团队/无部门/团队不一致全部是异常，不自动择一；V49 发现裁决缺失/冲突即中止。

8. **旧表退役**：V52 在导出与裁决全部成功、约束通过后 `DROP TABLE user_department`、`DROP TABLE user_team`；删除临时裁决表。旧表历史只保留在 `business_audit_log`。
9. **DDL 失败与半模型**：MySQL DDL 非完全事务化；Flyway 失败即停止启动，启动时 `SchemaContractVerifier` 再校验新列存在、旧表不存在、旧契约未注册。任一项不满足拒绝开放；不提供降级读取、兼容开关或双写补偿。

11. **审计动作**：新增 `AuditAction.LEGACY_AFFILIATION_EXPORT`，目标 `DEPARTMENT`/`TEAM`，关联 `USER`，`before_json/after_json` 只含 user/dept/team、旧状态、disabled、时间，不含敏感资料；系统迁移使用固定 actor `user_id=0`、`actor_name='数据迁移'`、`actor_position='SYSTEM'`，不伪造真实用户。`AuditLogItem` 原有 `actorUserId/actorName/actorPosition` 快照直接返回 0/数据迁移/SYSTEM，审计 UI 显示名称与职位、不按用户表反查，0 不参与登录、权限、组织、任务或离职；部门管理/职级权限不因系统 actor 扩展。测试见 `AuditTrailMysqlTest::systemMigrationActorRendered`。

迁移入口先识别阶段：空库在关闭应用期间先重放不可变 V1 至 V48，再预检并执行新迁移；目标 schema 已完成时只校验并退出成功。中断迁移按持久化导出审计、裁决与 Flyway 阶段幂等前向恢复；已删除旧表不重建，剩余步骤不重复导出，始终禁止半模型开放。

### D10 归档、团队停用与用户生命周期

- 部门 `DELETE` 即逻辑删除/归档，不新增并行状态或物理删除。归档递归标记部门和下属团队失效，清空全部成员（含离职人员）的部门/团队字段与负责人槽，保留原任务 `department_id`、`status`、完成时间、内容、关联行/disabled、评论、通知与版本；在同一归档事务/部门锁内调用 B 的窄清理能力，仅清空该部门任务的全部非空 `task_user.display_order`，释放 1..10 槽位，失败整体回滚且幂等。

- 团队停用/删除只清团队层：释放团队负责人槽、清全部成员（含离职人员）的团队字段，保留部门字段和部门任务；不归档部门、不改任务状态。团队停用/删除是普通组织变化，按新审核资格刷新既有通知的增补/失效，不新建事件或轮次；只有部门归档才跳历史补投。团队领导若仍属于部门，任务负责人不顺延，仅审核人重算。
- 离职：置 `DISABLED`，保留部门/团队字段，释放全部负责人槽，取消会话，触发任务顺延与通知刷新；任务关系和通知历史不删除。重复离职幂等清残留槽。
- 复职：恢复 `ENABLED`，清空部门/团队字段和残留负责人槽，角色回员工、回到用户池，不恢复旧任务负责人、旧组织或旧会话，不重置密码；使用原密码重新登录，忘记密码走现有重置流程，不新增复职凭据流程。只修正未归档资源，旧任务不顺延回去。保留而未显式移除的普通关联在重新满足当前权限后可直接生效；显式移除的关联不自动恢复；原负责人此前无普通关联时须当前负责人手动添加，添加不恢复负责人或编辑权。
- 新增人员默认员工；身份证重复创建按在岗/离职分别提示已有此人/请办理复职；更新查重排除本人；创始人、管理员不可离职、不可纳入组织。

### D13 数据迁移与异常细则

1. 预检：`legacy-affiliation-preflight.py` 在 Flyway 前统计用户有效部门/团队/负责人槽数、部门/团队一致性、任务创建人归属、任务部门候选、既有关系、通知行、任务版本；导出审计并创建裁决表，未裁决/`BLOCK` 退出非零。

3. 导出：`user_department`/`user_team` 全量行（含 DISABLED/disabled）写 `business_audit_log`；不导出敏感资料。
4. 裁决：多部门/多团队/无部门/团队部门不一致/负责人槽不匹配/任务无唯一部门逐项进入临时裁决表；`USE_DEPARTMENT`/`USE_TEAM`/`CLEAR`/`BLOCK` 必须明确；未裁决或 BLOCK 中止。

8. 删表：先删临时裁决表，再 `DROP TABLE user_department`/`user_team`；失败则应用不开放。迁移可重复执行，重复执行不重复审计/不重复回填。

## Risks / Trade-offs

### A implementation locations and verification boundary

- `OrganizationPersonnelService` implements atomic affiliation/appointment/lifecycle commands. A database guard serializes organization writes; within that boundary, users, departments and teams are locked in ascending id order and refreshed. Profile edits continue to use the user lifecycle lock. The guard is acquired before any resource lock and must also be respected by the C integration to avoid reverse lock ordering.
- `OrganizationResourceRepairPort` is the required C transaction contract, not a local repair implementation. Its immutable context carries affected users, departments and deleted-department exclusions. C must join the current transaction, process succession/review/recipient relations in order, and propagate failure. No empty fallback bean is supplied. Ordinary task getters exclude archived tasks only; completed tasks remain readable and are separately excluded from correction candidates. Department deletion still dispatches correction for other eligible resources/journals, never archived tasks. A adds no task/notification/archive writes.
- The offline entry is `pandora_server/scripts/legacy-affiliation-preflight.py`; no runtime legacy-table fallback exists. Decisions carry `decided_by`, `decided_at`, `note`; normalized targets and slots are additional staging columns. Automatic unambiguous facts are labeled `AUTO`, not fabricated manual decisions. Manual ambiguity choices require nonempty identity/note and an offset timestamp.
- V49 reads `legacy_affiliation_decision`. B reads `legacy_task_department_decision(task_id,candidate_department_id,decision,decided_by,decided_at,note)`. V52 requires successful V49/V50, nonnull task ownership, removal of B-owned `task.disabled`, complete exports and affiliation invariants. There is no V51 or notification eligibility-column prerequisite. A does not implement B's V50.
- D7/D13 disagree on deleting staging before/after old tables. Retain staging/export state through both destructive DDL steps, then clean it after the retired marker; this supports the required partial-DROP recovery without rebuilding old tables. Record the decision in QUESTIONS.md. Existing immutable migrations remain untouched.
- User requests no test execution this round. Test source and mapping maintenance are authorized; all runtime, isolated MySQL, HTTP, concurrency, deployment and B/C integration checks remain unexecuted. Earlier results cannot certify this revised implementation. Tasks separate implementation from deferred execution; no passing result or full-release readiness is claimed.
- An explicit authorized affiliation command may replace/clear a STAFF user's fields pointing to an existing but disabled team or archived department when that user has no leader slot. This is the command's declared target write, not silent read-time repair. A missing organization record, active team/department mismatch, role/slot mismatch or any residual appointment in an inactive organization remains a conflict; old source scope still requires authorization. A disabled team never becomes an effective member/leader fact.

- 旧表 DROP 不可逆；因此先导出审计、逐项裁决、启动校验、迁移失败停止。运维必须接受“异常未清零则不上线”，不能用空值、任选一条或旧表兼容绕过。

团队改属字段不进入更新DTO：严格JSON边界识别 UpdateTeamRequest 的未知 deptId，并按规格返回 FORBIDDEN（403），其他未知字段仍按 VALIDATION_FAILED（400）并定位字段；不读取目标或新增运行时兼容写入路径。
