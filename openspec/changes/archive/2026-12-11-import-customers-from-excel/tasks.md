# Tasks

> 本地入口、文件选择、解析校验和只读草稿可先实施（D5）。涉及 A 客户模型或最终导入的任务，必须在 A `simplify-customer-membership-model` 完成并验收后实施。实施以 APPROVE 的 review 和当前计划为准。

## 1. V66 元数据与审计基础设施

- [x] 1.1 确认 A 已按 tasks 完成并验收（V65 四列、两表 DROP、`memb`/会员审计清理），在最新基线上新增 V66：仅增加 `customer.source_order_at DATETIME(3) NULL`（UTC 毫秒、只读导入元数据），不重复 A 的四列，不建会员/订单/导入任务表。验证：真实 MySQL 升级/全新建库断言 `source_order_at` 类型、可空性正确，A 的四列和两表状态不变且无重复列；映射：backend--customer / 客户源订单时间只读元数据 / sourceOrderAt 只读。
- [x] 1.2 V66 删除并重建 `ck_business_audit_target_present`，只额外放行 `CUSTOMER_IMPORT+CUSTOMER+target_id NULL+success`；定义 `AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`。验证：真实 MySQL CHECK 只放行该组合、其它成功空 target 继续拒绝，`AuditAction.CUSTOMER_IMPORT.targetRequired=false`；映射：backend--admin-audit-log / 客户批量导入一次终态审计 / 其它成功空目标仍拒绝；backend--admin-audit-log / 系统日志记录成功与失败的业务写入 / 创建失败不伪造目标 id。

## 2. 服务端导入预览、提交与审计

- [x] 2.1 新增 `CustomerImportDtos` 与只读 `POST /api/customers/import/preview`，按 design D7 的 request/response JSON 实现 `row/status/matchedCustomerId/existing/errors/summary`；按 `WHERE BINARY TRIM(name) = BINARY :trimmedName` 匹配 0/1/多行，多行返回逐行 `CONFLICT`，不任选不合并；仅创始人可用，preview 不写库。验证：`CustomerImportMysqlTest.java::创建更新跳过摘要`、`同名歧义与二进制精确比较` 和 `CustomerImportHttpTest.java::非创始人预览与提交403` 通过；映射：backend--customer-import / 创始人只读导入预览 / 创始人预览创建、更新、跳过和歧义；backend--customer-import / 创始人只读导入预览 / 非创始人预览拒绝。
- [x] 2.2 实现同名判新：比较 `(membershipExpiresOn, sourceOrderAt)`，到期日优先、空日期最旧、日期相同再比下单时间；入参更大整行更新、更小跳过、同键同内容跳过、同键不同内容逐行冲突；不拼接不同源行。验证：`CustomerImportMysqlTest.java::到期日优先且整行更新`、`空日期排序与同键冲突` 通过；映射：backend--customer-import / 同名判新与整行更新 / 到期日优先于下单时间；backend--customer-import / 同名判新与整行更新 / 空到期日与同键冲突。
- [x] 2.3 实现 `POST /api/customers/import` 单事务提交：按 design D7 使用 `expectedCustomerId/expectedCustomerUpdatedAt` 复核预览目标，创建用服务端正常 ID、更新整行可导入字段、跳过不写；返回 created/updated/skipped 和 `skippedRows:[{row,name,reason}]`，失败按 `error.fields[rows.{row}.{field}]` 定位且不返回完整草稿；任一字段/歧义/同键冲突/预览变化/DB 失败全部回滚。验证：`CustomerImportMysqlTest.java::创建更新跳过摘要`、`任一行失败整单回滚` 通过；映射：backend--customer-import / 导入全有或全无 / 创建、更新和跳过一次提交；backend--customer-import / 导入全有或全无 / 任一失败整单回滚。
- [x] 2.4 收紧字段写入边界：新客户普通类型、备注/联系方式/地址为空；既有客户类型/备注未编辑时请求省略并保留旧值，显式 `notes=null` 清空，主动编辑后同键实际内容不同仍冲突；导入 DTO 不含 contact/address、序号或会员动作，任何源列都不清空既有联系方式/地址/备注。验证：`CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`、`同名歧义与二进制精确比较`、`existingTypeAndNotesApplyOnlyWhenEdited` 通过；映射：backend--customer-import / 客户名称与字段写入边界 / 新客户默认与既有资料保留；backend--customer-import / 客户名称与字段写入边界 / 同名歧义与精确比较；backend--customer-import / 客户名称与字段写入边界 / 既有类型与备注主动编辑。
- [x] 2.5 实现一次导入一条 `CUSTOMER_IMPORT` 审计：targetType=CUSTOMER、targetId 空、created/updated/skipped 有界摘要；成功与业务同事务，失败在原事务回滚后独立追加，不调用各自写审计的 create 门面；同步更新既有审计测试的导入只读、未认证和失败断言。验证：`CustomerImportMysqlTest.java::创建更新跳过摘要`、`任一行失败整单回滚`、`审计CHECK仅放行导入空目标` 与 `AuditTrailMysqlTest`/`AuditFailureMysqlTest` 相关用例通过；映射：backend--admin-audit-log / 系统日志记录成功与失败的业务写入 / 不同职位和入口的成功写入、已认证失败写入产生失败记录、读取不产生系统日志、登录、未认证与自动 AI 不产生系统日志、创建失败不伪造目标 id；backend--admin-audit-log / 客户批量导入一次终态审计 / 成功导入一条审计、失败导入独立留痕。
- [x] 2.6 导出 OpenAPI 并生成客户端：加入 `sourceOrderAt` 只读字段和导入 preview/commit 契约，普通 create/PATCH 不接受该字段；验证：契约生成成功、普通写带 `sourceOrderAt` 返回 `VALIDATION_FAILED` 并定位字段，导入后读取 UTC 毫秒且不能改写，契约无旧会员端点；映射：backend--customer / 客户源订单时间只读元数据 / sourceOrderAt 只读。

## 3. APP 导入

- [x] 3.0 先交付创始人页眉入口、文件选择和只读本地校验页。验证 `customer_import_test.dart::独立导入入口与本地草稿` 覆盖非创始人无入口、无预览/入库操作以及权限变化后丢弃迟到的选择或解析结果。完整入口集成与 A 同名用例变更仍由 3.5 承接。

- [x] 3.1 仅新建 `customer_import.dart`（解析/判新/模型），用 `file_selector` 选择单个 `.xlsx`、只读第一个工作表，直接读 OOXML 原始数字文本；只强制六个必需列，序号/会员备注/收货人/手机号/地址/其它订单列完全忽略；解析金额、次数、到期日、Asia/Shanghai 下单时间并做行级校验。验证：`customer_import_test.dart` 的 `六必需列忽略无关列`、`缺少必需列不生成草稿`、`精确金额空日期与UTC墙钟`、`非法必需值阻断行` 通过；映射：frontend--field-customer-list / 创始人客户 Excel 导入入口与必需列 / 选择含六必需列的合法文件；frontend--field-customer-list / 创始人客户 Excel 导入入口与必需列 / 缺少必需业务列；frontend--field-customer-list / 精确解析与客户固定映射 / 精确金额、空日期与墙钟；frontend--field-customer-list / 精确解析与客户固定映射 / 非法必需值阻断了行。
- [x] 3.2 在 `customer_import.dart` 内实现同名选新和行级冲突：到期日优先、日期相同再比 sourceOrderAt、完全相同折叠、同键不同内容保留冲突；不拼接、不静默选择，不引入序号/ID 绑定。验证：`customer_import_test.dart::同名到期日优先`、`同键冲突与完全相同折叠` 通过；映射：frontend--field-customer-list / 同名判新与行级冲突 / 到期日优先；frontend--field-customer-list / 同名判新与行级冲突 / 同键不同内容与完全相同。
- [x] 3.3 仅新建 `customer_import_page.dart`（草稿/编辑/preview/commit），实现紧凑草稿、单元格编辑、新客户普通/null 默认、既有类型/备注回填、只读下单时间；首列仅 X，4 logical px、无可见小字、tooltip/读屏语义，唯一匹配整行浅绿；所有有效行默认 included，点击 X 才可排除，只限定这两个新增的导入业务手写源文件，生成代码与测试按既有流程维护。验证：`customer_import_test.dart::草稿字段默认与单元格编辑`、`默认included与X排除`、`X图标与客户匹配行色`、`首列X无小字但语义完整` 通过；映射：frontend--field-customer-list / 同名判新与行级冲突 / 默认 included 与 X 排除；frontend--field-customer-list / 紧凑草稿与客户匹配状态 / 单元格编辑与默认值；frontend--field-customer-list / 紧凑草稿与客户匹配状态 / X 图标与客户匹配行色；standard--frontend-visual-style / 客户导入草稿首列图标不显示常驻小字 / 草稿首列图标有语义无小字。
- [x] 3.4 接入 preview/commit 页面：只发 included 行，展示逐行 CREATE/UPDATE/SKIP/CONFLICT 和错误，成功显示真实 created/updated/skipped 摘要并清空刷新列表；失败保留草稿、X 和错误，退出/换账号关闭，迟到 picker/preview/提交结果不显示。验证：`customer_import_test.dart::创建更新跳过摘要`、`冲突失败保留与迟到隔离` 通过；映射：frontend--field-customer-list / 预览提交与创建/更新/跳过恢复 / 创建、更新、跳过摘要；frontend--field-customer-list / 预览提交与创建/更新/跳过恢复 / 冲突或失败保留。
- [x] 3.5 在客户列表为创始人增加「导入」入口，并更新 A 的同一个 `customer_list_page_test.dart::创始人新建与管理员只读`：把“无导入”断言改为“有导入”，保留资料维护、无会员目录和管理员只读；不新增另一个相反断言的测试；同时回归 `customer_list_page_test.dart::列表失败分页与搜索`，不改导入外的列表反馈。验证：两个同名/既有列表测试通过，非创始人无导入入口；映射：frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；frontend--field-customer-list / 客户列表与创始人动作 / 列表失败分页与搜索。
- [x] 3.6 更新管理端审计动作中文标签和筛选：新增 `CUSTOMER_IMPORT=客户批量导入`，历史 `CUSTOMER_MEMBERSHIP_ADD/REMOVE`、`MEMBERSHIP_CREATE/UPDATE` 标签只读保留，未知码原样，空 target 不渲染伪造客户/批次链接。验证：`audit_models_test.dart::CUSTOMER_IMPORT与历史会员标签`、`admin_audit_controller_test.dart::批量导入动作筛选与空目标展示` 通过；映射：frontend--admin-operation-audit / 已知日志动作的中文映射 / 现有动作码完整映射；frontend--admin-operation-audit / 已知日志动作的中文映射 / 批量导入动作可筛选。

## 4. 回归与交付

- [x] 4.1 执行 B 的完整服务端回归：`pandora_server\mvnw.cmd test`（按仓库 MySQL 开关），确认 A 的四列/两表/`memb` 未重复添加或复活，导入 preview/commit/审计测试真实通过。验证：真实 MySQL 测试通过，不伪造结果；映射：backend--customer-import / 导入全有或全无 / 创建、更新和跳过一次提交；backend--admin-audit-log / 客户批量导入一次终态审计 / 成功导入一条审计。
- [x] 4.2 执行 `flutter analyze`、`flutter test test/field/customers test/admin/audit` 的 B 目标测试和全量相关测试；验证：同类测试真实通过，导入入口只在创始人出现；映射：frontend--field-customer-list / 预览提交与创建/更新/跳过恢复 / 创建、更新、跳过摘要；frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；frontend--admin-operation-audit / 已知日志动作的中文映射 / 现有动作码完整映射。
- [x] 4.3 执行 `openspec validate "import-customers-from-excel" --type change --strict --no-interactive` 与 `git diff --check`，并机械核对：V66 只补 `source_order_at`，不重复 A 四列；不复活 membership/`memb`/会员审计；无订单/导入任务/批次表/UUID/备份/兼容/额外检查器/CI；导入业务手写源文件只新增 `customer_import.dart`、`customer_import_page.dart` 两个文件。验证：命令退出码 0，迁移/源码/契约/文件清单一致；映射：backend--customer / 客户源订单时间只读元数据 / sourceOrderAt 只读；frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；standard--frontend-visual-style / 客户导入草稿首列图标不显示常驻小字 / 草稿首列图标有语义无小字。

## Workflow follow-up

- A 在 A-only 基线独立验收，保留其无导入测试。B 的本地入口和解析校验可先做，V66、完整导入和 3.5 在 A 验收后实施。B 的官方 sync/archive 必须在 A 成功同步主规格后执行。
- 产品界面经用户截图/验收通过后提交；保留用户已有未提交修改，依赖锁文件随正式依赖变更更新，主规格按下述流程同步与归档。
- apply 后使用官方 `openspec-verify-change` 工作流；不创建 Anvil verify artifact，不把执行结果写入 test-plan。
- verify 通过后走官方 sync/archive；B 无 retire 标记，sync 成功后对 B 影响的 `backend--customer`、`backend--admin-audit-log`、`backend--customer-import`、`frontend--field-customer-list`、`frontend--admin-operation-audit`、`standard--frontend-visual-style` 运行 `anvil-test-plan`，新增 `backend--customer-import` 主规格后再创建其 sidecar；shared sidecar 以 A 最终内容加 B 为准。sync 失败、取消或跳过时不得写 future mapping。
- 同步主规格时更新 `frontend--field-customer-list` Purpose 第二步：在新建、资料维护后增加 Excel 导入；官方 requirement 同步不替换 Purpose。
- 旧 `add-customer-excel-import` 由父代理在确认无损后按“被替代计划”归档并 skip 主规格同步；本 change 不执行该归档，也不使用旧计划的过时命令。
- 实施中若需改 requirement、scenario、design 决策、测试映射、locator、Assertion scope 或 Coverage note，停止并重新 review；不得先改代码再放宽测试。
