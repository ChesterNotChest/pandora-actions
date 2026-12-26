# Spec Delta

## Purpose

规定客户、任务、用户三类资源以 UUID 作为唯一主标识和对外标识，并约束所有指向它们的普通引用与多态引用、会话主体、接口契约和前向迁移；同时固定不兼容切换方式，避免 Long 主键与展示编号双轨。

## ADDED Requirements

### Requirement: 三类资源以 UUID 作为主标识与外部标识

customer.id、task.id、app_user.user_id SHALL 在数据库主键、外键、Java 标识和对外 JSON 中统一为规范 UUID；数据库 SHALL 使用 CHAR(36)（ASCII、二进制排序），Java SHALL 使用 UUID，MUST NOT 保留 BIGINT 主键加 displayUid 旁路。UUID SHALL 为 8-4-4-4-12 小写十六进制；路由、查询参数、请求/响应、缓存键、Map/Set 与批量筛选均用完整 UUID。非法、数值或短前缀 ID MUST 返回 HTTP 400 `VALIDATION_FAILED`；格式合法但资源不存在 MUST 返回 404 `NOT_FOUND`，无权为 403；不得 Long 解析或按前缀查找。department、team、membership 等其它实体自身 ID 保持数值。

#### Scenario: 客户、任务、用户 UUID 往返
- **WHEN** 创建客户、任务和用户后分别读取详情、列表和会话身份
- **THEN** 三者主标识均为规范 UUID 字符串，创建返回、后续读取、路由定位和 JSON 字段一致；数据库主键与引用列同为 CHAR(36)

#### Scenario: 数值与短前缀不当作 ID
- **WHEN** 以数字、旧 Long 值、6 位短前缀或非 UUID 字符串请求客户/任务/用户详情或批量筛选，或格式合法但资源不存在
- **THEN** 非法格式返回 400 `VALIDATION_FAILED`，合法但不存在返回 404 `NOT_FOUND`，无权返回 403；不按 Long 解析、不查找前缀、不命中另一资源

#### Scenario: 其它资源自身 ID 不随迁
- **WHEN** 检查 department、team、membership、goal、journal、comment、notification 的自身主键
- **THEN** 仍为原数值类型与既有生成方式；只有指向客户/任务/用户的引用改为 UUID

### Requirement: 所有指向三类资源的引用同步为 UUID

所有指向 customer/task/user 的 typed、FK 和逻辑引用 SHALL 与目标主键同型，包括客户/任务/用户关系、任务关联/版本/交接/置顶、评论作者、通知收件人、审计操作者、部门/团队负责人、劳动合同、日志、目标、每日事项、AI 报告与会话。SQL/JPQL 检索、排序、权限 self/hie 集合、批量查询与锁序 MUST 使用 UUID，不保留 Long 强转、数值范围假设或按自增顺序的排序。系统迁移审计 actor 的 nullable UUID/SYSTEM 例外按 `standard--backend-data-model-common`。

#### Scenario: 引用列与主键同型
- **WHEN** 逐表检查 31 张当前目标表中所有 typed/FK 指向客户/任务/用户的列与外键
- **THEN** typed/FK 引用列为 CHAR(36)，外键指向 UUID 主键；多态 target/related 按第 3 条为 VARCHAR(64)，不得误记为 BIGINT；不存在仍为 BIGINT 的同类直接引用或指向旧数值主键的悬空外键

#### Scenario: 权限 self/hie 与批量筛选
- **WHEN** 以 UUID 本人/下级集合执行客户、任务、日志等授权过滤，或提交 customerIds/userIds/taskIds 批量筛选
- **THEN** 集合元素、SQL 绑定、Map/Set 键与结果标识均为 UUID；空集与不匹配集不误命中，不经过 Long 转换

#### Scenario: 排序与检索稳定
- **WHEN** 按 UUID 对列表排序、分页或按完整 UUID 检索
- **THEN** 排序键有明确并列兜底、分页不重不漏；完整 UUID 可命中，短前缀或数值不命中

### Requirement: 多态 target 按资源类型编解码

同一多态 target 字段同时承载 UUID 资源与数值资源时，SHALL 使用 ASCII 字符串列（足以容纳 36 位 UUID 与正十进制数值），按 target_type 编码：USER/TASK/CUSTOMER 写规范 UUID，DEPARTMENT/TEAM/GOAL/GOAL_HOME/JOURNAL/TAG/COMMENT/MEMBERSHIP/CUSTOMER_USER/EMPLOYEE_CONTRACT 写无前导零十进制整数。读取/写入 MUST 按类型严格校验，非法类型或格式返回 400 `VALIDATION_FAILED`；不得把数值资源强转 UUID，也不得让 UUID 资源回落 Long；评论、标签关系、通知与审计的 target/related 均适用。

#### Scenario: TASK 用 UUID、JOURNAL 用数值
- **WHEN** 为任务和日志分别发表评论/打标签并读取
- **THEN** 任务 targetId 为规范 UUID，日志 targetId 为无前导零十进制字符串；两者在同一列可共存且按类型正确解析

#### Scenario: 通知与审计多态往返
- **WHEN** 读取任务/日志通知，或审计中的客户/任务/用户与部门/标签/日志目标
- **THEN** UUID 类型返回 36 位规范字符串，数值类型返回十进制字符串；目标/关联类型与 ID 一一对应，不串型、不丢前导零之外的格式

#### Scenario: 类型与格式不匹配拒绝
- **WHEN** 提交 TASK 目标却给数字、JOURNAL 目标却给 UUID，或未知 targetType
- **THEN** 返回 HTTP 400 `VALIDATION_FAILED`，不写入、不把任一值强转成另一类型

### Requirement: 会话主体与当前操作者使用 UUID

本仓库会话使用不透明令牌而非 JWT 声明；auth_session.user_id、当前操作者、刷新/撤销与权限上下文 SHALL 使用 UUID。登录响应 AuthUser.userId SHALL 为 UUID 字符串；MUST NOT 从令牌文本、数字 subject、自增顺序或硬编码 1/2 推导用户。创始人/管理员初始化 SHALL 通过 UUID 生成器创建真实用户记录。

#### Scenario: 登录、刷新与撤销使用 UUID
- **WHEN** 用户登录、刷新员工端令牌、读取当前会话或撤销会话
- **THEN** 会话持有者与当前操作者均为 UUID；刷新/撤销定位同一用户；不存在 JWT subject 或 Long 解析

#### Scenario: 初始化不硬编码
- **WHEN** 空库按既有部署配置创建引导管理员，或以 UUID fixture 创建创始人数据
- **THEN** 用户获得随机 UUID，不写死 1/2，不以自增 ID 作为权限或资源标签依据；本变更不新增创始人部署配置或引导能力

#### Scenario: 头像与合同附件归属使用 UUID
- **WHEN** 上传或读取 UUID 用户头像，或为 UUID 员工上传 PDF 并提交既有劳动合同附件凭据
- **THEN** 对象 Key 中用户段、凭据操作者和目标员工均为完整 UUID，后端按完整标识核验归属；合同自身标识、文件大小与时间仍为数值，原 HMAC、有效期和失败清理规则不变，不解析旧数字用户主体

### Requirement: 前向迁移不保留旧 ID 双轨

迁移 SHALL 直接丢弃受影响假数据并改写/重建 UUID 列，MUST NOT 保留旧 BIGINT 主键、旧 ID 映射表、备份表、双读双写、兼容路由或 displayUid。受影响的 customer/task/user 及全部引用表 MAY 清空；department/team 自身行 MAY 保留但 leader 置空；固定 task_home/goal_home、tag、membership、role_permission 行保留。迁移后启动校验 SHALL 只读检查数据库列、索引、外键与映射/备份表，拒绝旧 BIGINT 与旧映射；MUST NOT 扫描 HTTP 路由或生成客户端源码。旧数值路由由 API 404/400 测试验证，旧生成客户端/字段由 OpenAPI 导出与生成契约测试验证；不自动修复或双读。

#### Scenario: 受影响假数据清空且固定行保留
- **WHEN** 执行 UUID 前向迁移
- **THEN** 三类资源及引用表中的旧行被清空/重写，不保留旧 ID 对照；固定首页、标签、会员定义、权限矩阵行仍在且未被改 ID 类型

#### Scenario: 无双轨与旧入口
- **WHEN** 检查迁移后的 schema、映射表、API 路由和生成契约
- **THEN** schema 只有 CHAR(36) UUID 标识，没有旧 BIGINT 主键列、ID 映射/备份表或 displayUid；旧数值路由经 API 返回 400/404，生成客户端/字段在契约测试中拒绝旧 Long 形状

### Requirement: 权限种子与资源标签保持不变

UUID 迁移 MUST NOT 改写或覆盖 role_permission 的资源标签与权限格；cust/memb/ectr/audt 等既有标签、职位矩阵与种子行保持原义。既有引导管理员初始化与创始人 UUID fixture 仍按职位与权限矩阵授权，但用户标识由 UUID 生成，不依赖硬编码 ID；本变更不新增创始人部署配置引导。

#### Scenario: 权限标签与矩阵不变
- **WHEN** 对比迁移前后的 role_permission 行与资源标签
- **THEN** 标签、职位、操作与 disabled 值一致；UUID 迁移不新增、不删除、不整表覆盖权限行

#### Scenario: 初始化仍走矩阵与 UUID
- **WHEN** 既有引导管理员初始化，或以创始人 UUID fixture 执行权限判断
- **THEN** 身份使用随机 UUID，权限结果仍由既有职位矩阵与业务锚点决定，不因 ID 形式改变，也不新增创始人引导配置
