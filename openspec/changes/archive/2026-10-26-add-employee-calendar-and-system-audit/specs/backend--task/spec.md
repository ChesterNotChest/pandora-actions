## ADDED Requirements

### Requirement: 任务集合按目标人员有效关联过滤
`GET /api/tasks` SHALL 接受可选正整数 `associatedUserId`。提供时，集合 SHALL 只包含该用户存在有效 `task_user` 关联的任务，并继续与查看者权限范围、逻辑删除、`status`、`keyword` 及日期交集全部 AND；`count` 与取页 SHALL 使用同一谓词，排序仍使用既有四键。该参数 SHALL NOT 与 `associatedOnly=true` 同时使用。不提供参数时既有行为不变。

#### Scenario: 上级查看目标人员的月任务
- **WHEN** 部门老总以 `associatedUserId=员工A` 读取某月进行中与已关闭任务
- **THEN** 只返回员工A有效关联且查看者本来可见的任务，分页与 total 同源，状态、时间与排序口径不变

#### Scenario: 未关联的任务不混入
- **WHEN** 目标人员创建了任务但未把自己列入有效关联人，且另一任务有效关联了目标人员
- **THEN** 只返回后者，不因目标人员是创建人而纳入前者

#### Scenario: 目标人员无任务
- **WHEN** 查看者有权查看目标人员，但目标人员在范围内没有有效关联任务
- **THEN** 返回成功的空分页与 `total=0`，不返回他人任务补齐

#### Scenario: 参数冲突
- **WHEN** 请求同时给出 `associatedUserId` 与 `associatedOnly=true`
- **THEN** 返回 `VALIDATION_FAILED`，不读取任务集合

#### Scenario: 旧调用不变
- **WHEN** 请求不提供 `associatedUserId`
- **THEN** 既有 `associatedOnly`、权限范围、状态、日期、排序和分页行为保持不变

### Requirement: 目标人员任务的人员级授权
服务端 SHALL 同时校验查看者与目标人员：目标必须存在且在职；查看者本人目标 SHALL 允许；除本人外，只有任务查看准则为完全放行，或查看者职位严格高于目标人员时才放行；同级、更高职位或拦截准则 SHALL 返回 `FORBIDDEN`。该判断 SHALL 基于当前任务查看准则与职位事实，SHALL NOT 用只接收 `taskId/creatorId` 的单任务查看方法冒充。人员目录可见或客户端候选限制 SHALL NOT 替代授权。

#### Scenario: 本人目标允许
- **WHEN** 任意已认证用户以 `associatedUserId=自己的 id` 读取任务
- **THEN** 人员级校验放行，仍只返回自己有效关联的任务；不因“本人与本人同级”被误拒

#### Scenario: 管理员读取他人目标
- **WHEN** 管理员以 `associatedUserId=下属 id` 读取任务
- **THEN** 人员级校验按 `mng` 放行，只返回目标有效关联的任务，`count/total` 与 `TaskViewScope` 取页同源

#### Scenario: 除本人外的同级或更高职位人员
- **WHEN** 非管理员以 `associatedUserId` 指定本人之外的同级或更高职位人员
- **THEN** 即使人员目录可见该人员，也返回 `FORBIDDEN`，不返回其任务

#### Scenario: 目标不存在或停用
- **WHEN** `associatedUserId` 指向不存在或非在职用户
- **THEN** 返回 `NOT_FOUND`，不返回任务集合

### Requirement: 目标员工月概览与任务计数
服务端 SHALL 提供 `GET /api/people/{personId}/calendar-overview?month=YYYY-MM`，仅用于目标员工月概览。接口 SHALL 以 `canViewPersonCalendar` 校验查看者与目标人员；目标不存在/停用返回 `NOT_FOUND`，无权返回 `FORBIDDEN`，未认证 401。`month` 必须为合法 `YYYY-MM`，缺省当前业务月。响应 SHALL 只包含 `userId`、姓名、电话、邮箱、`month`、`completed`、`executable`、`applicable`；不得返回身份证号、生日、MBTI、`ratePercent` 或其他资料。计数 SHALL 以截止时间落在该业务月、目标人员有效关联且查看者本来可见的任务为集合：`completed` 为已关闭，`executable` 为进行中+已关闭，待审核/已驳回排除；`applicable=executable>0`。SHALL NOT 使用公司全局 completion-rate，SHALL NOT 在服务端计算/舍入百分比。

#### Scenario: 上级读取目标概览
- **WHEN** 有权查看目标员工的下属读取某月的 calendar-overview
- **THEN** 返回姓名/电话/邮箱、月份和 completed/executable/applicable 计数；计数只来自目标有效关联且查看者可见的任务，不返回 ratePercent

#### Scenario: 目标不存在或停用
- **WHEN** calendar-overview 的 personId 指向不存在或非在职用户
- **THEN** 返回 `NOT_FOUND`，不返回资料或计数

#### Scenario: 无权查看目标
- **WHEN** 查看者不能通过 `canViewPersonCalendar` 授权目标人员
- **THEN** 返回 `FORBIDDEN`，不返回资料或计数；人员目录/资料可见不能替代该授权

#### Scenario: 非法月份
- **WHEN** month 不是合法 `YYYY-MM`
- **THEN** 返回 `VALIDATION_FAILED`，不读取统计

#### Scenario: 计数口径与目标关联
- **WHEN** 目标人员同月存在有效关联的已关闭、进行中、待审核、已驳回任务，以及仅他人关联的任务
- **THEN** completed 只计已关闭；executable 只计进行中+已关闭；待审核、已驳回、未关联目标的任务均不进入计数

#### Scenario: 零分母与最小响应
- **WHEN** 目标人员该月没有进行中或已关闭任务
- **THEN** completed=0、executable=0、applicable=false；响应仍只有允许的姓名/电话/邮箱与计数字段，不返回 0% 或 ratePercent

#### Scenario: 响应字段最小化
- **WHEN** 管理员或授权上级读取概览
- **THEN** 响应不包含身份证号、生日、MBTI、其他人员资料或 ratePercent；只返回姓名/电话/邮箱、月份与 completed/executable/applicable
