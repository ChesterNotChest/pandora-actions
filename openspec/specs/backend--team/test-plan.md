# backend--team Test Plan

Spec: [spec.md](spec.md)

<!-- Mapping only. [X] = 已读测试方法体确认断言相关；[ ] = 缺口或待确认。
     本文件按 anvil 范式逐场景映射，回归执行结果见 scripts/ci/run_checks.py backend。 -->

## Current Mapping

### Requirement: 团队记录标识名称与负责人

#### Scenario: 团队记录含可空负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人缺省或为 null 时允许暂不任命
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：未提供负责人时允许暂不任命
- Assertion scope: 创建请求不带 leaderId 与显式 null 都写入成功，负责人保持为空；接口层同样允许暂不任命。

#### Scenario: 负责人引用有效用户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 不存在的 leaderId 返回 NOT_FOUND，团队不落库。
- Coverage note: 修改接口没有同型用例；失败分支未显式断言 `teamRepository` 零写，只由 NOT_FOUND 推断。

#### Scenario: 负责人职位不是团队长

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 员工/部门老总/管理员/创始人职位做负责人时创建与修改都返回 VALIDATION_FAILED，并断言团队零写。

#### Scenario: 部门老总不能兼任团队负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::highLevelTargetsReturn400AndDepartmentHeadKeepsOwnScope
- Assertion scope: 服务层把 DEPARTMENT_HEAD 归入非法负责人；真实 HTTP 请求返回 400 并在 `fields.leaderId` 指明字段。

### Requirement: 团队归属一个部门

#### Scenario: 团队具有明确部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总遇不存在部门先 FORBIDDEN，不泄露 404
- Assertion scope: 团队必须显式携带 deptId，缺失或部门不存在都拒绝；非管理员遇到不存在部门先 FORBIDDEN 不泄露存在性。

#### Scenario: 负责人有多个部门关系

- Test/check:
  - [ ] 覆盖缺口：无用例构造「同一负责人挂多个部门关系」的团队创建/详情，未断言团队归属只取请求显式部门而不复制负责人关系。
- Assertion scope: 无自动化断言。

#### Scenario: 创建团队与移除负责人部门关系并发交错

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::并发交错：移除先持锁→创建等待并看到已移除关系，最终无团队
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::并发交错：创建先持锁→移除等待并看到团队负责人，最终保留关系且拒绝移除
- Assertion scope: 两个真实 Sqlite 并发时序下，团队创建与负责人部门关系移除按锁序列得到唯一确定结果，不留半提交状态。

#### Scenario: 禁止团队改属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能改属
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
- Assertion scope: 修改请求出现 deptId（含相同部门）即按改属拒绝，管理员与团队长都不例外；真实请求返回 403 且名称未被改写。

### Requirement: 团队负责人及成员受职位规则约束

#### Scenario: 不合法负责人被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 非 TEAM_LEAD 职位作为负责人返回 VALIDATION_FAILED 且零写，创建与修改路径一致。

#### Scenario: 管理员指定不合法负责人也被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 操作者为 ADMIN 时同样按职位规则拒绝，说明管理员身份不能绕过负责人职位约束。

#### Scenario: 负责人任命不改变职位

- Test/check:
  - [ ] 覆盖缺口：无用例断言任命负责人后目标用户的职位与权限矩阵行保持不变，现只有反向护栏（非团队长不能任命）。
- Assertion scope: 无自动化断言。

#### Scenario: 负责人为空不扩大维护范围

- Test/check:
  - [ ] 覆盖缺口：没有 leader=null 团队加「非管理员/创始人尝试维护被拒」的用例；`修改团队：团队长不能修改其他团队` 的目标团队已有负责人。
- Assertion scope: 无自动化断言。

#### Scenario: 目标不存在仍为 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 创建时负责人不存在返回 NOT_FOUND，不因职位规则改判 400。
- Coverage note: 修改接口缺少「负责人不存在」同型用例。

### Requirement: 部门负责人创建团队并任命负责人

#### Scenario: 部门老总维护下属团队长

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总可在本人负责部门内任命负责人
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人已属该部门时写入成功
- Assertion scope: 部门老总在本人负责部门内创建团队并可任命本部门团队长；负责人已属该部门时创建成功。

#### Scenario: 越出本部门被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总不能在别人负责的部门下建团队
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总不能修改其他部门团队
- Assertion scope: 部门老总跨部门创建/修改被 FORBIDDEN 拦截，不读目标对象。

#### Scenario: 团队长不能自行任命或改属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长清空负责人被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能改属
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 团队长不能创建团队、不能改任或清空负责人、不能改属、不能修改他人团队；拒绝发生在读取目标数据之前。

#### Scenario: 团队长修改本人负责团队名称

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: 负责人未变化时只按名称更新处理，不触发任命校验与目标用户查询。

### Requirement: 团队任命先锁用户并按用户、部门、团队取锁

#### Scenario: 离职持锁时团队任命等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时团队任命等待，提交后按已离职负责人拒绝
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队任命负责人：先锁被任命用户，再锁所属部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队任命负责人：先锁被任命用户，再按团队锁部门
- Assertion scope: 团队任命按「用户→部门→团队」顺序取锁；离职持用户锁期间任命阻塞，提交后以锁后的离职事实拒绝。

### Requirement: 团队任命锁后使用最新用户职位

#### Scenario: 锁后职位不合格被拒

- Test/check:
  - [ ] 覆盖缺口：`UserDepartureCascadeSqliteTest` 的「职位变更持用户锁时任命等待，提交后按锁后新职位拒绝」只走部门任命，团队 create/update 缺少锁后最新职位用例。
- Assertion scope: 无自动化断言覆盖团队路径的锁后职位复核。

### Requirement: 团队任命基线授权与目标依赖错误不变

#### Scenario: 团队长边界不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationInvariantConcurrencySqliteTest.java::真实 JPA：等待部门锁期间负责人变更，锁后不得用旧对象授权或覆盖
- Assertion scope: 基线授权先于目标依赖错误判定，目标错误不改变既有 FORBIDDEN 结果；锁后不得以旧对象授权。

### Requirement: 离职清空团队负责人并保留团队

#### Scenario: 任命先提交时离职清空负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职一次清理把团队负责人引用清空，团队记录本身保留。
- Coverage note: 未编排「任命先提交→离职随后」的先后时序，只验证最终清理结果。

### Requirement: 团队组织操作按团队权限判定

#### Scenario: 基础准则不能绕过操作边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总不能修改其他部门团队
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总不能在别人负责的部门下建团队
- Assertion scope: 即使权限矩阵对 mng 完全放行，跨部门维护仍被拒绝，说明操作边界独立于准则。

#### Scenario: 负责人未变不按任命处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: leaderId 未变化时按普通更新处理，不触发任命授权。

#### Scenario: 团队长改任或清空负责人被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长改任负责人被拒绝，不查询目标用户
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长清空负责人被拒绝
- Assertion scope: 团队长改任或清空负责人被 FORBIDDEN 拦截，且不查询目标用户。

#### Scenario: 团队长不能修改其他团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长不能修改其他团队
- Assertion scope: 团队长只能维护本人负责团队。

#### Scenario: 员工不能修改团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：员工被拦截
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：员工基准无权时先 FORBIDDEN，不读团队
- Assertion scope: 员工修改团队返回 FORBIDDEN，且拒绝先于读取团队。

### Requirement: 团队模块提供组织关系事实

#### Scenario: 分别提供组织事实

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationModuleFactsTest.java::团队存在、所属部门与负责人取自团队服务的窄事实
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::内部事实：读取有效团队不触发鉴权，且只返回窄记录
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationPortAdaptersTest.java::成员端口经团队服务取部门有效团队，再查本领域关系表
- Assertion scope: 组织模块只经窄事实读取团队存在性、所属部门与负责人，不触发鉴权也不返回宽记录。

### Requirement: 团队集合读取与团队数计数

#### Scenario: 成员关联不重复计数

- Test/check:
  - [ ] 覆盖缺口：无用例在真实库给同一团队挂多名成员后断言 `/api/teams/count` 仍为 1；`TeamServiceTest.java::团队数：取真实计数` 只 mock 仓储。
- Assertion scope: 无自动化断言。

#### Scenario: 逻辑删除不计

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeSoftDeletePreservesRelationsAndOtherDepartment
- Assertion scope: 级联停用的团队不计入计数，其他部门团队仍计入（count=1）。

#### Scenario: 集合分页稳定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 集合按显式顺序稳定翻页，成员关系变化不改变既有团队顺序。

### Requirement: 团队业务异常按统一错误族映射

#### Scenario: 团队失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::cascadeDatabaseFailureRollsBackDepartmentAndTeam
- Assertion scope: 400/403/404 各自映射到 VALIDATION_FAILED/FORBIDDEN/NOT_FOUND；数据库写失败回滚且不泄露异常文本（500 族）。
- Coverage note: 500 族只在组织级集成测试覆盖一次，团队接口自身的 500 映射无独立用例。

#### Scenario: 员工创建被拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
- Assertion scope: 员工即使与目标部门有关联也不能创建团队；拒绝先于读取部门。

#### Scenario: 负责人不存在拒绝写入

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人不存在时拒绝
- Assertion scope: 负责人不存在返回 NOT_FOUND。
- Coverage note: 未显式断言团队零写。

#### Scenario: 字段非法先于授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：团队名为空映射为 400
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 请求形状校验（空名称、缺部门）先于权限判定返回 400。
- Coverage note: 现有用例操作者为管理员，没有「无权操作者提交非法字段仍返回 400」的组合断言。

#### Scenario: 基准无权不读目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：团队长基准无权时先 FORBIDDEN，不读部门
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：员工基准无权时先 FORBIDDEN，不读团队
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamsRejectsWithoutViewBeforeQuery
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamRejectsWithoutViewBeforeLookup
- Assertion scope: 无权路径先返回 FORBIDDEN，不读取部门或团队数据；集合与详情读取在 `stp:view:team` 下均返回 403 且团队仓储零访问。

#### Scenario: 部门老总遇不存在部门或团队

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门老总遇不存在部门先 FORBIDDEN，不泄露 404
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：部门老总遇不存在团队先 FORBIDDEN
- Assertion scope: 部门老总遇到不存在目标返回 FORBIDDEN，不泄露 404。

#### Scenario: 管理员遇不存在目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：管理员遇不存在团队返回 404
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：部门不存在时拒绝
- Assertion scope: 管理员在目标不存在时得到 404 而非 403。

#### Scenario: 不合法负责人按校验失败处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：非团队长不能作为负责人，失败零写
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：非团队长不能作为负责人，失败零写
- Assertion scope: 非法负责人属于 400 VALIDATION_FAILED 族，不是 403 或 404。

#### Scenario: 创建缺少部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：缺少所属部门映射为 400，并指明字段
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 缺少 deptId 时 400 并在 `fields.deptId` 指明字段。

### Requirement: 团队接口面

#### Scenario: 集合读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
- Assertion scope: 集合读取返回 total/last/items 且数量与数据库一致。
- Coverage note: 未断言条目字段与统一响应包裹结构；`TeamControllerTest` 没有 GET 用例。

#### Scenario: 按名称过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationReadVisibilitySqliteTest.java::teamSummaryQueryFiltersByNameAndKeepsTotalInSamePredicate
- Assertion scope: 真实 SQL 中名称包含匹配；停用团队排除；`total` 与条目使用同一谓词；无匹配时 total=0。

#### Scenario: 员工创建被拦截

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：无权限映射为 403
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：员工被拦截，不因其关联部门而放行
- Assertion scope: 接口层把无权限映射为 403，服务层不放行员工。

### Requirement: 团队创建与修改请求形状

#### Scenario: 创建必须给出部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：缺少所属部门映射为 400，并指明字段
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：缺少所属部门时拒绝，并指明字段
- Assertion scope: 创建请求形状要求 deptId，缺失即 400。

#### Scenario: 创建时暂不任命负责人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::创建：未提供负责人时允许暂不任命
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::创建团队：负责人缺省或为 null 时允许暂不任命
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：暂不任命后可再指定负责人，并校验其职位与部门归属
- Assertion scope: 创建允许没有负责人；随后可通过修改接口补任命并执行职位与部门归属校验。

#### Scenario: 团队长改名复用修改接口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：团队长可改本人负责团队名称，负责人未变不按任命拒绝
- Assertion scope: 改名走同一修改接口，不新增专用接口。

### Requirement: 改属请求在接口层被拒绝

#### Scenario: 修改请求携带部门标识

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::修改：请求携带部门标识时按改属拒绝，返回 403
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::specRequiresRejectingExplicitNullDepartmentField
- Assertion scope: 请求体出现 deptId（含显式 null）都按改属拒绝 403，团队名称等字段不被改写。

#### Scenario: 修改请求不携带部门标识

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/TeamControllerTest.java::修改：不带部门标识时成功，返回团队详情
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::specRequiresRejectingExplicitNullDepartmentField
- Assertion scope: 不带 deptId 的修改正常返回团队详情；显式 null 仍被拒绝，说明判据是字段出现而非取值。

#### Scenario: 管理员也不能改属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::departmentHeadAndTeamAssignmentBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::修改团队：请求携带部门标识按改属拒绝，管理员也不例外
- Assertion scope: 以管理员 Bearer 提交改属同样 403。

### Requirement: 团队摘要与详情的字段按场景取用

#### Scenario: 摘要含显式部门

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationSummaryQueryTest.java::团队集合读取只取摘要列（含显式部门），并由数据库按名称与标识排序
- Assertion scope: 摘要查询只取摘要列（含显式 deptId），排序由数据库完成。
- Coverage note: 只到仓储投影，API 条目的 teamId/teamName/leaderId/deptId 未逐字段断言。

#### Scenario: 详情补充名称与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 详情返回 leaderId/leaderName 等补充字段。
- Coverage note: deptName/status/createdAt 以及与集合条目同标识的断言缺失。

#### Scenario: 负责人多部门仍按显式归属

- Test/check:
  - [ ] 覆盖缺口：没有「负责人挂多部门 + 详情 deptId 仍取团队显式部门」的用例。
- Assertion scope: 无自动化断言。

### Requirement: 团队集合读取与计数的分页判据

#### Scenario: 客户端可判断末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::memberFactBlocksRemovalAndRelationsAreBidirectional
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamsAcceptsMaximumPageSizeAndEmptyResult
  - [X] pandora_server/src/com/pandora/server/tests/TeamServiceTest.java::readTeamsAcceptsFivePointPageSizes
- Assertion scope: 响应同时给出 total 与 last，客户端可判断末页；页大小 100 且无结果时 total=0、last=true。 补充服务层size=1、2、50、99、100，总数100时保留size/total，last仅在size=100为true；仓储为替身。


#### Scenario: 成员关联不重复计数

- Test/check:
  - [ ] 覆盖缺口：无真实库「一团队多成员后 count 仍为 1」的断言。
- Assertion scope: 无自动化断言。

#### Scenario: 计数与集合总数一致

- Test/check:
  - [ ] 覆盖缺口：没有同一查看范围内同时断言 `/api/teams/count` 与集合 `total` 相等的用例。
- Assertion scope: 无自动化断言。

### Requirement: 组织接口使用共享认证和零起始分页

#### Scenario: 第一页与无效页码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: teams 的 page=-1/size=0/size=101/page=abc 都返回 400。
- Coverage note: 「省略 page 读第 0 页」只对 departments 断言。

#### Scenario: 空结果与超出末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationBusinessIntegrationTest.java::paginationBoundariesAndStableTraversal
- Assertion scope: 超出末页返回空 items 且 last=true，departments 与 teams 都验证。

## 缺口汇总

- 负责人多部门与团队显式归属（`负责人有多个部门关系`、`负责人多部门仍按显式归属`）。
- 负责人任命后职位与矩阵行不变（`负责人任命不改变职位`）。
- leader=null 团队的维护范围（`负责人为空不扩大维护范围`）。
- 团队侧锁后最新职位复核（`锁后职位不合格被拒`）。
- 真实库计数：多成员不重复计数、count 与集合 total 一致（`成员关联不重复计数` ×2、`计数与集合总数一致`）。
- 团队集合 name 过滤（`按名称过滤`）。

以上缺口已在本轮补测，见随后的提交与验证记录。
