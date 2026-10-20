## Context

动机见 proposal.md。实施基线为 `8fe911cfa7a4bbcea6a6c1e3badb1863305b39e1`，同时保留当前工作区已完成的 Q80/Q81 修订。已有实现让 JournalRepository 关联 User 表、JournalWriter 锁用户行防止首次保存竞态，日志保存流程还直接调用完整报告实现；因此不能仅删除文件。

用户已确认：接受认证缺失时拒绝访问、报告缺失时明确失败的默认行为；撤回本轮前端登录实现；新增迁移没有被他人或共享环境使用。

## Goals / Non-Goals

**Goals:** 三个模块独立编译和测试；其他模块仅保留必要接口与传输数据结构；权限判断、分页聚合、事务及并发行为不退化。保留 Q80 原 ID 恢复与 Q81 独立提交语义。

**Non-Goals:** 实现账号、密码、会话、用户管理、AI 调用、报告存储、前端登录或其他业务。也不引入通用插件框架、额外数据库表或生产模拟用户。本轮方案不修改任何实现。

## Decisions

### 1. 用三个窄接口替代模块实现

拟新增接口及默认适配器放在后端的 `ports/` 和 `adapters/` 下，命名可在实施时按项目惯例微调，职责不得扩张：

| 接口 | 最少职责 | 未接入行为 |
|---|---|---|
| CurrentActorPort | 从受信任的请求上下文获取当前用户 ID | 拒绝受保护入口，沿用未认证错误和 401 |
| UserFactsPort | 按 ID 获取当前角色事实；按角色集合获取用户 ID，用于日志权限查询 | 明确依赖不可用；不伪造用户、角色或空的成功结果 |
| JournalReportPort | 接收已提交日志的必要标识与原文，返回生成结果 | 使用既有生成失败响应，原文仍已提交 |

权限模块继续拥有 Role 与纯策略判断；不拥有 User 实体。CurrentActorPort 不接受客户端自报角色或用户 ID 作为可信身份。UserFactsPort 每次业务请求提供当前事实，保留管理员入口判定及现有权限规则。具体用户不存在使用现有不存在错误；依赖未接入使用既有内部错误边界并隐藏内部细节。

不采用硬编码默认管理员，也不保留仅为支持三模块而复制的密码、会话、账号持久化逻辑。测试使用显式测试配置注入替身，不允许随生产启动。

### 2. 替换日志查询与锁，保留数据库保障

JournalRepository 移除 `join User`。权限服务先通过 UserFactsPort 取得可见创建者集合，再将该集合、本人 ID 和全量可见标志放入数据库查询条件；分页、总数和绿墙统计均在同一权限条件下执行，禁止先分页后在内存过滤。集合为空时显式处理，避免错误的空 IN 查询。

JournalWriter 不再依赖锁用户行。保留 `(creator_id, business_date)` 唯一约束，使用 MySQL 原子插入/冲突占位与日志行锁，在同一独立事务内完成读取、更新或恢复。首次并发提交也必须收敛到同一行；本地 JVM 锁不能作为替代。原生 SQL 与 JPA 管理实体需保持一致，避免缓存旧值。

写入前校验权限和业务日期，获取锁后及最终写入前重核日期；失败回滚事务。已删除的今日日志恢复同一 ID、创建者和日期，仅更新原文与删除标志。历史日期、越权写入仍拒绝；Q80 并发恢复与首次并发创建都需真实 MySQL 验证。

### 3. 报告仅保留调用边界和响应 DTO

JournalService 先完成原文独立事务，再调用 JournalReportPort。默认适配器明确返回既有上游失败码，不访问网络、不存储报告、不自动重试。继续返回 Q81 外层失败状态与 `data.saved=true`、`journal`、`generation`；`generation.report` 在未接入时为空。

保留 `JournalSaveResult`、`ReportView`、`ReportContent` 仅作为兼容现有响应结构的 DTO，不能附带校验器、生成算法、报告仓储或报告端点。完整成功路径由未来报告模块适配，当前仅通过测试替身验证调用与错误传递。相比改掉公共响应结构，这样能减少联调破坏，同时不继续承担报告实现。

### 4. 文件处理清单

以下 Java 路径均相对于 `pandora_server/src/com/pandora/server/`；按当前文件职责确定，实施时逐项核对引用，不允许据此删除其他人的新增实现。

| 处理 | 文件 |
|---|---|
| 保留目标模块入口 | `controller/GoalController.java`、`JournalController.java` |
| 保留目标数据层并解耦用户 | `repositories/GoalRepository.java`、`GoalHomeRepository.java`、`GoalHomeSlotRepository.java`、`JournalRepository.java`、`RolePermissionRepository.java` |
| 保留目标模型及角色事实 | `schema/Goal.java`、`GoalHome.java`、`GoalHomeSlot.java`、`GoalState.java`、`Journal.java`、`Role.java`、`PermissionCriterion.java`、`PermissionOperation.java`、`PermissionResource.java`、`RolePermission.java` |
| 保留并按上述接口调整 | `services/GoalService.java`、`JournalAccess.java`、`JournalReader.java`、`JournalService.java`、`JournalWriter.java`、`PermissionEvaluator.java`、`PermissionRule.java`、`PermissionService.java`、`BusinessDate.java`、`ServerClock.java` |
| 保留目标请求与响应 | `requests/GoalHomeView.java`、`GoalHomeWrite.java`、`GoalView.java`、`GoalWrite.java`、`JournalDayCount.java`、`JournalSaveResult.java`、`JournalView.java`、`JournalWrite.java`、`PageResult.java`；以及上文说明的两个报告响应 DTO |
| 保留必要公共错误处理 | `BusinessException.java`、`GlobalExceptionHandler.java`、`ApiResponse.java`，仅保留三模块及接口失败边界需要的改动，实际目录沿用现有位置 |
| 撤回越界入口 | `controller/AuthController.java`、`ReportController.java` |
| 撤回越界数据层 | `repositories/AiReportRepository.java`、`AuthEventRepository.java`、`AuthSessionRepository.java`、`LoginGuardRepository.java`、`PasswordCodec.java`、`ReportAttemptRepository.java`、`UserRepository.java` |
| 撤回越界实体 | `schema/AiReport.java`、`AuthEvent.java`、`AuthSession.java`、`LoginGuard.java`、`ReportAttempt.java`、`User.java`、`UserStatus.java` |
| 撤回越界服务 | `services/AuthService.java`、`AiReportClient.java`、`ReportStore.java`、`ReportValidator.java` |
| 撤回不再使用的 DTO | `requests/CurrentUser.java`、`LoginRequest.java`、`LoginResult.java`、`ReportInput.java` |
| 保留并调整测试 | `tests/GoalMysqlTest.java`、`JournalMysqlTest.java`、`PermissionEvaluatorTest.java`、`RolePermissionMysqlTest.java`、`GlobalExceptionHandlerTest.java`、`ExceptionProbeController.java` |
| 撤回或缩为边界测试 | 删除 `tests/AuthMysqlTest.java`、`AiReportClientTest.java`、`ReportValidatorTest.java`；将 `ReportMysqlTest.java` 的日志保存/生成失败相关断言迁入日志边界测试，删除完整报告业务测试 |

非 Java 清单：

- `pandora_server/src/resources/db/migration/`：删除本轮 `V3__trusted_identity.sql`、`V7__ai_reports.sql`；保留 `V2__role_permissions.sql`、`V4__goals.sql`、`V5__goal_home.sql`、`V6__journals.sql` 的目标表。去除对 `app_user` 的外键，保留创建者字段、目标模块内部外键及唯一约束。迁移版本允许留空档，不为整齐重编号。V1 不变。
- `pandora_actions/lib/admin/admin_app.dart`、`pandora_actions/test/entrypoints_test.dart`：按本轮实现提交的前版本撤回登录相关改动；删除本轮新增 `lib/admin/admin_session.dart`、`lib/admin/pages/admin_login_page.dart`。逐块恢复，保留其他工作。
- `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 和 `pandora_actions/lib/core/api/generated/` 下 `openapi.enums.swagger.dart`、`openapi.swagger.chopper.dart`、`openapi.swagger.dart`、`openapi.swagger.g.dart`：通过项目生成流程更新，删除已撤回入口对应契约，保留三模块契约。
- `.env.example`：仅清理本轮越界实现引入或宣称已接通的配置说明；保留原有其他模块配置。`application.yml` 保留业务时区等三模块必要配置。
- `QUESTIONS.md`、Q80/Q81 已修订主规格、历史归档及 `next_work_prompt.md`、`outputs/`：保留已有内容。本次不重写主规格，不回改历史交付证据；实施后如需交接，仅追加当前状态说明。

新增文件仅限三个窄接口、明确失败的默认适配器、必要用户事实/调用 DTO，以及相应测试；不新增其他模块的表、控制器或服务实现。

## Risks / Trade-offs

- [默认环境无法完成受保护业务联调] → 明确标注依赖未接入；测试替身结果仅证明目标模块逻辑，不宣称完整系统可用。
- [去除用户表外键后无法由数据库保证用户存在] → 写入通过 UserFactsPort 校验；未来用户模块负责真实用户持久化接入，本轮不建影子用户表。
- [可见用户集合较大时查询成本上升] → 当前先采用最小集合接口及数据库过滤；若实测超过数据库参数限制，先反馈具体问题，不扩建用户目录系统。
- [迁移已在个人本地库应用] → 不直接修改该库的 Flyway 历史；使用隔离的新测试库验证。需要重建已有库时必须另行说明数据影响并获得授权。
- [撤回误伤已有工作] → 实施前记录工作区状态，以文件和补丁定位本轮新增内容，禁止整仓 reset 或直接覆盖当前文件为 HEAD。

## Migration Plan

1. 用户审阅后，记录现有未提交修改并按清单实施接口解耦与撤回；不 pull、merge、commit 或 push。
2. 在隔离 MySQL 数据库上从 V1 起执行剩余迁移，验证没有隐含用户/报告表依赖。
3. 测试三模块权限、分页统计、目标主页、日志并发、Q80/Q81 以及默认适配器失败行为。
4. 重新生成契约并运行必要后端/Flutter 检查；运行 OpenSpec 校验及差异检查。交付范围按文件清单复核，列出仍未接入的外部模块。
5. 如需回退，反向恢复本次实施补丁，保留 Q80/Q81 与其他原有修改；不操作共享库。本方案不包含部署。
