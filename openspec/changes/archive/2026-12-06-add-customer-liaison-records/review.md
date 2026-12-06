# Plan Review

## Review Record

- Change: add-customer-liaison-records
- Reviewer: Codex 父代理，独立审查 DSH 修订的计划。
- Access: read-only；仅写本 review.md。
- Reviewed plan: proposal.md、全部 specs 增量、design.md、test-plan.md；复核配套 tasks 的修订范围。包含书写人、倒序日期轴、居中日期与竖线缺口、收窄左栏，以及最新截图反馈：仅对接卡片的票券缺口固定在距顶部约 21 logical px，与日期头部对齐；正文展开和长姓名不改变缺口距顶位置。核对作者、字体及实际绘制路径的测试定位。
- Invalidation scope: Requirement、Scenario、design decision、测试定位或断言范围的语义变化需重新审查。
- Scope limit: 仅计划审查；卡片缺口固定顶部的实现、实际绘制几何及截图待验证，执行结果不写入本计划审查。

## Findings

### Blocking

无。

### Non-blocking

无。授权到期的跨 change 联验已在 test-plan Coverage note 明确保留，未削弱原到期场景。

## Verdict

VERDICT: APPROVE

## PR125 Follow-up Evidence

- 2026-12-05：处理 PR125（reviewer LinSui-dev）唯一 Request changes：`V62__customer_liaison.sql` 与 dev 已合入的 `V62__single_admin_account.sql` 撞号。
- 迁移文件已重命名为 `pandora_server/src/resources/db/migration/V63__customer_liaison.sql`，文件头版本注释同步为 V63；`V62__single_admin_account.sql` 保留，目录内不再有 V62 对接记录迁移。
- 同步更新版本引用：`proposal.md`、`design.md`（D-A4/D-A7）、`tasks.md` 1.1；测试代码未硬编码 V62，无测试 locator 需改。
- 前端定向验证：
  - `flutter test test/field/customers/customer_liaison_test.dart`：`+12: All tests passed!`
  - `flutter test test/api_field/customer_api_repository_test.dart`：`+9: All tests passed!`
  - `openspec validate add-customer-liaison-records --strict`：`Change 'add-customer-liaison-records' is valid`
  - 日志：`.cache/pr125-liaison-ui.log`、`.cache/pr125-liaison-api.log`
- DSH 完成修正时尚未执行 MySQL 验证；父代理随后启动独立 MySQL 8.4 容器 `pandora-liaison-review-mysql`，端口 `127.0.0.1:23306`，使用专用库 `pandora_liaison_review` 完成下述验证。
- 未改 `pandora_actions/pubspec.lock`（SHA256 保持 `1F720CE2FEE8224562530D26BF7C0778148C0A5B5AD62E08F02EF17BE30A6085`）、generated、其他后端代码、Jenkins/CI/部署；未 commit/push/archive。
- 父代理核验：已合入 `origin/dev` 的 `52b475d5`，保留单管理员迁移和自动合并后的 OpenAPI/客户端；对接迁移重编号前后仅版本注释变化，表结构及作者、日期时间轴实现保持原有内容。
- 后端实际打包：`mvnw.cmd -q -DskipTests package` 成功。
- 真实升级路径：独立空库先执行 V48，运行已有组织预检工具，再执行至 dev 的 V62；随后单独执行 V63。Flyway 记录 `62 / single admin account / success=1` 和 `63 / customer liaison / success=1`，V63 本次只应用一条迁移，`liaison` 表成功建立。日志：`.cache/pr125-migrate-v62.log`、`.cache/pr125-migrate-v63.log`。
- 后端实际测试：`PANDORA_MYSQL_TEST=true`，运行 `mvnw.cmd -q -Dtest=CustomerLiaisonMysqlTest,CustomerLiaisonHttpTest test`；MySQL 测试4项、HTTP测试5项，合计9项通过，0失败、0错误、0跳过。证据为本次 Surefire 报告与 `.cache/pr125-backend-tests.log`。
- 本轮临时 MySQL 容器已停止。父代理对本次 Request changes 的修复核验通过；PR待原审查者复审，未合入 dev。

## 最新 dev 同步核对（2026-12-06）

- 同步基线：`origin/dev` 的 `fc8dcec8`，包含 PR #123 员工树与首页资料入口；合并保留本分支对接记录实现及 V63 迁移，未改业务规则或界面布局。
- DSH 在现有实现会话继续核对，生成客户端与两份 OpenAPI 同时保留对接记录端点、作者字段和必填 `DepartmentListSummary.restrictedBusiness`；非集合 `DepartmentSummary` 仍只有三个归属字段。两份契约快照一致。
- 前端目标测试共 54 项通过：客户 API 9、对接记录 12、客户详情 8、人员查找 API 10、客户导航 2、人员查找页面 10、客户授权入口 3；相关目录定向 analyze 无问题。父代理逐文件核对执行副本与本分支源码一致。
- 本轮后端测试编译通过；`CustomerLiaisonHttpTest` 受 MySQL 环境开关约束，5 项跳过。本次同步未更改对接记录后端实现或迁移；此前真实 MySQL 与 HTTP 的 9 项执行记录保留在上一节。
- 本轮仅同步 feature 分支，不合入 dev，不新增对接意见。用户未提交的依赖锁修改由父代理临时保存，结束后恢复。

## 合入与归档核对（2026-12-06）

- LinSui-dev 已对 `c92fbcc6` 提交 APPROVED：复测真实 MySQL V62→V63 升级，以及对接记录 MySQL/HTTP 共 9 项通过、0 跳过。当前分支包含最新 dev `fc8dcec8`，无合并冲突。
- 最后接点复核：对接记录在分页与计数前调用客户详情共用的 `CustomerOperations.requireVisibleCustomer`，后续授权到期能力继续在该统一入口对接；作者展示不参与授权。V62 单管理员迁移与 V63 对接记录迁移同时保留。
- 保留 task 2.4 未勾选：人工撤销已测，到期联验等待 PR #124；其 V63 迁移须在集成时调整为后续可用版本，并处理 `CustomerDtos.java` 冲突，再验证到期后无需等待清理即可拒绝读取。本轮不混入 #124 实现，不将此联验记为完成。
- 按用户本轮归档并合入的指令，归档当前已批准范围；任务完成数保持 13/14，未完成联验同时保留于归档 tasks 和主规格 test-plan。原需求与场景保持完整。
- 同步 `backend--customer-liaison` 和 `frontend--field-customer-detail` 主规格及对应映射；沿用上一轮锁定依赖下 54 项前端目标测试通过的结果。本次仅归档和同步文档，不改产品代码。

VERDICT: APPROVE
