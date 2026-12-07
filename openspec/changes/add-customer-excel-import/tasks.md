# Tasks

> 本清单全部未开始。独立计划复审通过后再进入实现；本轮仅调整计划，不代替实施。

## 0. 执行前置

- [ ] 0.1 实施前同步最新 origin/dev，在对应实施分支工作并保护已有未提交修改；验证：工作基线、分支及任务范围明确，不覆盖用户锁文件或其它工作。
- [ ] 0.2 取得独立计划复审结论；验证：review 无 blocking findings 且结论为 APPROVE。未通过前不进入实现。

## 1. V65 数据迁移与模型

- [ ] 1.1 新增 V65 前向迁移：`customer` 增加 `activity_participation_count`、`no_win_count`；`customer_membership` 增加 `expires_on DATE`、`benefits_saved_amount DECIMAL(18,2)`；删除 `membership.benefits_content`；不新增额外时间列。验证：真实 MySQL 升级/全新建库测试断言列、类型、可空性和旧列不存在。
- [ ] 1.2 V65 先 `TRIM(name)` 归一化/检查存量重名，再将 `membership.name` 改为 `VARCHAR(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_as_cs NOT NULL` 并加唯一索引；存量重名明确失败并报告，不自动合并；验证：大小写/重音/首尾空白/64/65 边界及正常重名 409。
- [ ] 1.3 V65 删除并重建 `ck_business_audit_target_present`，只额外允许 `action_code='CUSTOMER_IMPORT' AND target_type='CUSTOMER' AND target_id IS NULL AND success=TRUE`；其他非 GOAL_HOME 成功空 target 继续拒绝；`AuditAction.CUSTOMER_IMPORT(CUSTOMER,false)`，同步 `AuditAppender` 注释/校验；验证：真实 MySQL CHECK 与 AuditAction 测试。
- [ ] 1.4 将 `customer_user`、`customer_task`、`liaison`、`customer_membership` 的真实 customer 外键改为 `ON DELETE RESTRICT ON UPDATE CASCADE`：`fk_customer_user_customer`、`fk_customer_task_customer`、`fk_liaison_customer`、`fk_customer_membership_customer`；验证：绑定替换后 `liaison` 等四类关系 customer_id 级联、关系 id/正文/授权/任务不变，非绑定新客户不触发级联。
- [ ] 1.5 更新 `Customer`、`CustomerMembership`、`Membership` 实体/仓储/DTO：统计字段为基础客户字段，expiresOn 为 LocalDate，金额为 BigDecimal 字符串；删除权益正文；更新 schema contract 字段映射测试；验证：编译、实体字段对应、无 `benefitsContent/benefits_content` 残留（V65 DROP 除外）。
- [ ] 1.6 Purpose 文档：官方 sync 不会改 Purpose；在实施/归档阶段只修正 `backend--customer-membership`（关系已含日期/金额、非四列）与 `backend--membership`（不再含权益正文）两处 Purpose，不改写历史或无关描述；验证：Purpose 与最终 requirement 一致。

## 2. 后端客户/会员投影

- [ ] 2.1 更新客户详情/列表投影：统计字段按基础字段返回；`membershipBenefits` 返回会员名称、到期日、权益已省金额和更新时间，不返回权益正文/合同/资格；验证：`backend--customer` 字段裁剪测试，普通有权限用户可见统计/日期/金额，地址/备注仍按 bool。
- [ ] 2.2 更新会员目录请求/响应和当前会员读取：名称唯一、无权益正文；手工增删不写日期/金额；过期日期仍可读，无自动删除/停用/屏蔽/通知。同步 `AuditSnapshots.customerMembership` 白名单中的日期、金额并清除权益正文引用；更新现有 `tests/CustomerTest/CustomerMembershipAuditTest.java`。验证：唯一冲突、六字段、过期读取及会员审计字段断言。
- [ ] 2.3 确认普通客户编辑不扩张统计或导入写入范围；验证：普通 PATCH 后统计字段保持，导入不是授权旁路。

## 3. 后端 preview／原子导入／审计

- [ ] 3.1 新增 `CustomerImportDtos` 与只读 `POST /api/customers/import/preview`：接收稳定原 Excel 行号、精确字符串 ID/金额和全部映射字段；序号预留 targetCustomerId、expectedCustomerUpdatedAt、会员动作/目标/expectedUpdatedAt；校验必需字段、序号、会员、关系与 preview 目标；按行返回 errors；不写任何表，非创始人 403。
- [ ] 3.2 实现 `POST /api/customers/import` 全有或全无：新客户以序号显式 ID 插入；匹配客户更新；绑定客户在序号空闲、目标有效且用户选择时，用事务 native UPDATE 替换主键并在同事务失效/清理 Hibernate 持久化上下文，禁止改受管实体 id；不按任何库内时间比较。验证：四类引用真实级联、历史审计快照不回写、无旧 ID 脏写回。
- [ ] 3.3 实现会员解析：trim + `utf8mb4_0900_as_cs` 精确同名；同批新名称共享一次定义；唯一同名挂接/更新；空名称无动作，非空名称仅改目标关系，两者都不删除其它既有会员关系；到期日与金额取本次最新行。验证：已有甲乙后导入丙或更新甲、同批共享、空名称、大小写/重音/空白、过期可读。
- [ ] 3.4 保证显式 ID 插入及 PK 替换使用 InnoDB 原生自增计数器，不在运行时执行 ALTER/其它 DDL；验证：绑定高序号后下一次普通新建 ID 更大，无 external_id 或计数器维护 DDL。
- [ ] 3.5 增加一次导入一条 `CUSTOMER_IMPORT` 审计：targetType=CUSTOMER、targetId 为空、只含创建/更新/绑定/会员计数与序号范围；成功同事务、失败回滚后独立事务，不调会各自写成功审计的现有 create 门面；验证：一次请求一条，CHECK 只放行导入空目标。
- [ ] 3.6 导出 OpenAPI 并重新生成客户端；验证：ID/金额为字符串、日期为 `YYYY-MM-DD`、无时间比较字段，契约与实现同源。
- [ ] 3.7 在共享动作枚举与管理端审计动作筛选/标签补 `CUSTOMER_IMPORT = 客户批量导入`；APP 无审计页时不新增页面，若读取共享枚举则复用同标签；验证：动作码、筛选和 label 映射。

## 4. APP 解析与草稿

- [ ] 4.1 使用 `file_selector` 选文件，并用纯 Dart OOXML 读取原始数字文本；只强制 10 个映射字段 + 下单时间共 11 个必需列，忽略无关/缺失/空订单列；序号、金额、次数、时间不先转 double；验证：完整 20 列 fixture、大整数 ID、精确金额、墙钟只用于本次选新、非法数字、缺少必需列。
- [ ] 4.2 实现序号选重和行级冲突：不同时间取更晚整行；完全相同行折叠；同时间不同数据/缺失时间保留冲突且默认 included，用户可编辑时间或 X 排除；客户和会员三字段只取保留行；不保存/提交下单时间；验证：`frontend--field-customer-list / 序号选重与行级冲突` 和提交最新行。
- [ ] 4.3 实现紧凑草稿：所有要求字段、点击单元格原地编辑、新客户默认普通/备注空、既有类型备注回填；行初始 included=true，X 只有点击才排除；首列图标 4px 并排、无可见小字、仅 tooltip/语义；验证：默认 included、编辑、图标间距/命中/无小字。
- [ ] 4.4 实现三会员格状态色：每行名称/到期日/金额三格同色，三行分别新定义黄/自动绑定蓝/更新绿；三会员格优先于整行浅绿；不增加颜色说明列/状态列，tooltip/语义表达；验证：每行同色、三行三色、非会员格行绿。
- [ ] 4.5 接入 preview/提交：只发 included 行；序号主键/绑定目标/会员状态变化阻止静默提交；成功显示创建/更新/绑定摘要并刷新；失败保留草稿与排除/绑定；验证：最新行写入、成功刷新、失败/迟到隔离。
- [ ] 4.6 接入入口、会话边界和会员目录/详情：仅创始人导入入口；`SessionBoundRoute` + `SessionGate`；会员目录移除权益正文并保持唯一名称；详情显示到期日/金额；验证：非创始人、退出换账号、目录 64/重名边界、详情只读分组。

## 5. 回归与交付验证

- [ ] 5.1 新增/更新 `CustomerImportMysqlTest`/`CustomerImportHttpTest`，覆盖 preview 不写、全有或全无、真实 `liaison` 等四类 CASCADE、native PK 替换、InnoDB 自增、会员共享/空名称/其它会员保留/大小写重音、审计 CHECK 空 target 和权限；更新 `tests/CustomerTest/CustomerMembershipAuditTest.java` 的日期/金额及无权益正文断言。验证：真实 MySQL 测试通过，不 mock DB 约束。
- [ ] 5.2 新增/更新迁移测试，覆盖 V65 只放行 `CUSTOMER_IMPORT/CUSTOMER` 空 target、存量会员重名升级失败、正常唯一冲突；不创建运行时多重同名 DB 状态。
- [ ] 5.3 新增/更新 `customer_import_test.dart`、会员/客户详情测试、`audit_models_test.dart` 和审计筛选测试；验证：完整 20 列映射、三行三色、三格同色、默认 included、`flutter test` 目标测试通过。
- [ ] 5.4 执行 `pandora_server\mvnw.cmd test`（按仓库 MySQL 开关）、`flutter analyze`、目标 `flutter test`；验证：真实执行通过，失败先修复，不伪造结果。
- [ ] 5.5 执行 `openspec validate "add-customer-excel-import" --type change --strict --no-interactive` 与 `git diff --check`；验证：退出码 0，场景映射完整；交付时按实际完成情况勾选任务，test-plan 仅在测试定位与断言确认后勾选，运行结果单独如实记录。
- [ ] 5.6 机械核对无订单表/OSS/导入任务表/批次系统/UUID 令牌/备份/兼容回退/额外 SPEC 检查器；无时间比较字段/运行时 DDL；验证：迁移、源码、契约和文件清单无这些内容。
- [ ] 5.7 核对金额只走十进制字符串/BigDecimal/DECIMAL，ID 只走精确字符串/long，日期走 DATE/LocalDate，下单时间只在草稿；验证：跨时区与精度测试。

## Workflow follow-up

- 同一独立 reviewer 复审通过前不得 apply；用户截图/验收通过前不得 commit、push 或归档。
- 实际迁移编号以实施时最新版本为准（当前规划 V65）；不得修改已执行迁移。
- PR124 已合入 dev；本变更不处理其分支，不 checkout 或覆盖用户工作区。
- 不新增未被需求要求的任务表、备份、回退或工程决策问题。
