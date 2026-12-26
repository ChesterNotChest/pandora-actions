# Tasks

## 1. 前置基线与数据库

- [ ] 1.1 确认 A/B/C 已合入且 A 的创建客户关联需求、B 的四列多会员模型已同步，记录最终新迁移序号，不覆盖已发布迁移；以 design D2/D7 的 31 表清单核对目标。对应 test-plan：`standard--backend-resource-identifiers` →「前向迁移不保留旧 ID 双轨」→「受影响假数据清空且固定行保留」，验收为迁移前置基线与新增迁移文件。
- [ ] 1.2 按 D1/D2 修改三张主表 UUID 生成及全部 UUID 引用映射，仅 UUID 属性使用 `@JdbcTypeCode(SqlTypes.CHAR)`，多态 String 使用 VARCHAR；运行 `ResourceUuidJpaMappingTest`。对应 test-plan：`standard--backend-resource-identifiers` →「三类资源以 UUID 作为主标识与外部标识」→「客户、任务、用户 UUID 往返」「其它资源自身 ID 不随迁」，以及「所有指向三类资源的引用同步为 UUID」→「引用列与主键同型」。
- [ ] 1.3 实现前向迁移：丢弃受影响假数据、改主键/引用及交接生成列，逐条保留外键动作，显式应用 D2 完整可空性矩阵；运行 `ResourceUuidMigrationMysqlTest` 的清空/保留、精确列名、NULL/NOT NULL、外键及旧列清退测试。对应 test-plan：「所有指向三类资源的引用同步为 UUID」→「引用列与主键同型」，及「前向迁移不保留旧 ID 双轨」→「受影响假数据清空且固定行保留」「无双轨与旧入口」。不建备份、旧 ID 对照或兼容读取。
- [ ] 1.4 同步现有启动 schema 校验，只核对数据库结构，不扫描 HTTP 路由或生成客户端；运行 test-plan 的启动/迁移映射测试并检查固定标签、会员定义、权限种子和首页行。对应「权限种子与资源标签保持不变」→「权限标签与矩阵不变」，及「前向迁移不保留旧 ID 双轨」→「无双轨与旧入口」。

## 2. UUID 输入、身份与共享引用

- [ ] 2.1 实现 D4 的共享 canonical UUID 解析、MVC 路径/查询转换和 JSON 元素反序列化，覆盖批量数组；运行 `ResourceUuidApiContractTest` 的 path/query/JSON/batch 用例。对应 test-plan：`standard--backend-resource-identifiers` →「三类资源以 UUID 作为主标识与外部标识」→「数值与短前缀不当作 ID」，检查非规范形式 400、合法但不存在 404、无权 403及字段定位。
- [ ] 2.2 修改 D6 所列会话、认证、当前操作者和初始化链路为 UUID，保留不透明令牌与既有 ADMIN 引导；运行 UserTest/RolePermissionTest 的映射测试。对应「会话主体与当前操作者使用 UUID」→「登录、刷新与撤销使用 UUID」「初始化不硬编码」，及「权限种子与资源标签保持不变」→「初始化仍走矩阵与 UUID」。不新增 JWT 或创始人引导配置。
- [ ] 2.3 按 D5/D8 修改各仓储的真实主键泛型、UUID 参数/投影/SQL 绑定及权限/锁集合，其他资源自身 Long/int 保持；按规范 UUID 字符串实现设计要求的字典序，保留业务时间主排序。运行映射的仓储、权限、批量和分页测试；对应「所有指向三类资源的引用同步为 UUID」→「权限 self/hie 与批量筛选」「排序与检索稳定」。
- [ ] 2.4 实现 `ResourceRefCodec` 的 UUID/数字分支，保留 `CUSTOMER_USER` 数值关系目标及既有 related 类型；同步评论、标签、通知和审计的多态字段并运行映射测试。对应「多态 target 按资源类型编解码」→「TASK 用 UUID、JOURNAL 用数值」「通知与审计多态往返」「类型与格式不匹配拒绝」。
- [ ] 2.5 将系统迁移审计改为 nullable UUID + SYSTEM 姓名/职位快照，真实业务 actor 仍为 UUID；修改 `AuditLogItem` 和适配器，运行 `OrganizationAuditActorTest`/`AuditLogApiTest`。对应 test-plan：`standard--backend-data-model-common` →「旧归属模型一次性退役与审计导出」→「系统迁移操作者审计可读」，确认不建系统账户、不匹配真实用户筛选、不参与认证或组织权限；其余继承场景按本 test-plan 原映射保留。

## 3. 业务链路与对象归属

- [ ] 3.1 按 D8 更新任务、关联人、负责人/顺延/交接、归档、历史、置顶、日志/目标创建人、每日事项及报告持有者的 UUID 形状和内部调用；运行相应现有业务测试的 UUID fixture 版本。对应 test-plan：`standard--backend-resource-identifiers` →「所有指向三类资源的引用同步为 UUID」→「权限 self/hie 与批量筛选」「排序与检索稳定」，以及 `backend--task` →「任务集合按目标人员有效关联过滤」的全部六个场景，保持原权限和状态行为。
- [ ] 3.2 修改客户、客户授权、任务客户及当前会员关系的 UUID 引用，会员/关系自身 id 保持数值；运行 test-plan：`backend--customer-task` →「关系候选与分页排序明确」→「解绑后重绑保留唯一行」「分页补序与候选输入边界」「非法 UUID 与不存在引用」。保留 B 四 bool、真实姓名和多会员边界。
- [ ] 3.3 将 A 的 `customerIds` 与草稿/请求/事务参数改为 UUID 列表，保序去重与锁顺序分别处理，不改变 A 的事务和错误分类；运行 `TaskCreateCustomerTransactionMysqlTest` 及 API 映射测试。对应 test-plan：`backend--task` →「创建任务可原子写入客户关联」的全部八个场景，覆盖空/缺省、重复、混合、失权回滚、task edit 错误和创始人范围。
- [ ] 3.4 更新评论目标及 AI 日志任务引用编解码，日志等资源自身 id 保持数字；运行 test-plan：`backend--comment` →「评论以目标和作者持久化」的三个场景，及 `backend--ai-report` →「报告输入识别日志正文与引用上下文」→「有效正文和引用可读」「无权限或不可用引用不泄露」，保留正文、错误、计数和零写入边界。
- [ ] 3.5 修改 `AvatarObjectKeys` 及 `EmployeeContractModule` 的用户/操作者/对象 Key/凭据身份段，数值大小、时刻和合同自身 id 保持原型；实现并运行头像和 `EmployeeContractOssTest` 的映射测试。对应 test-plan：`standard--backend-resource-identifiers` →「会话主体与当前操作者使用 UUID」→「头像与合同附件归属使用 UUID」，核对完整 UUID 对象归属及凭据核验，保持原 HMAC、期限和失败清理，不兼容数字主体。

## 4. OpenAPI 与两端完整标识

- [ ] 4.1 更新 D8 的全部控制器/DTO/OpenAPI UUID schema 并用现有命令重生成客户端，保留其它 id 的数值类型；运行后端 API 与 Dart 生成契约测试。对应 test-plan：`standard--backend-resource-identifiers` →「三类资源以 UUID 作为主标识与外部标识」→「客户、任务、用户 UUID 往返」「其它资源自身 ID 不随迁」，及「前向迁移不保留旧 ID 双轨」→「无双轨与旧入口」。
- [ ] 4.2 按 D9 更新 APP 的模型、repository、codec、人员查找、任务/客户/日历等页面与 Map/Set/cache key，完整 UUID 贯通请求与本地定位；运行相应前端映射测试。对应 test-plan：`frontend--resource-id-display` →「路由与查找只接受完整 UUID」→「短前缀路由不命中」「完整 ID 深链与返回」，不得按前缀或旧 Long 定位。
- [ ] 4.3 同步 Web 人员、组织、任务历史和审计模型/路由，保留 C 的主题、提醒和布局状态；运行 test-plan 中对应管理端与完整路由映射测试。对应「路由与查找只接受完整 UUID」→「完整 ID 深链与返回」，及「其它资源 ID 与日志/通知编号按类型显示」→「审计日志类型化编号」。

## 5. 短编号与统一复制

- [ ] 5.1 实现 D9 的共享 `ResourceIdText`，仅三类资源显示前六位、姓名/标题仍为主文本，选择和 Widget key 均使用完整 UUID；运行 `resource_id_test.dart` 与列表/详情映射测试。对应 test-plan：`frontend--resource-id-display` →「三类资源 ID 显示前六位且姓名不被替代」→「客户、任务、用户短前缀」「列表不新增 ID 复制」「六位相同不混认」。保留既有无关复制功能。
- [ ] 5.2 在既有 `PaperGlyph`/绘制器中补 copy 图形，详情统一使用共享 `PaperIconButton`、`label:null`，复制完整值并提供语义与成功/失败反馈；运行共享组件映射测试。对应同一 Requirement →「复制完整值且只有图标」，及「共享复制组件与可访问性」→「共享组件与语义」「复制失败与成功」。不另建按钮体系或引入图标字体。
- [ ] 5.3 将日志/通知/审计编号按真实资源类型接入共享显示，其他资源仍显示完整数值；运行 test-plan：`frontend--resource-id-display` →「其它资源 ID 与日志/通知编号按类型显示」→「审计日志类型化编号」「通知任务与日志编号」的映射测试。

## 6. 构建与跨域回归

- [ ] 6.1 同步受影响的业务 fixture、SQL 绑定和断言，完成后运行仓库既有后端、Flutter 及生成契约检查，按 test-plan 各场景记录实际测试证据；重点串联组织变动、负责人交接/冻结、归档 getter、请求通知、客户授权/会员、附件和两端路由。测试映射或设计需要变化时先重新审查，不弱化断言，不新增 SPEC 检查器或 CI 通路。对应「所有指向三类资源的引用同步为 UUID」→「权限 self/hie 与批量筛选」及本 test-plan 的业务链路映射。

## Workflow follow-up

- 使用官方 verify；只在 A/B/C 主规格同步后同步本 change 的后续 MODIFIED，保留历史迁移不可变。归档时维护实际主规格的 Anvil 映射，不保留旧 ID 兼容入口。
