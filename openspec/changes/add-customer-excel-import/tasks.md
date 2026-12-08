# Tasks

> 本清单记录后续实施任务，全部未开始。实施以本轮独立复审通过的计划为准，旧版会员目录方案的审批不再适用。

## 0. 执行前置

- [ ] 0.1 实施前同步最新 origin/dev，在对应实施分支工作并保护已有未提交修改；验证：基线、分支与任务范围明确，不覆盖用户工作。
- [ ] 0.2 等待独立 reviewer 复审本简化计划并更新 review；验证：旧 APPROVE 已被失效标记，新的独立结论明确。未通过前不进入实现。

## 1. V65 迁移与退役

- [ ] 1.1 新增 V65：`customer` 增加 `membership_expires_on DATE NULL`、`benefits_returned_amount DECIMAL(18,2) NULL`、`activity_participation_count INT NOT NULL DEFAULT 0`、`no_win_count INT NOT NULL DEFAULT 0`、`source_order_at DATETIME(3) NULL`；不新增会员/关系表。验证：真实 MySQL 升级/全新建库列类型、可空性、默认值测试。
- [ ] 1.2 V65 先 `DROP TABLE customer_membership`，再 `DROP TABLE membership`；旧数据可弃，不迁移/备份/兼容。验证：新库和升级库两表不存在，客户/授权/对接/任务数据不变。
- [ ] 1.3 V65 删除 `role_permission` 中 `resource_name='memb'` 行；保留 `cust` 和其它矩阵。验证：`memb` 0 行，`cust` 既有五行不变，权限接口不再解析 `memb`。
- [ ] 1.4 V65 删除并重建 `ck_business_audit_target_present`：只额外放行 `CUSTOMER_IMPORT+CUSTOMER+target_id NULL+success`；其它成功空 target 拒绝；`AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`。验证：真实 MySQL CHECK 和 AuditAction 测试。
- [ ] 1.5 删除 membership/customer_membership 的实体、仓储、服务、DTO、控制器端点、审计快照构造和前端旧会员目录/关系 API 适配；历史审计 action/标签只读保留。验证：编译、OpenAPI 无旧端点、grep 无新增会员关系写入口。

## 2. 客户字段与权限

- [ ] 2.1 扩展客户 Create/Update DTO 与实体：会员到期日、权益已返金额、两个统计可按 `cust edit=mng` 正常创建/编辑；`sourceOrderAt` 仅只读返回/导入写入，普通写请求拒绝。验证：字段往返、金额字符串、日期 null、过期不自动失效、sourceOrderAt 只读。
- [ ] 2.2 更新客户详情投影：统计为基础字段；contact/address/notes 原 bool；到期日/返利仅 can_view_membership=true 出现，无 bool 时键不存在；删除 `membershipBenefits`。验证：HTTP 键裁剪 16 组合和普通关联只读。
- [ ] 2.3 更新客户列表/详情 APP：移除会员目录/关系列表和 `memb` 入口；详情展示/编辑会员日期、返利、统计；手工字段所有校验保留。验证：客户表单/详情/列表 widget 测试。

## 3. 导入预览、提交与审计

- [ ] 3.1 新增 `CustomerImportDtos` 与只读 `POST /api/customers/import/preview`：客户行只含 row/name/type/notes/expiry/amount/counts/sourceOrderAt；按 trim BINARY 精确名称查客户，0/1/多行分别 CREATE/比较/歧义；返回 UPDATE/SKIP/CONFLICT、matchedCustomerId、既有键/updatedAt、逐行 errors 和摘要。验证：preview 不写库、非创始人 403、同名歧义不选择。
- [ ] 3.2 实现判新：比较 `(membershipExpiresOn, sourceOrderAt)`，空日期最旧，日期优先、日期相同再比时间；入参更大整行更新、更小跳过、相同内容跳过、相同键不同内容冲突；不合并不同行。验证：文件内和库内同日期的正反用例。
- [ ] 3.3 实现 `POST /api/customers/import` 单事务提交：名称/键一致性、expectedCustomerId/updatedAt 复核，创建用服务端正常 ID、更新整行可导入字段、跳过不写；任一字段/歧义/同键冲突/预览变化/DB 失败全部回滚，返回 created/updated/skipped 计数与 skippedRows 明细。验证：真实 MySQL 全有或全无，跳过行号/姓名/原因逐一对应且无多余行。
- [ ] 3.4 保证导入不写联系方式/电话/地址；新客户普通类型、备注/联系方式/地址空；既有类型/备注未编辑省略并保留，主动编辑才写入，notes=null 清空；导入 DTO 不含序号、联系人、地址或会员动作。验证：未编辑、主动改值、清空备注三条提交路径及 contactName/contactPhone/address 始终不变。
- [ ] 3.5 一次导入一条 `CUSTOMER_IMPORT` 审计：targetType=CUSTOMER、targetId 空、created/updated/skipped 计数；成功同事务、失败独立事务，不调各自写审计的 create 门面。验证：审计行数、空 target CHECK、安全摘要。
- [ ] 3.6 导出 OpenAPI 并生成客户端；删除旧 membership/customer-membership 端点与 DTO；验证：契约只有客户导入和客户字段，无旧会员端点，sourceOrderAt 只读。

## 4. APP 导入与页面

- [ ] 4.1 用 `file_selector` 选文件，用纯 Dart OOXML 读取原始数字文本；只强制六个必需列，序号/会员备注/收货人/手机号/地址/其它订单列完全忽略，不因缺失或非法拒绝。验证：20 列真实 fixture、缺少必需列、无关列缺失/非法。
- [ ] 4.2 解析用户名称/会员到期日/权益已省金额/活动次数/未中奖次数/下单时间；金额/次数不经浮点，空日期为 null 并排前，下单时间 Asia/Shanghai 墙钟转 UTC sourceOrderAt；无序号/ID 绑定。验证：金额/日期/墙钟/非法值测试。
- [ ] 4.3 实现同名选新和行级冲突：到期日优先、相同再比下单时间、完全相同折叠、同键不同内容保留冲突；所有有效行 included，X 才排除；不拼接、不静默选择。验证：同文件和跨库同名比较测试。
- [ ] 4.4 实现紧凑草稿：名称/类型/备注/到期日/返利/统计/只读下单时间；单元格编辑；默认普通 + 空备注，既有回填；无序号/联系方式/地址/会员名称列。验证：字段、编辑、默认、只读时间、4px 密集布局。
- [ ] 4.5 首列仅 X，4px、无可见小字、tooltip/语义/命中≥28；唯一匹配客户整行浅绿、未匹配无特殊色；无会员三色/绑定/目录。验证：图标、行色、X 排除和恢复。
- [ ] 4.6 接入 preview/commit：展示 CREATE/UPDATE/SKIP/CONFLICT 和错误；提交只发 included 行；成功显示 created/updated/skipped 摘要并刷新；失败保留草稿和 X；退出/换账号关闭，迟到结果不显示。验证：成功摘要、冲突/失败、会话边界。
- [ ] 4.7 移除旧会员目录/关系页面和 API；客户列表仅新客户/导入动作；客户详情显示会员日期/返利并按 bool 隐藏；四项授权保留。验证：非创始人无入口、无会员动作、详情 gating。

## 5. 回归与交付

- [ ] 5.1 新增/更新 `CustomerImportMysqlTest`/`CustomerImportHttpTest`，覆盖 preview 不写、判新优先级、同名歧义、同键冲突、类型/备注省略保留与主动改值/清空、contact/address 保留、正常 ID、摘要计数与 skippedRows 逐行原因、CHECK 空 target 和权限；验证：真实 MySQL 测试通过。
- [ ] 5.2 新增/更新 `RolePermissionMysqlTest`、`CustomerHttpTest`、迁移测试：cust 矩阵保留、`memb` 移除、两表不存在、sourceOrderAt 只读、过期日期可读；验证：真实 MySQL 与权限测试通过。
- [ ] 5.3 新增/更新 `customer_import_test.dart`、`customer_forms_test.dart`、`customer_detail_page_test.dart`、列表和审计测试：六必需列、20 列 fixture、同名判新、X、行色、摘要、历史会员标签；验证：`flutter test` 目标测试通过。
- [ ] 5.4 执行 `pandora_server\mvnw.cmd test`（按仓库 MySQL 开关）、`flutter analyze`、目标 `flutter test`；验证：真实执行通过，不伪造结果。
- [ ] 5.5 执行 `openspec validate "add-customer-excel-import" --type change --strict --no-interactive` 与 `git diff --check`；验证：退出码 0；任务按实际完成情况勾选，测试记录与真实执行结果一致。
- [ ] 5.6 机械核对无订单/导入任务/批次系统/UUID/备份/回退/额外 SPEC 检查器；无序号 ID 绑定、无 client 会员目录、无 `memb`、无 `source_order_at` 之外时间元数据；验证：迁移、源码、契约和文件清单。

## Workflow follow-up

- 独立复审通过前不得 apply；用户截图/验收通过前不得 commit、push 或归档。
- 官方 sync/archive 使用 `.openspec.yaml` 的 `retire_capabilities: true` 退役 `backend--membership`、`backend--customer-membership` 并删除主规格；历史审计只读保留。
- 当前规划 V65，实施时再核最新迁移号；不修改已执行迁移或历史归档。
- 归档同步时手动更新主规格 `frontend--field-customer-list/spec.md` 的 Purpose 为“APP 客户列表从我的页进入，承载服务端授权后的客户摘要与创始人的新建、资料维护和 Excel 导入入口，保持既有五个底部栏目以及分页和失败反馈方式。”；官方 requirement 同步不替换 Purpose。
