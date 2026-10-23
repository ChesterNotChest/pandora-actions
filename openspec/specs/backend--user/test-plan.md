# backend--user 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 不泄露账号存在性且凭据失败先于准入 | 无枚举入口 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 不泄露账号存在性且凭据失败先于准入 | 凭据失败先于任何登录规则 | 已覆盖 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 不泄露账号存在性且凭据失败先于准入 | 有效凭据不因职位被额外拒绝 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 防护不改变职位、权限矩阵与登录规则 | 矩阵与职位集合不变 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 防护不改变职位、权限矩阵与登录规则 | 防护不分职位 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::accountThresholdBlocksCorrectCredentials | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 首次登录与后续登录使用同一权限来源 | 员工首次登录 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 首次登录与后续登录使用同一权限来源 | 伪造客户端职位 | 已覆盖 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::missingOrForgedCredentialsAreUnauthenticated | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 请求体未知字段被拒绝 | 自助更新携带身份字段 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::unknownFieldsOnSelfUpdateAreRejected<br>[UserControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/UserControllerTest.java)::unknownFieldsOnUserRequestsAreRejectedOverHttp | 用户 DTO 与 HTTP 都整单 400；HTTP 使用生产 JacksonJsonHttpMessageConverter + 本模块。 |
| 请求体未知字段被拒绝 | 管理端更新携带已删除的年龄 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::legacyAgeIsRejected<br>[UserControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/UserControllerTest.java)::unknownFieldsOnUserRequestsAreRejectedOverHttp | 新增/更新 DTO 与 HTTP 更新都拒绝 age，且不写入。 |
| 请求体未知字段被拒绝 | 拼错的字段名 | 部分覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::unknownFieldsOnSelfUpdateAreRejected | 未知字段处理器按属性名统一拒绝；未单独构造 birthday/birthDay 的 HTTP 用例。 |
| 请求体未知字段被拒绝 | 非用户请求保持兼容 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::nonUserRequestsKeepUnknownFieldCompatibility | AuthDtos.LoginRequest 多传字段仍成功，证明严格性未全局扩大。 |
| 生日字段边界 | 生日空串 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::blankBirthdayIsRejected | 三个用户写入形状都拒绝空串/纯空白；HTTP 由同一 converter 承接。 |
| 生日字段边界 | 生日不得在 JSON 读取时被改写 | 待复核 | — | 本轮未重跑 UserServiceTest/HTTP 非法日期用例；现有日期校验未在本次定向命令内。 |

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:26 +08:00（Asia/Shanghai）。
- 版本：`fix/rebuild-better-front-user` 工作树；后端修复 `1f18792`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`4A17A60DB96F67ABB2C81D4C5B081F7DAD9440D851A43E14710EA617B92904BF`。
- 命令与环境：`.\mvnw.cmd -B -ntp '-Dtest=UserRequestJsonContractTest,UserControllerTest' test`；Windows 10，JDK 21（release 17），standalone MockMvc。
- 结果：14 通过、0 失败、0 跳过（UserControllerTest 9，UserRequestJsonContractTest 5）。
- 限制：未跑真实 MySQL、独立测试库或全量后端；HTTP 用例是 standalone MockMvc，不是完整 Spring 上下文。

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`6e91d7dba74c680fb0169a5c56387a3f600ef9d3cbc92be222ec5f49b4661a06`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。
