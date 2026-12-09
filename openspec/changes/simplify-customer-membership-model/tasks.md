# Tasks

> 全部未开始，完成一项才勾选一项。实施以已 APPROVE 的 review 与当前 proposal/specs/design/test-plan 为准；若计划语义变化，先停止并重新 review。

## 1. V65 迁移与会员表退役

- [ ] 1.1 在最新 `origin/dev` 基线上工作并保护已有未提交修改；新增 V65：`customer` 增加 `membership_expires_on DATE NULL`、`benefits_returned_amount DECIMAL(18,2) NULL`、`activity_participation_count INT NOT NULL DEFAULT 0`、`no_win_count INT NOT NULL DEFAULT 0`；customer 仅新增四列，customer_user 新增两个非空默认 false 的统计查看 bool，保留已有关系及原四组授权；不新增 `source_order_at`、导入表或新会员表。验证：真实 MySQL 升级/全新建库断言四列类型、可空性和默认值，并断言无 `source_order_at`、两项新增查看 bool 默认 false；映射：backend--customer / 客户会员日期、权益返利与统计字段 / 正常维护会员日期、返利与统计；standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户当前会员关系物理删除。
- [ ] 1.2 V65 先 `DROP TABLE customer_membership`，再 `DROP TABLE membership`；旧数据可弃，不迁移、不备份、不保留兼容读取。验证：新库和升级库两表不存在，`customer`、`customer_user`、`customer_task`、`liaison` 和既有审计保留；映射：standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户当前会员关系物理删除。
- [ ] 1.3 V65 删除 `role_permission` 中 `resource_name='memb'` 行，保留 `cust` 和其它矩阵；更新权限测试。验证：`memb` 为 0 行、`cust` 既有矩阵不变，接口不再解析 `memb`；映射：backend--role-permission / 客户权限矩阵增量 / 五职位矩阵与组织层级隔离；backend--role-permission / 劳动合同权限矩阵增量 / 劳动合同五职位矩阵。
- [ ] 1.4 删除 membership/customer_membership 的服务端 API、DTO、实体、仓储、服务、控制器端点和会员审计新增写入口；历史 `CUSTOMER_MEMBERSHIP_ADD/REMOVE` 记录、标签和详情只读保留。验证：编译、OpenAPI 无旧会员端点、grep 无新增会员关系写入口、旧关系路由 404；审计 REMOVED 由官方 verify 核对（test-plan 无新增场景）；映射：standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户当前会员关系物理删除。

## 2. 客户字段、投影与授权

- [ ] 2.1 扩展客户 Create/Update DTO 与实体，使会员到期日、权益已返金额和两个统计可经 `cust edit=mng` 正常创建/编辑；A 不增加 `sourceOrderAt` 字段或普通写接受路径。验证：`CustomerHttpTest.java::客户会员日期返利统计手工往返` 覆盖非负十进制字符串金额的 16 位整数合法、17 位整数/负数/超过2位小数拒绝、DATE/null、过期日期可读、六项授权不因到期改变且无自动副作用，不新增独立会员身份字段；映射：backend--customer / 客户会员日期、权益返利与统计字段 / 正常维护会员日期、返利与统计。
- [ ] 2.2 更新客户详情/列表投影：id/name/customerType 保持基础字段，两个统计分别按新增 bool 裁剪（未授权键不存在），同步 `CustomerUserGrantSnapshot`、其仓储标量查询及 `CustomerOperations.project` 的任务内客户投影，contact/address/notes 保持原 bool，`membershipExpiresOn` 与 `benefitsReturnedAmount` 仅在 `can_view_membership=true` 时出现，删除 `membershipBenefits`。验证：`CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`、`逐组字段含会员日期返利与统计` 及 `CustomerPermissionMysqlTest.java::撤销后分页与详情一致`；映射：backend--customer / 客户范围与字段裁剪 / 创始人全量且普通关联只读；backend--customer / 客户范围与字段裁剪 / 逐组字段不泄露；backend--customer / 客户范围与字段裁剪 / 撤销后分页与详情一致。
- [ ] 2.3 更新 `backend--customer-user` 共用有效授权谓词的旧会员列表表述，并把原会员读取测试改写为客户会员字段读取；保持任务客户候选/绑定/创建和客户目录/详情同源谓词。验证：`CustomerUserRevokeAtMysqlTest.java::membershipReadRejectsWithoutGrant`（改写后）返回 403 且不泄漏日期/金额，`customerDirectoryAndDetailCollapseImmediately` 与 `CustomerTaskMysqlTest` 的候选/绑定/整单回滚用例通过；映射：backend--customer-user / 共用有效授权谓词 / 客户目录与详情即时收束；backend--customer-user / 共用有效授权谓词 / 任务候选、绑定与创建任务；backend--customer-user / 共用有效授权谓词 / 会员读取与过期授权。
- [ ] 2.4 导出 OpenAPI 并生成客户端：加入四个客户字段，删除 membership/customer-membership 端点与 DTO，A 的契约不出现 `sourceOrderAt`。验证：契约编译与生成成功、无旧会员端点、字段往返和键裁剪与 2.2 一致；映射：backend--customer / 客户范围与字段裁剪 / 逐组字段不泄露；standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户当前会员关系物理删除。

- [ ] 2.5 扩展 customer_user 实体、授权 Create/Update/读取 DTO、OpenAPI 及客户端为六项 bool；保留原四组，新增 `canViewActivityParticipationCount` 与 `canViewNoWinCount`，各自默认 false；原有关系读取新增值为 false，不重建授权。运行 `CustomerUserAccessHttpTest.java::统计权限默认关闭与分别维护` 及现有授权回归；映射：backend--customer-user / 显式授权与字段查看范围 / 新统计开关默认关闭且独立维护，以及该要求保留的全部原场景。

## 3. APP 客户列表与详情

- [ ] 3.1 移除 APP 会员目录入口、会员关系列表/增删页面和旧会员 API 适配；客户列表只保留新建客户和点击客户行进入详情后的资料手工维护，不增加导入入口。更新 `customer_list_page_test.dart::创始人新建与管理员只读`，明确断言无会员目录、无导入、管理员只读和 total 服务端；验证：该测试通过；映射：frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；frontend--field-customer-list / 客户列表与创始人动作 / 列表失败分页与搜索。
- [ ] 3.2 更新客户详情：展示/原位编辑会员到期日、返利和两个统计，删除 `membershipBenefits` 关系列表，保留六项授权 bool 和既有边界校验；会员身份只由到期日派生，复用 `BusinessTime.today(clock)` 取得业务日，给客户端模型增加 `isMemberOn(业务日期)` 纯派生，固定 clock 覆盖空日期、昨日、今日、明日，前两者为非会员、后两者为会员，不新增独立身份开关或页面身份行，授权 bool 不随到期变化；不删除 PR124 的收回 picker/物理删除/对接时间轴。验证：`customer_detail_page_test.dart::客户会员日期返利统计原位编辑与只读`、`::失权和切客户不串新字段`、`::有会员bool显示日期返利无关系列表`、`::无会员bool不构建会员字段` 和 `customer_user_access_test.dart::六项授权与真实姓名` 通过；映射：frontend--field-customer-detail / 客户详情原位编辑且非创始人只读 / 原位编辑和只读身份；frontend--field-customer-detail / 客户详情原位编辑且非创始人只读 / 失权和切换不串数据；frontend--field-customer-detail / 六项授权由创始人维护 / 六项授权与姓名；frontend--field-customer-detail / 会员日期与已返金额按 bool 可见 / 有会员权益 bool；frontend--field-customer-detail / 会员日期与已返金额按 bool 可见 / 无会员权益 bool。
- [ ] 3.3 更新客户资料手工维护表单和静态校验：名称/联系人/电话/地址/备注、到期日、金额、两个次数按既有边界提示，失败/失权保留草稿；删除会员目录字段。验证：`customer_forms_test.dart::客户资料含会员日期返利统计边界` 覆盖上限、非法手机号、负金额/超 2 位小数、16 位整数合法与17位拒绝、负次数和非法日期；映射：frontend--field-customer-list / 客户资料手工维护 / 边界输入与草稿保留。

- [ ] 3.4 在现有客户授权弹窗仅追加活动参与次数、未中奖次数两个开关；原会员权益仍共同控制到期日和已返金额。新增 `customer_user_access_test.dart::两个统计开关独立且默认关闭` 与 `customer_detail_page_test.dart::两个统计分别按授权显隐`，覆盖四种开关组合、创始人全量和普通人无标题/无数值/无占位；映射：frontend--field-customer-detail / 六项授权由创始人维护 / 两个统计开关独立且不显示隐藏占位；backend--customer / 客户范围与字段裁剪 / 两个统计分别按授权裁剪。

## 4. 权限、公共模型与回归

- [ ] 4.1 更新公共数据模型的结构断言和仓储引用，移除会员关系的运行时物理删除例外，保留 customer_user 人工/到期窄删除、任务/评论/旧归属/通知历史规则；运行 common 映射回归。验证：`TaskDeletionTest`、`TaskSchemaContractTest`、`CustomerFoundationMigrationMysqlTest`、`CustomerHttpTest::retiredMembershipRoutesReturnNotFound`、`CustomerUserExpiryCleanupMysqlTest`、`CustomerUserRevokeAtMysqlTest`、`TaskUserServiceTest`、`OrganizationTaskNotificationSqliteTest`、`UserDepartmentTest`、`CommentAppendOnlyContractTest` 相关用例通过；映射：standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 删除即标记、数据访问层仅保留窄删除、显式手动关系行物理移除、客户当前会员关系物理删除、自动失效不是物理删除、客户授权自动到期物理删除、客户授权人工收回物理删除、旧归属表退役是模型退役例外、评论无逻辑删除回退。
- [ ] 4.2 执行 PR124 回归：客户授权收回 picker 的最早分钟向上取整、人工/到期物理删除、客户详情对接记录时间轴均保持；不修改这些既有能力。验证：`customer_user_access_test.dart::picker 分钟向上取整：恰整分钟取该分钟，带秒/毫秒进到下一分钟`、`::picker 分钟下界跨小时与跨日`、`::名单只展示有效关系且按钮统一为收回`、`customer_liaison_test.dart::时间轴浅色细线与深色主题`、`::对接卡片缺口固定顶部并与日期对齐`，以及 `CustomerUserRevokeAtMysqlTest`、`CustomerUserExpiryCleanupMysqlTest` 相关用例通过；映射：frontend--field-customer-detail / 六项授权由创始人维护 / 六项授权与姓名；frontend--field-customer-detail / 客户详情原位编辑且非创始人只读 / 原位编辑和只读身份；standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户授权自动到期物理删除；standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户授权人工收回物理删除。

## 5. 回归与交付

- [ ] 5.1 执行 A 的完整回归：`pandora_server\mvnw.cmd test`（按仓库 MySQL 开关）、`flutter analyze`、`flutter test test/field/customers`；验证：真实执行通过，不伪造结果；映射：backend--customer / 客户会员日期、权益返利与统计字段 / 正常维护会员日期、返利与统计；frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；frontend--field-customer-detail / 六项授权由创始人维护 / 六项授权与姓名。
- [ ] 5.2 执行 `openspec validate "simplify-customer-membership-model" --type change --strict --no-interactive` 与 `git diff --check`，并机械核对无 `sourceOrderAt`/导入/`CUSTOMER_IMPORT`、无新增会员表/订单/任务/批次/兼容备份/额外检查器、PR124 能力未删；验证：命令退出码 0，源码/迁移/契约/文件清单与该边界一致；映射：standard--backend-data-model-common / 实体与关系只做逻辑删除并保留历史 / 客户当前会员关系物理删除；frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合；frontend--field-customer-detail / 六项授权由创始人维护 / 六项授权与姓名。

## Workflow follow-up

- 产品界面经用户截图/验收通过后提交；保留用户已有未提交修改，按下述正式流程同步主规格与归档。
- apply 后使用官方 `openspec-verify-change` 工作流；不创建 Anvil verify artifact，不把执行结果写入 test-plan。
- verify 通过后走官方 sync/archive；A 的 `.openspec.yaml` 以 `retire_capabilities: true` 退役 `backend--membership`、`backend--customer-membership` 并删除对应主规格。sync 成功后对受影响 capability 运行 `anvil-test-plan`，删除退役 capability 的 sidecar；sync 失败、取消或跳过时不得写 future mapping。
- 同步主规格时将 `backend--customer-user`「自动到期清理的窄删除」的物理删除禁止范围中已退役“会员”改为“客户会员字段”，仅清退旧文案，保持原三场景和清理行为。
- 同步主规格时更新 `backend--customer-user` Purpose，将四项授权改为原四组加两项统计授权；不重写其它客户权限。
- 同步主规格时更新 `frontend--field-customer-list` Purpose 第一步：去掉会员目录，保留新建和资料维护；官方 requirement 同步不替换 Purpose。
- 旧 `add-customer-excel-import` 由父代理在确认无损后按“被替代计划”归档并 skip 主规格同步；本 change 不执行该归档，也不使用旧计划的过时命令。
- 实施中若需改 requirement、scenario、design 决策、测试映射、locator、Assertion scope 或 Coverage note，停止并重新 review；不得先改代码再放宽测试。
