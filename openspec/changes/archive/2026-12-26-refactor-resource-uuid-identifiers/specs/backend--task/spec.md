# Spec Delta

## MODIFIED Requirements

### Requirement: 任务集合按目标人员有效关联过滤

`GET /api/tasks` SHALL 接受可选 UUID `associatedUserId`。提供时，集合 SHALL 只包含该用户存在有效 `task_user` 关联的任务，并继续与查看者权限范围、`status`、`keyword` 及日期交集全部 AND；`count` 与取页 SHALL 使用同一谓词，排序仍使用既有四键。该参数 SHALL NOT 与 `associatedOnly=true` 同时使用。非法 UUID MUST 返回 400 `VALIDATION_FAILED`；格式合法但用户不存在/停用 SHALL 返回 404 `NOT_FOUND`。不提供参数时既有行为不变。

#### Scenario: 上级查看目标人员的月任务
- **WHEN** 部门老总以 `associatedUserId=员工A` 的完整 UUID 读取某月进行中与已完成任务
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

#### Scenario: 非法 UUID 与不存在用户
- **WHEN** `associatedUserId` 是数字、短前缀或非 UUID 字符串，或格式合法但指向不存在/停用用户
- **THEN** 前者返回 400 `VALIDATION_FAILED` 且不读取集合；后者返回 404 `NOT_FOUND`，均不按 Long 或前缀查找

### Requirement: 创建任务可原子写入客户关联

创建任务请求 SHALL 接受可选 `customerIds`，缺省或空数组表示不建立客户关系；每个标识 MUST 为规范 UUID，并按首次出现保序去重。服务端 SHALL 在同一创建事务内校验所选客户均属于操作者本人当前有效 `customer_user` 关系，并在写入客户关系前按当前 task edit 复核新任务仍由创建者负责且可编辑；任一客户缺失、无权或不可用 SHALL 使整次创建失败，任务、关联人、初始标签和客户关系全部回滚。客户错误统一返回 `VALIDATION_FAILED(customerIds)`；task edit 失败 MUST 保持既有状态冲突/权限错误。创始人、管理员同样不得以客户管理权限、组织范围或全量客户目录扩大候选。客户关系写入 MUST NOT 改变任务状态、审核轮次、负责人或完成任务内容版本，也不得另行发起审核通知。

#### Scenario: 合法客户随创建一次写入
- **WHEN** 有任务创建资格的操作者提交本人已授权的两个客户 UUID 并成功创建任务
- **THEN** 任务、关联人、初始标签和两条客户关系在同一事务内存在；随后读取详情能看到已绑定客户，不额外调用创建后的绑定接口

#### Scenario: 任一客户无权时整单回滚
- **WHEN** 操作者提交的客户中有一个不存在、已被撤销授权或不在本人有效 `customer_user` 关系中
- **THEN** 整次创建失败并返回 `VALIDATION_FAILED(customerIds)`，不留下任务、关联人、初始标签或任何客户关系，也不产生审核或通知事实

#### Scenario: 空或缺省客户不建立关系
- **WHEN** 创建请求省略 `customerIds` 或提交空数组
- **THEN** 合法任务按既有规则创建成功，不建立任何客户关系

#### Scenario: 仅重复标识去重后建立一条
- **WHEN** 创建请求提交 `customerIds=[X,X]` 且客户 X 属于本人有效授权
- **THEN** 按首次出现去重为 `[X]`，创建成功后建立一条客户 X 的关系，不建立两条，也不把该请求当作没有客户

#### Scenario: 混合重复标识保序去重
- **WHEN** 创建请求提交 `[X,Y,X,Z]` 且三个客户均属于本人有效授权
- **THEN** 按首次出现去重为 `[X,Y,Z]`，建立三条对应关系；不按 UUID 排序、不重复写入客户 X

#### Scenario: 任务 edit 失败不伪装成客户错误
- **WHEN** 客户授权均有效，但创建事务内按当前 task edit 复核新任务时发现任务已不可编辑或负责人已变化
- **THEN** 保持既有状态冲突/权限错误并整单回滚，不返回 `VALIDATION_FAILED(customerIds)`，也不把任务维护问题显示为客户字段错误

#### Scenario: 创始人也不扩大客户范围
- **WHEN** 创始人或管理员创建任务并提交其本人 `customer_user` 之外的客户
- **THEN** 整次创建被拒绝，客户管理权限、组织范围或客户目录可见性不能替代本人有效关联

#### Scenario: 客户写入不触发重审或通知
- **WHEN** 合法客户随任务创建写入
- **THEN** 任务初始状态、负责人、审核轮次和通知事实只由既有创建规则决定，客户关系本身不追加审核、验收或客户通知
