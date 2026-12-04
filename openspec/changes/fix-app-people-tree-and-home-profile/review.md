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
