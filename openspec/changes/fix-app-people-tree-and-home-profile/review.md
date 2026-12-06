# Plan Review

## Review Record

- Change: fix-app-people-tree-and-home-profile
- Reviewer: Codex 父代理，独立审查 DSH 编制的计划。
- Access: read-only；仅写本 review.md。
- Reviewed plan: proposal.md、三个规格增量、design.md、test-plan.md；对照 DepartmentSummary、TaskPermission、PermissionEvaluator、OrganizationHierarchy、人员查找及首页现有实现。
- Invalidation scope: 规格、设计或测试映射的语义变化需重审。
- Scope limit: 计划审查。

## Findings

### Blocking

无。

### 修订核对

- 权限回调已按 viewer/anchor 转换为组织树的 anchor/viewer 顺序，新增上下级与跨部门方向测试映射。
- 集合使用 DepartmentListSummary 的必填 boolean；缺失/错误按格式错误处理，非集合摘要保持独立解析路径。管理端生成模型适配同步列出。
- 根层部门包含受限可见成员时灰显，保留进入动作；现有人员及业务授权不扩张，选人规则不被业务灰度取代。
- 首页真实头像与本人 ID 进入现有“我的”栏，铃铛独立；原问候与新身份入口的规格、文件落点和测试映射齐全。
- 上述具体设计不再列为待用户决策问题。

## Verdict

VERDICT: APPROVE

## 实现走审（2026-12-05）

- 审查提交：`ce6a58c67302102d1de668645d38d27209b0c078`，PR #123。
- 依据：本 change 的三个规格增量、design D1–D3、test-plan 与 tasks；检查全部 13 个变动文件及生成契约调用链。
- 实测：后端 DepartmentServiceTest/DepartmentControllerTest 共 36 项通过；Flutter 人员查找 API、人员查找页面及首页问候共 22 项通过、2 项失败。日志位于忽略目录 `.cache/review-pr123-backend.log`、`.cache/review-pr123-flutter.log`。
- 实现结论：Request changes，暂不合入。

### [P1] 部门集合的生成契约未更新，真实人员树根层读取失败

`people_lookup_api_repository.dart:66` 必须读取 `restrictedBusiness`，但生成端点仍返回 `ApiResponsePageResultDepartmentSummary`，`openapi.swagger.g.dart:1957` 的 DepartmentSummary 解码/回写只保留旧三字段。服务端即使返回合法 boolean，该字段经生成模型转换后仍丢失，根层读取抛出 malformedResponse。本次实际复现两个 API 测试失败，分别为「真实请求逐级加载部门团队成员，按业务候选范围过滤并按id去重」和「组织归档和人员离职后刷新不复用旧目录」。

请严格完成 tasks 1.4/1.5，按 design D1/D2 及 backend--department「部门集合提示字段契约」导出真实 OpenAPI、重新生成共享客户端，让集合使用含必填 boolean 的 DepartmentListSummary；同步管理端集合模型接入，保留非集合 DepartmentSummary 的原路径。不得补 false 或绕开生成客户端掩盖断链。两个真实 API 用例及缺失/null/非 bool 拒绝用例应通过。

### [P2] 新增权限聚合与交互场景缺少已指定的业务断言

`DepartmentServiceTest.java:113` 为全部集合用例提供空人员快照；本次修改只适配旧测试，没有覆盖 restrictedBusiness=true、负责人/下属/跨部门方向及混合成员聚合。`people_lookup_page_test.dart` 没有新增受限部门灰显仍可进入的用例；首页新增测试只调用注入回调，未执行真实壳的头像/ID→我的导航，也没有实际点击铃铛核验分离。

请按 test-plan 中「部门负责人与普通成员看到不同提示」「空部门与批量边界」「快照失败不伪装全可见」的既定定位补真实组织事实与调用次数断言；按 frontend--people-lookup「受限部门灰度但仍可进入」验证灰度、可点击与无额外业务探测；按 frontend--field-home「首页头像与本人 ID 进入我的」及 tasks 3.3/3.4，在真实 FieldShell 验证两入口切到已有 profile 分支、五栏和返回状态保留，并实际验证铃铛独立且至少 48×48。按已有 SPEC 整体核对并完成映射，不另起规格或降低断言。

## 二审（2026-12-05）

审查提交：`abdd9eb53d2e23d5d782118f719878caa10c271b`，PR #123。对照本 change 的 proposal、全部三个规格增量、design、tasks、test-plan，以及全部22个差异文件。结论：**Request changes，剩余为两项测试交付缺口。**

前一轮契约断链已修复：集合使用 `DepartmentListSummary`，生成客户端保留必填 `restrictedBusiness`，非集合继续使用 `DepartmentSummary`。本轮在独立 MySQL 8.4 库启动该提交的实际后端，导出 `/v3/api-docs`，去除环境服务器地址后，与 `pandora_server/openapi.json` 和 `pandora_actions/openapi/openapi.json` 全量比较均完全一致。该项关闭，无需再次改动契约。

实际实现核对：部门提示按当前组织树与日志矩阵聚合，使用一次 snapshot；根层受限部门仍可进入，选人及原人员业务权限保持原判定；首页头像和本人ID接入现有profile栏，姓名与铃铛独立，未新增栏目。实际页面已在忽略目录渲染，展示数据使用测试端口，布局直接使用本提交的 `FieldHomePage` 和 `PeopleLookupPage`。

### [P2] 管理端组织仓储的必填集合字段夹具未同步，指定回归两项失败

`pandora_actions/test/api_admin/organization/backend_organization_repository_test.dart:96` 的部门响应仍只有 deptId/deptName/leaderId。生成的 `DepartmentListSummary` 现在将 `restrictedBusiness` 作为必填bool解码，该夹具因此在正常读取组织总览时失败。本轮实测 `loadsSingleAffiliationAndCallsCommands` 和「缺少单值归属或归档部门不一致时拒绝错误数据」失败，后者被提前的部门解码失败打断，未执行到其目标归属校验。

请按 design D4、tasks 1.5 和 test-plan「部门集合读取与部门数计数／集合分页稳定」同步管理端测试夹具：成功部门响应必须提供合法的 restrictedBusiness；验证 true/false均不改变管理端组织数据的投影与指令。另保留无效归属场景本身的原有业务断言，复跑整个 `backend_organization_repository_test.dart`。不得给生成模型补false或放松必填字段来通过测试。

### [P2] 已补测试仍缺少前轮明确指定的几个业务断言，测试映射尚未收尾

`DepartmentServiceTest.java:475` 的“下属看负责人受限，跨部门同样受限”只读取部门1并断言其为true；快照虽放入部门2成员，但没有读取或断言部门2。`emptyAndMixedDepartments` 验证了结果，没有验证snapshot、部门分页仓储和日志权限准则的调用次数。人员查找API测试没有针对 restrictedBusiness 缺失／null／非bool分别断言；首页新增测试点击了身份入口和ID，但没有实际点击铃铛并分别断言两个回调互不触发。真实壳导航和灰部门进入测试已补，可保留。

请直接依照 design D1～D3 及 test-plan 中「部门负责人与普通成员看到不同提示」「空部门与批量边界」「集合响应缺少或类型错误」「铃铛与身份命中区分离」补齐上述输入和断言：单独请求跨部门并断言受限；验证一次snapshot/分页查询/权限准则读取及空页不取snapshot；三种非法boolean响应均进入malformed失败；实际分别点头像、ID、铃铛，断言profile与通知回调互不触发、命中矩形不相交。保留既有48×48铃铛断言。

同时把 `test-plan.md` 的定位改为实际存在的测试名，删除已过时的“尚未创建”等Coverage note，按实际断言更新映射勾选；`tasks.md` 当前仍全部未勾选，应按逐项完成情况更新。本轮缺口用已有业务测试文件修正，不添加规格检查器或新流程。

### 本轮验证与渲染

- 后端：`DepartmentServiceTest`30项、`DepartmentControllerTest`10项、`UserServiceTest`68项，共108项通过，0失败、0错误、0跳过。
- 前端：人员查找页面/API、首页问候/铃铛/页面、真实壳导航、管理端组织仓储共82项，80通过、2失败；失败见第一项。
- 运行时OpenAPI两份快照全量一致；OpenSpec strict通过。
- 渲染：`.cache/outputs/pr123-review/home-light.png`、`directory-light.png`、`directory-dark.png`。截图为实际页面组件与测试数据的Flutter渲染，未手工重画页面。
- 日志：`.cache/pr123-review-backend.log`、`.cache/pr123-review-flutter.log`、`.cache/pr123-contract-compare.log`、`.cache/pr123-contract-server.log`、`.cache/pr123-review-render.log`。
- 本轮临时后端已退出，测试MySQL容器已停止；产品代码未修改。截图待用户审阅，审查记录尚未提交。

## 三审（2026-12-06）

审查提交：`109256bac8e9fbca81fffef5e8e4789dde56a4d8`，PR #123。沿用二审对全部三个规格增量和完整实现链路的核对，逐项复核本轮七个差异文件及前轮修改意见。结论：**LGTM，前轮两项修改意见关闭。**

管理端成功响应夹具已补齐必填 `restrictedBusiness`，true/false 均保持组织投影不变；原无效归属场景继续执行业务校验。三路读取仍并行，改用 `Future.wait` 后原业务异常直接上抛，原两项失败用例已通过。

部门测试已实际返回两个部门并分别断言受限，补齐单次组织快照、分页查询、日志权限准则读取及空页不取快照的断言；人员查找已分别覆盖缺失、null、非 bool；首页测试已实际点击铃铛，验证不触发资料入口，并验证铃铛尺寸与身份命中区分离。二审已核对的灰部门可进入、真实壳头像/ID导航、五栏与返回状态测试本轮一并通过。

本轮验证：

- 后端 `DepartmentServiceTest` 31 项、`DepartmentControllerTest` 10 项、`UserServiceTest` 68 项，共 109 项通过，0 失败、0 错误、0 跳过。
- Flutter 人员查找页面/API、首页问候/铃铛/页面、真实壳导航、管理端组织仓储，共 86 项通过。
- `openspec validate fix-app-people-tree-and-home-profile --type change --strict --no-interactive` 通过；`git diff --check` 通过。
- OpenAPI、生成客户端和后端契约实现本轮未变，沿用二审实际后端导出与两份契约快照全量一致的结果。
- 本轮日志：`.cache/pr123-third-backend.log`、`.cache/pr123-third-flutter.log`；后端数量取自本轮 Surefire 报告。

本轮仅更新审查记录。跨分支同步及对接收尾按后续整合处理，不追加修改意见；现有任务勾选保留实际状态。

VERDICT: APPROVE

## 对接验收与归档审查（2026-12-06）

已在本分支合入 `origin/dev` 的单管理员准入实现，合并提交为 `98801a31`。DSH 实现剩余测试与映射收尾，Codex 逐项复核差异、测试断言及实际执行记录。结论：**LGTM，14/14 项任务完成，可以合入并归档。**

对接核对：部门集合保留必填 `DepartmentListSummary.restrictedBusiness`；非集合部门归属继续使用三字段 `DepartmentSummary`；单管理员设置端点及生成客户端一并保留。单管理员 Web 准入与部门提示分别使用现有准入判断和业务权限原语，原权限边界保持一致。

本轮补齐归档部门的集合、计数及提示排除测试；补齐 controller 布尔 JSON、非集合摘要 JSON、成功 true/false 提示值、ID 切换与几何、无会话入口、头像/ID/铃铛回调隔离、真实壳五栏与返回姓名、灰部门内无权人员及选人模式断言。独立复核时将同快照方向用例的普通成员操作者明确设为成员 200，避免把负责人 100 仅改角色充当普通成员；该修正后部门服务 32 项再次通过。

测试映射已按实际承载断言的方法名更新，去除重复定位与过时未创建说明；逐项核对后批准本次 locator、Assertion scope 和 Coverage note 修订，保留每日事项已有覆盖说明。三个主规格同步原 change 的三个修改要求和四个新增要求，原有其他要求、Purpose 与 CodeArts 内容保留；主规格旁的三份 test-plan 同步对应映射。

验证结果：

- 合并最新 dev 后，后端七组目标测试共 144 项通过；Flutter 员工树、首页、外壳、管理端组织及单管理员准入共 89 项通过。
- 补齐断言后，后端部门服务 32、部门控制器 10、用户服务 68，共 110 项通过；Flutter 涉及改动及共享装配影响的 78 项通过。测试源码与执行副本逐文件核对一致。
- 实际启动合并后的后端，导出运行时 OpenAPI，与后端及 Flutter 两份快照全量比较一致；日志 `.cache/pr123-integrated-contract.log`。临时后端已退出，测试 MySQL 已停止。
- 全部 75 份主规格 strict 校验通过；本 change strict 校验及 `git diff --check` 通过。
- 目标回归日志 `.cache/pr123-integrated-backend.log`、`.cache/pr123-integrated-flutter.log`；补充测试执行记录见 DSH 会话 `fb26464b-9201-43f3-ab96-e3fe0844d940` 及 Surefire 报告；普通成员夹具复跑日志 `.cache/pr123-final-department.log`。

VERDICT: APPROVE
