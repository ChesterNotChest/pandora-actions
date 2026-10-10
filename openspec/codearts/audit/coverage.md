# CodeArts 初始化跨模块覆盖核验

> 本文件由 `openspec/codearts/audit/verify.py` 生成；核验只读，不改任何模块草稿。草稿可能被对应模块代理持续修订，结论绑定下方读取时间与哈希。

**结论边界**：FAIL 为 0 只表示 key 唯一、dependencies 合法、来源 Requirement 精确存在、业务主规格覆盖完整、未决问题编号存在——是**结构自洽**，不是业务语义验收，也不表示远端对象已建立。相同行为是否重复建设、前端分段 Story 切分是否恰当，须按第 7 节逐项人工判断；本脚本不替需求方裁决业务取值。

## 1. 运行信息与阶段

- 运行时间：`2026-10-10 18:49:51 +0800`
- 模式：**最终严格 `--require-remote`**；阶段：`remote-final-strict`
- 阶段说明：draft 模式只核验草稿；`remote.json` 存在时附带核验远端证据；`--require-remote` 要求 12 个模块的全部草稿节点都有真实 ID、verified、无 problems、模块 ID、确证详情 URL，且主 SPEC 关联区符合 norm——任一缺失即 FAIL。**本脚本只核对离线证据，不代替实时 API 回读**；线上回读由主代理调用 `codearts_req.py verify`。
- 结论计数：FAIL **249**｜REVIEW **0**｜PENDING **0**｜INFO 7
- 规格：`openspec/specs` 共 44 份；模块草稿目录 12 个；`QUESTIONS.md` 解析到编号 21 条（一览合计 21）
- remote 证据：支持脚本 存在：E:\AI\pandora-actions\openspec\codearts\scripts\codearts_req.py；Checkpoint SCHEMA_VERSION=2 / modules+items / compare_issue / validate_detail_url 均取自该文件（不猜 schema）

### 1.1 读取到的实际文件（时间与哈希）

| 模块 | draft.json | 读取时间 | sha256 前 16 位 | 解析 |
|---|---|---|---|---|
| user | 存在 | 2026-10-10 18:07:19 | 04126bdf08cc0993 | OK |
| task | 存在 | 2026-10-10 18:07:12 | bc5861cc0efd0b02 | OK |
| journal | 存在 | 2026-10-10 17:52:08 | 7eb2665fb67866ea | OK |
| goal | 存在 | 2026-10-10 17:51:44 | fa789f68c05ea786 | OK |
| task-user | 存在 | 2026-10-10 18:00:53 | e80bde7d63cd51c2 | OK |
| department | 存在 | 2026-10-10 17:52:32 | 1750b4b79bbd0bd5 | OK |
| user-department | 存在 | 2026-10-10 17:54:28 | d5f87e6606345033 | OK |
| team | 存在 | 2026-10-10 17:52:59 | e83e7e015934972a | OK |
| user-team | 存在 | 2026-10-10 17:53:48 | bc8f5fcdeb75488b | OK |
| role-permission | 存在 | 2026-10-10 18:00:21 | 0d622edc2fc6b67f | OK |
| ai-report | 存在 | 2026-10-10 18:05:38 | 49833bca51846460 | OK |
| common | 存在 | 2026-10-10 18:08:47 | 2b2f9e6d9bccfa1d | OK |

## 2. 模块总览

| 模块 | 业务表 | Feature | Story | 验收条数 | 主规格 | 主规格 Requirement 覆盖 | 未决问题 | 结论 |
|---|---|---|---|---|---|---|---|---|
| user | 用户 | 3 | 10 | 36 | `backend--user` | 9/9 | Q-42、Q-63、Q-60 | 失败项 14 |
| task | 任务 | 8 | 18 | 76 | `backend--task` | 15/15 | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | 失败项 27 |
| journal | 日志 | 3 | 8 | 31 | `backend--journal` | 7/7 | Q-56 | 失败项 12 |
| goal | 目标 | 4 | 5 | 18 | `backend--goal` | 4/4 | Q-66 | 失败项 10 |
| task-user | 任务—用户关系 | 4 | 8 | 29 | `backend--task-user` | 6/6 | Q-44、Q-62 | 失败项 13 |
| department | 部门 | 3 | 4 | 15 | `backend--department` | 3/3 | Q-47 | 失败项 8 |
| user-department | 用户—部门关系 | 2 | 3 | 11 | `backend--user-department` | 3/3 | Q-47 | 失败项 6 |
| team | 团队 | 3 | 5 | 15 | `backend--team` | 5/5 | Q-47 | 失败项 9 |
| user-team | 用户—团队关系 | 3 | 3 | 12 | `backend--user-team` | 4/4 | Q-47 | 失败项 7 |
| role-permission | 职位—权限实体关系 | 3 | 9 | 47 | `backend--role-permission` | 15/15 | Q-42、Q-67 | 失败项 13 |
| ai-report | AI 分析报告 | 5 | 11 | 52 | `backend--ai-report` | 12/12 | Q-43、Q-51、Q-59、Q-64 | 失败项 17 |
| common | （非业务表） | 15 | 53 | 221 | `—` | — | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | 失败项 69 |

合计：Feature 56｜Story 137｜验收条数 563。

## 3. 各 SPEC Requirement 覆盖

| SPEC | 类别 | Requirement | 已覆盖 | 覆盖模块 | 状态 |
|---|---|---|---|---|---|
| `backend--admin-web-hosting` | 非业务后端 | 4 | 4 | common | 观察（不要求逐条挂表） |
| `backend--ai-report` | 业务表后端 | 12 | 12 | ai-report | 已覆盖 |
| `backend--api-contract` | 非业务后端 | 3 | 3 | common | 观察（不要求逐条挂表） |
| `backend--containerized-deployment` | 非业务后端 | 7 | 7 | common | 观察（不要求逐条挂表） |
| `backend--data-access` | 非业务后端 | 4 | 4 | common | 观察（不要求逐条挂表） |
| `backend--data-model-common` | 非业务后端 | 2 | 2 | common | 观察（不要求逐条挂表） |
| `backend--department` | 业务表后端 | 3 | 3 | department | 已覆盖 |
| `backend--goal` | 业务表后端 | 4 | 4 | goal | 已覆盖 |
| `backend--journal` | 业务表后端 | 7 | 7 | journal | 已覆盖 |
| `backend--role-permission` | 业务表后端 | 15 | 15 | role-permission | 已覆盖 |
| `backend--server-foundation` | 非业务后端 | 7 | 7 | common | 观察（不要求逐条挂表） |
| `backend--task` | 业务表后端 | 15 | 15 | task | 已覆盖 |
| `backend--task-user` | 业务表后端 | 6 | 6 | task-user | 已覆盖 |
| `backend--team` | 业务表后端 | 5 | 5 | team | 已覆盖 |
| `backend--transport-security` | 非业务后端 | 6 | 6 | common | 观察（不要求逐条挂表） |
| `backend--user` | 业务表后端 | 9 | 9 | user | 已覆盖 |
| `backend--user-department` | 业务表后端 | 3 | 3 | user-department | 已覆盖 |
| `backend--user-team` | 业务表后端 | 4 | 4 | user-team | 已覆盖 |
| `frontend--admin-home` | 前端页面 | 1 | 1 | task | 已覆盖 |
| `frontend--admin-organization` | 前端页面 | 1 | 1 | department、team、user、user-department、user-team | 已覆盖 |
| `frontend--admin-personnel` | 前端页面 | 3 | 3 | user | 已覆盖 |
| `frontend--admin-shell` | 前端页面 | 3 | 3 | common、role-permission | 已覆盖 |
| `frontend--admin-system` | 前端页面 | 2 | 2 | common | 已覆盖 |
| `frontend--admin-task` | 前端页面 | 2 | 2 | task | 已覆盖 |
| `frontend--client-entrypoints` | 前端页面 | 4 | 4 | common | 已覆盖 |
| `frontend--design-language` | 前端页面 | 5 | 5 | common | 已覆盖 |
| `frontend--field-ai` | 前端页面 | 5 | 5 | ai-report | 已覆盖 |
| `frontend--field-calendar` | 前端页面 | 7 | 7 | task | 已覆盖 |
| `frontend--field-home` | 前端页面 | 6 | 6 | common、goal、journal、task、task-user | 已覆盖 |
| `frontend--field-journal` | 前端页面 | 6 | 6 | journal | 已覆盖 |
| `frontend--field-navigation` | 前端页面 | 3 | 3 | common | 已覆盖 |
| `frontend--field-profile` | 前端页面 | 7 | 7 | user | 已覆盖 |
| `frontend--field-task` | 前端页面 | 2 | 2 | task、task-user | 已覆盖 |
| `frontend--field-task-detail` | 前端页面 | 2 | 2 | task、task-user | 已覆盖 |
| `procedure--ci-pipeline` | 流程 | 9 | 9 | common | 不在逐条挂表范围 |
| `procedure--prototype-workflow` | 流程 | 15 | 15 | common | 不在逐条挂表范围 |
| `procedure--spec-naming` | 流程 | 8 | 8 | common | 不在逐条挂表范围 |
| `standard--code-style` | 标准 | 7 | 7 | common | 不在逐条挂表范围 |
| `standard--codearts-traceability` | 标准 | 6 | 6 | common | 不在逐条挂表范围 |
| `standard--pull-request-format` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |
| `standard--repo-layout` | 标准 | 3 | 3 | common | 不在逐条挂表范围 |
| `standard--scope-boundaries` | 标准 | 8 | 8 | common | 不在逐条挂表范围 |
| `standard--self-contained-build` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |
| `standard--test-coverage` | 标准 | 4 | 4 | common | 不在逐条挂表范围 |

### 3.1 未覆盖 Requirement 明细（业务表后端与前端页面）

- 无。

非业务后端、`standard--` 与 `procedure--` 的 Requirement 不要求逐条挂到业务表，上表只作为观察值（`观察（不要求逐条挂表）` / `不在逐条挂表范围`）。

### 3.2 remote 阶段证据（最终门槛）

| 模块 | remote.json | 形状 | 模块 ID | items | verified | 详情 URL | 读取时间 |
|---|---|---|---|---|---|---|---|
| user | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020448 | 14 | 14 | 0 | 2026-10-10 18:21:47 |
| task | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020455 | 27 | 27 | 0 | 2026-10-10 18:24:51 |
| journal | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020457 | 12 | 12 | 0 | 2026-10-10 18:24:16 |
| goal | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020446 | 10 | 10 | 0 | 2026-10-10 18:19:57 |
| task-user | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020460 | 13 | 13 | 0 | 2026-10-10 18:26:50 |
| department | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020458 | 8 | 8 | 0 | 2026-10-10 18:26:34 |
| user-department | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020462 | 6 | 6 | 0 | 2026-10-10 18:28:09 |
| team | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020459 | 9 | 9 | 0 | 2026-10-10 18:26:36 |
| user-team | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020461 | 7 | 7 | 0 | 2026-10-10 18:28:13 |
| role-permission | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020447 | 13 | 13 | 0 | 2026-10-10 18:21:44 |
| ai-report | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020456 | 17 | 17 | 0 | 2026-10-10 18:24:31 |
| common | 有 | checkpoint-like（Checkpoint SCHEMA_VERSION=2） | 6020449 | 69 | 69 | 0 | 2026-10-10 18:24:14 |

### 3.3 主 SPEC 关联区（norm）

| SPEC | 关联区 | 关联行 | 已覆盖 Requirement | 未覆盖 Requirement |
|---|---|---|---|---|
| `backend--admin-web-hosting` | **无** | 0 | 0 | 4 |
| `backend--ai-report` | **无** | 0 | 0 | 12 |
| `backend--api-contract` | **无** | 0 | 0 | 3 |
| `backend--containerized-deployment` | **无** | 0 | 0 | 7 |
| `backend--data-access` | **无** | 0 | 0 | 4 |
| `backend--data-model-common` | **无** | 0 | 0 | 2 |
| `backend--department` | **无** | 0 | 0 | 3 |
| `backend--goal` | **无** | 0 | 0 | 4 |
| `backend--journal` | **无** | 0 | 0 | 7 |
| `backend--role-permission` | **无** | 0 | 0 | 15 |
| `backend--server-foundation` | **无** | 0 | 0 | 7 |
| `backend--task` | **无** | 0 | 0 | 15 |
| `backend--task-user` | **无** | 0 | 0 | 6 |
| `backend--team` | **无** | 0 | 0 | 5 |
| `backend--transport-security` | **无** | 0 | 0 | 6 |
| `backend--user` | **无** | 0 | 0 | 9 |
| `backend--user-department` | **无** | 0 | 0 | 3 |
| `backend--user-team` | **无** | 0 | 0 | 4 |
| `frontend--admin-home` | **无** | 0 | 0 | 1 |
| `frontend--admin-organization` | **无** | 0 | 0 | 1 |
| `frontend--admin-personnel` | **无** | 0 | 0 | 3 |
| `frontend--admin-shell` | **无** | 0 | 0 | 3 |
| `frontend--admin-system` | **无** | 0 | 0 | 2 |
| `frontend--admin-task` | **无** | 0 | 0 | 2 |
| `frontend--client-entrypoints` | **无** | 0 | 0 | 4 |
| `frontend--design-language` | **无** | 0 | 0 | 5 |
| `frontend--field-ai` | **无** | 0 | 0 | 5 |
| `frontend--field-calendar` | **无** | 0 | 0 | 7 |
| `frontend--field-home` | **无** | 0 | 0 | 6 |
| `frontend--field-journal` | **无** | 0 | 0 | 6 |
| `frontend--field-navigation` | **无** | 0 | 0 | 3 |
| `frontend--field-profile` | **无** | 0 | 0 | 7 |
| `frontend--field-task` | **无** | 0 | 0 | 2 |
| `frontend--field-task-detail` | **无** | 0 | 0 | 2 |
| `procedure--ci-pipeline` | **无** | 0 | 0 | 9 |
| `procedure--prototype-workflow` | **无** | 0 | 0 | 15 |
| `procedure--spec-naming` | **无** | 0 | 0 | 8 |
| `standard--code-style` | **无** | 0 | 0 | 7 |
| `standard--codearts-traceability` | **无** | 0 | 0 | 6 |
| `standard--pull-request-format` | **无** | 0 | 0 | 4 |
| `standard--repo-layout` | **无** | 0 | 0 | 3 |
| `standard--scope-boundaries` | **无** | 0 | 0 | 8 |
| `standard--self-contained-build` | **无** | 0 | 0 | 4 |
| `standard--test-coverage` | **无** | 0 | 0 | 4 |

未覆盖明细：
- `backend--admin-web-hosting`：管理端 Web 产物的托管；单页应用深链回退；基础路径与服务端挂载路径一致；构建产物不入版本库
- `backend--ai-report`：AI 分析报告记录内容与持有者；AI 分析报告以用户加日期为粒度；分析结果的可见范围由权限矩阵决定；由日志与个人信息生成画像与建议；触发时机为日志变动之后；报告生成读取已保存的日志原文；模型输出为一次性 JSON，键为固定集合；分析由外部大模型服务完成；不降级，禁止旁路；报告内容经校验后整体写入；报告读取显式区分缺席与失败；报告更新只采用当前已保存原文
- `backend--api-contract`：契约导出；两端由契约生成 API 客户端；契约链路纳入持续集成
- `backend--containerized-deployment`：单一容器承载服务端与管理端产物；镜像不包含构建工具链；运行时配置经环境变量注入；资源受限运行；数据库不对公网暴露；数据持久化；容器健康检查
- `backend--data-access`：MySQL 连接；数据实体与通讯形状分处两个目录；一个表一个文件；表结构由版本化迁移脚本演进
- `backend--data-model-common`：所有实体只做逻辑删除；数据模型预留多公司的余地
- `backend--department`：部门记录标识名称与负责人；创始人创立部门并任命负责人；部门老总只能修改自己负责的部门
- `backend--goal`：目标记录原文创建者编辑时间和状态；目标编辑保留身份并记录时间；目标读写采用目标资源权限；公司十大动向使用目标记录
- `backend--journal`：日志记录标识原文日期和创建人；日志以人加日期为单位持久化；日志当天可改写历史原文只读；日志读写采用日志资源权限；日志原文保存独立于报告生成；日志不产生 AI 拆解的衍生记录；日志按创建人及日期区间查询
- `backend--role-permission`：职位权限关系记录两端名称；权限实体由三段组成；放行准则的语义；操作类别只有查看与增改；资源后缀覆盖七类资源；无下级时「自己或下级」退化为「自己」；权限配置以职位与权限实体的对应关系存储；权限矩阵决定放行结果；同一职位资源操作只对应一个准则；权限判定使用调用模块提供的资源事实；下级依职位层级判定；用户权限不约束系统报告生成；任务审核资格独立核验上级关系；管理端登录时执行职位准入校验；日志条资源停用但保留历史数据
- `backend--server-foundation`：分层目录结构；服务层分为门面与模块；跨领域调用走实现层；统一响应体；全局异常处理；健康检查端点；分环境配置
- `backend--task`：任务以总体为单位持久化；任务的三组取值集合；来源不是任务的存储列；进度不由任务承载；任务的来源是相对当前用户的判定；任务具有优先级；任务状态；创建者终止进行中的任务；完成率分子仅统计已关闭任务；任务具有起止时间；公司成员均可创建任务；上级可向下级无条件派发任务；审核范围按职位起始层配置；上级审核是有状态约束的独立动作；任务进度展示口径待定
- `backend--task-user`：任务用户关系记录两端标识；任务与用户的关联为多对多；任务用户关系键与查询；关联上级与跨部门用户不受组织同级限制；关系写入不能绕过任务审核；本人关联任务查询最多返回十条
- `backend--team`：团队记录标识名称与负责人；团队与部门之间没有硬关联；部门负责人创建团队并任命负责人；组织架构的上下级越权；团队模块提供组织关系推导事实
- `backend--transport-security`：对外服务使用加密传输；明文请求不可用；证书为自签名且包含访问地址；证书不内嵌于镜像；配置默认关闭且经环境变量启用；健康检查兼容两种状态
- `backend--user`：用户记录职位联系信息与个人信息；职位集合与分层；人员增删仅限管理员；完整的人员生命周期；用户读写采用用户资源权限；电话号码属于用户基础信息；用户可修改自己的密码；退出登录使当前会话失效；首次登录与后续登录使用同一权限来源
- `backend--user-department`：用户部门关系独立持久化；用户与部门的归属为多对多；用户部门关系键与查询
- `backend--user-team`：用户团队关系独立持久化；用户与团队的归属为多对多；团队负责人将人员加入本团队；用户团队关系键与查询
- `frontend--admin-home`：管理端有首页并展示统计信息
- `frontend--admin-organization`：组织架构以树形结构呈现
- `frontend--admin-personnel`：人员增删仅限管理员；完整的人员生命周期；人员管理以列表形式呈现
- `frontend--admin-shell`：管理端采用左侧导航加右侧工作区；导航按业务闭环组织；管理端登录须具备职位准入资格
- `frontend--admin-system`：展示既有运行时信息；返回管理端首页
- `frontend--admin-task`：管理端提供任务的完整增删改查；管理端设置公司十大任务
- `frontend--client-entrypoints`：双入口结构；两套产物独立构建；共享代码的边界；共用界面元素的单一实现
- `frontend--design-language`：放不下的单行文本可横向拖动查看；堆叠超出的内容可纵向拖动查看；两个拖动方向各有所指；拖动手势在各处一致；提示不得依赖颜色单独表意
- `frontend--field-ai`：呈现客观数据；分析结果分为三个独立板块；默认摘要并独立展开全文；全文采用统一且可完整阅读的层级；预览与排版不编造分析内容
- `frontend--field-calendar`：默认进入月视图；视图呈现的内容为任务；参考实现不构成要求；月周日三级视图与逐级返回；月格最多三条并显示剩余数量；年月选择面板确认后生效；周视图按周一开始
- `frontend--field-home`：主页四格固定标题与位置；公司十大任务读取管理端设置；个人关联任务展示前十条；本人日志展示近十个自然日；主页只读，任务可就地展开；主页摘要允许详情阅读
- `frontend--field-journal`：「日志」指个人日志而非运行日志；每人每天一条；日志记录当天工作与未来计划；日志的新增与历史查询；当天编辑与历史阅读分区；可以关联任务
- `frontend--field-navigation`：员工端底部导航；无导航不可达的顶层页面；日志页与任务页互为两面，可翻转切换
- `frontend--field-profile`：陈列个人信息；修改个人信息；页面底部提供红色退出登录按钮；退出前确认；退出后不能恢复原登录状态；展示活跃度与工作量；统计随数据变化
- `frontend--field-task`：任务页展示任务列表与详情；任务面保留两类关联任务
- `frontend--field-task-detail`：任务的可见属性；详情如实呈现状态与待定进度
- `procedure--ci-pipeline`：构建在流水线环境完成；构建顺序；镜像在部署目标构建；凭据不落版本库；流水线失败即阻断；Actions 提供合入前回归反馈；平台复用检查且部署责任明确；契约链路检查阻断漂移；检查报告与必需检查分离
- `procedure--prototype-workflow`：规格与未决问题只存在于 master；未决问题只有一份；答复后条目从台账清除；合并方向单向；同步 master 只用 merge；收割时使用 worktree；不审不查的豁免不越过原型；豁免有期限；分支随未决问题的清零而结束；原型按正式内容构建，置于独立分支；原型连接真实后端；员工端原型产出可安装的 APK；原型覆盖全部能力，不构建旁路；goal 的描述优先于本规格；不可读的约束源不作为判断依据
- `procedure--spec-naming`：新增 capability 以门类前缀命名；门类按落点判定；命名由入库的钩子执行；后端单表与关联表各自成规格；前端以端和页面确定规格边界；划分依据只取已确认内容；混合规格迁移可逐条追溯；存量迁移作为独立变更归档
- `standard--code-style`：提交信息禁止署名尾注；提交信息采用条目式格式；规范由入库的钩子执行；脚本以 LF 检出并带执行位；后端业务规格按表拆分；前端业务规格按页面拆分；业务规格迁移遵循分工边界
- `standard--codearts-traceability`：主规格末尾统一记录 CodeArts 关联；需求关联保留表模块与页面边界；公共能力按实际职责关联；未录入内容明确保留待办状态；链接直接定位真实需求项；需求项反向引用规格并同步维护
- `standard--pull-request-format`：PR 描述本次交付；模板内容不能冒充交付说明；PR 修改触发结构重验；PR 与 commit 格式分别维护
- `standard--repo-layout`：仓库顶层结构；客户端工程承载两个端；版本控制忽略规则
- `standard--scope-boundaries`：以信息汇总展示为主职责；服务对象为内部人员；AI 分析属于核心链路；只做任务的呈现与操作，不含流程执行；排期只做呈现；不提供地点与地图能力；只服务单个公司，但预留多公司的余地；基于角色的权限管理
- `standard--self-contained-build`：构建产物不依赖运行时外部网络；渲染引擎本地化；中文字体内嵌；约束由持续集成校验
- `standard--test-coverage`：各端覆盖率分别报告；覆盖率报告必须来自有效执行数据；初始基线不擅自形成阻断阈值；测试语义与覆盖率分别验收

## 4. 未决问题集

| 模块 | 模块级 pending_questions | Story 级引用 | 台账状态 |
|---|---|---|---|
| user | Q-42、Q-63、Q-60 | Q-42、Q-60、Q-63 | Q-42=存在/实现中暂定；Q-63=存在/待答复；Q-60=存在/待答复 |
| task | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 | Q-45=存在/实现中暂定；Q-56=存在/待答复；Q-58=存在/待答复；Q-61=存在/待答复；Q-62=存在/待答复；Q-64=存在/待答复；Q-67=存在/搁置；Q-68=存在/搁置；Q-69=存在/搁置 |
| journal | Q-56 | Q-56 | Q-56=存在/待答复 |
| goal | Q-66 | Q-66 | Q-66=存在/搁置 |
| task-user | Q-44、Q-62 | Q-44、Q-62 | Q-44=存在/实现中暂定；Q-62=存在/待答复 |
| department | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| user-department | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| team | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| user-team | Q-47 | Q-47 | Q-47=存在/实现中暂定 |
| role-permission | Q-42、Q-67 | Q-42、Q-67 | Q-42=存在/实现中暂定；Q-67=存在/搁置 |
| ai-report | Q-43、Q-51、Q-59、Q-64 | Q-43、Q-51、Q-59、Q-64 | Q-43=存在/实现中暂定；Q-51=存在/实现中暂定；Q-59=存在/待答复；Q-64=存在/待答复 |
| common | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 | Q-48=存在/实现中暂定；Q-49=存在/待答复；Q-52=存在/实现中暂定；Q-56=存在/待答复；Q-58=存在/待答复；Q-59=存在/待答复 |

当前 `QUESTIONS.md` 编号：Q-42、Q-43、Q-44、Q-45、Q-47、Q-48、Q-49、Q-51、Q-52、Q-56、Q-58、Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69（共 21 条，一览合计 21）。

## 5. 缺口与待生成稿（PENDING，不当作已完成）

### 5.1 最终阶段（`--require-remote`）需补的证据

**条目缺详情 URL**（205）

- [user] user.epic 缺 detail_url（详情链接未确证补入）
- [user] user.feature.identity 缺 detail_url（详情链接未确证补入）
- [user] user.story.roster-write 缺 detail_url（详情链接未确证补入）
- [user] user.story.roster-list 缺 detail_url（详情链接未确证补入）
- [user] user.story.roster-read 缺 detail_url（详情链接未确证补入）
- [user] user.story.phone-text 缺 detail_url（详情链接未确证补入）
- [user] user.story.position-facts 缺 detail_url（详情链接未确证补入）
- [user] user.feature.profile 缺 detail_url（详情链接未确证补入）
- [user] user.story.profile-view-edit 缺 detail_url（详情链接未确证补入）
- [user] user.story.activity-workload-pending 缺 detail_url（详情链接未确证补入）
- [user] user.story.password-self 缺 detail_url（详情链接未确证补入）
- [user] user.feature.session 缺 detail_url（详情链接未确证补入）
- [user] user.story.logout-session 缺 detail_url（详情链接未确证补入）
- [user] user.story.login-authorization 缺 detail_url（详情链接未确证补入）
- [task] task.epic 缺 detail_url（详情链接未确证补入）
- [task] task.feature.record 缺 detail_url（详情链接未确证补入）
- [task] task.story.persist 缺 detail_url（详情链接未确证补入）
- [task] task.story.enums 缺 detail_url（详情链接未确证补入）
- [task] task.story.source-derivation 缺 detail_url（详情链接未确证补入）
- [task] task.feature.creation-review 缺 detail_url（详情链接未确证补入）
- [task] task.story.create 缺 detail_url（详情链接未确证补入）
- [task] task.story.review-scope 缺 detail_url（详情链接未确证补入）
- [task] task.story.review-state 缺 detail_url（详情链接未确证补入）
- [task] task.feature.termination 缺 detail_url（详情链接未确证补入）
- [task] task.story.terminate 缺 detail_url（详情链接未确证补入）
- [task] task.story.completion-rate 缺 detail_url（详情链接未确证补入）
- [task] task.feature.progress 缺 detail_url（详情链接未确证补入）
- [task] task.story.progress-pending 缺 detail_url（详情链接未确证补入）
- [task] task.feature.admin 缺 detail_url（详情链接未确证补入）
- [task] task.story.admin-crud 缺 detail_url（详情链接未确证补入）
- [task] task.story.top-ten-config 缺 detail_url（详情链接未确证补入）
- [task] task.story.admin-home-stats 缺 detail_url（详情链接未确证补入）
- [task] task.feature.field-list 缺 detail_url（详情链接未确证补入）
- [task] task.story.field-list 缺 detail_url（详情链接未确证补入）
- [task] task.story.detail 缺 detail_url（详情链接未确证补入）
- [task] task.feature.calendar 缺 detail_url（详情链接未确证补入）
- [task] task.story.calendar-levels 缺 detail_url（详情链接未确证补入）
- [task] task.story.calendar-month-cell 缺 detail_url（详情链接未确证补入）
- [task] task.story.calendar-month-picker 缺 detail_url（详情链接未确证补入）
- [task] task.feature.home 缺 detail_url（详情链接未确证补入）
- [task] task.story.home-readonly-expand 缺 detail_url（详情链接未确证补入）
- [journal] journal.epic 缺 detail_url（详情链接未确证补入）
- [journal] journal.feature.daily-write 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.record-fields 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.day-edit-record 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.save-before-report 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.no-ai-split 缺 detail_url（详情链接未确证补入）
- [journal] journal.feature.access-and-query 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.resource-permission 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.recent-journal-query 缺 detail_url（详情链接未确证补入）
- [journal] journal.feature.page-reading 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.history-read 缺 detail_url（详情链接未确证补入）
- [journal] journal.story.page-task-reference 缺 detail_url（详情链接未确证补入）
- [goal] goal.epic 缺 detail_url（详情链接未确证补入）
- [goal] goal.feature.record 缺 detail_url（详情链接未确证补入）
- [goal] goal.story.record-persist 缺 detail_url（详情链接未确证补入）
- [goal] goal.story.create-edit-identity 缺 detail_url（详情链接未确证补入）
- [goal] goal.feature.permission 缺 detail_url（详情链接未确证补入）
- [goal] goal.story.goal-permission 缺 detail_url（详情链接未确证补入）
- [goal] goal.feature.company-trends 缺 detail_url（详情链接未确证补入）
- [goal] goal.story.trends-goal-source 缺 detail_url（详情链接未确证补入）
- [goal] goal.feature.home-slot 缺 detail_url（详情链接未确证补入）
- [goal] goal.story.home-goal-blank 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.epic 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.feature.record 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.record-two-ends 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.unique-key-query 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.feature.write-guard 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.cross-dept-superior 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.write-with-task-review 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.feature.my-tasks 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.my-tasks-top-ten 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.home-tile-framing 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.feature.relation-display 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.task-face-two-kinds 缺 detail_url（详情链接未确证补入）
- [task-user] task-user.story.detail-assignees 缺 detail_url（详情链接未确证补入）
- [department] department.epic 缺 detail_url（详情链接未确证补入）
- [department] department.feature.record-and-head 缺 detail_url（详情链接未确证补入）
- [department] department.story.record-fields 缺 detail_url（详情链接未确证补入）
- [department] department.feature.create-and-scope 缺 detail_url（详情链接未确证补入）
- [department] department.story.create-and-appoint 缺 detail_url（详情链接未确证补入）
- [department] department.story.head-edit-scope 缺 detail_url（详情链接未确证补入）
- [department] department.feature.org-tree-presentation 缺 detail_url（详情链接未确证补入）
- [department] department.story.org-tree-dept-segment 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.epic 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.feature.membership 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.story.link-create 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.story.link-integrity 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.feature.facts 缺 detail_url（详情链接未确证补入）
- [user-department] user-department.story.query-and-tree 缺 detail_url（详情链接未确证补入）
- [team] team.epic 缺 detail_url（详情链接未确证补入）
- [team] team.feature.entity 缺 detail_url（详情链接未确证补入）
- [team] team.story.record-fields 缺 detail_url（详情链接未确证补入）
- [team] team.story.no-department-field 缺 detail_url（详情链接未确证补入）
- [team] team.story.derivation-facts 缺 detail_url（详情链接未确证补入）
- [team] team.feature.scoped-creation 缺 detail_url（详情链接未确证补入）
- [team] team.story.scoped-create-appoint 缺 detail_url（详情链接未确证补入）
- [team] team.feature.org-tree 缺 detail_url（详情链接未确证补入）
- [team] team.story.org-tree-team-node 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.epic 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.feature.membership 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.story.membership-write 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.feature.lead-add 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.story.lead-add-member 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.feature.key-query 缺 detail_url（详情链接未确证补入）
- [user-team] user-team.story.key-query-tree 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.epic 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.feature.entity-config 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.entity-triple 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.config-storage 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.jrpc-retired 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.feature.matrix-decision 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.authority-matrix 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.decision-facts 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.subordinate-hierarchy 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.feature.access-boundary 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.audit-qualification 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.system-report-exemption 缺 detail_url（详情链接未确证补入）
- [role-permission] role-permission.story.admin-login-access 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.epic 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.feature.record 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.record-granularity 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.feature.generation 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.system-triggered 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.saved-source-context 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.generate-three-sections 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.feature.model-contract 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.model-json-once 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.external-no-fallback 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.stale-result 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.feature.read 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.read-permission 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.feature.page 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.page-objective-data 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.page-reader 缺 detail_url（详情链接未确证补入）
- [ai-report] ai-report.story.page-no-fabrication 缺 detail_url（详情链接未确证补入）
- [common] common.epic 缺 detail_url（详情链接未确证补入）
- [common] common.feature.server-foundation 缺 detail_url（详情链接未确证补入）
- [common] common.story.layering 缺 detail_url（详情链接未确证补入）
- [common] common.story.response-errors 缺 detail_url（详情链接未确证补入）
- [common] common.story.health-config 缺 detail_url（详情链接未确证补入）
- [common] common.story.logical-delete 缺 detail_url（详情链接未确证补入）
- [common] common.story.tenant-reserve 缺 detail_url（详情链接未确证补入）
- [common] common.feature.scope-boundaries 缺 detail_url（详情链接未确证补入）
- [common] common.story.scope-info-first 缺 detail_url（详情链接未确证补入）
- [common] common.story.scope-ai-core 缺 detail_url（详情链接未确证补入）
- [common] common.story.scope-task-schedule 缺 detail_url（详情链接未确证补入）
- [common] common.story.scope-no-geo 缺 detail_url（详情链接未确证补入）
- [common] common.story.scope-role-permission 缺 detail_url（详情链接未确证补入）
- [common] common.feature.data-access 缺 detail_url（详情链接未确证补入）
- [common] common.story.db-connection 缺 detail_url（详情链接未确证补入）
- [common] common.story.schema-requests-split 缺 detail_url（详情链接未确证补入）
- [common] common.story.one-table-one-file 缺 detail_url（详情链接未确证补入）
- [common] common.story.migrations 缺 detail_url（详情链接未确证补入）
- [common] common.feature.api-contract 缺 detail_url（详情链接未确证补入）
- [common] common.story.contract-export 缺 detail_url（详情链接未确证补入）
- [common] common.story.contract-clients 缺 detail_url（详情链接未确证补入）
- [common] common.story.contract-ci 缺 detail_url（详情链接未确证补入）
- [common] common.feature.admin-web-hosting 缺 detail_url（详情链接未确证补入）
- [common] common.story.admin-hosting 缺 detail_url（详情链接未确证补入）
- [common] common.feature.containerized-deployment 缺 detail_url（详情链接未确证补入）
- [common] common.story.container-single 缺 detail_url（详情链接未确证补入）
- [common] common.story.container-config 缺 detail_url（详情链接未确证补入）
- [common] common.story.container-db-health 缺 detail_url（详情链接未确证补入）
- [common] common.feature.transport-security 缺 detail_url（详情链接未确证补入）
- [common] common.story.tls-transport 缺 detail_url（详情链接未确证补入）
- [common] common.story.tls-cert 缺 detail_url（详情链接未确证补入）
- [common] common.feature.self-contained-build 缺 detail_url（详情链接未确证补入）
- [common] common.story.offline-build 缺 detail_url（详情链接未确证补入）
- [common] common.feature.ci-pipeline 缺 detail_url（详情链接未确证补入）
- [common] common.story.ci-pipeline 缺 detail_url（详情链接未确证补入）
- [common] common.story.ci-quality 缺 detail_url（详情链接未确证补入）
- [common] common.story.coverage 缺 detail_url（详情链接未确证补入）
- [common] common.feature.ui-entrypoints 缺 detail_url（详情链接未确证补入）
- [common] common.story.entrypoints 缺 detail_url（详情链接未确证补入）
- [common] common.story.drag-single-line 缺 detail_url（详情链接未确证补入）
- [common] common.story.drag-stacked 缺 detail_url（详情链接未确证补入）
- [common] common.story.drag-consistency 缺 detail_url（详情链接未确证补入）
- [common] common.feature.ui-navigation 缺 detail_url（详情链接未确证补入）
- [common] common.story.field-nav-bottom 缺 detail_url（详情链接未确证补入）
- [common] common.story.field-nav-flip 缺 detail_url（详情链接未确证补入）
- [common] common.story.admin-shell 缺 detail_url（详情链接未确证补入）
- [common] common.story.admin-system 缺 detail_url（详情链接未确证补入）
- [common] common.feature.home-frame 缺 detail_url（详情链接未确证补入）
- [common] common.story.home-grid 缺 detail_url（详情链接未确证补入）
- [common] common.story.home-summary 缺 detail_url（详情链接未确证补入）
- [common] common.feature.spec-standards 缺 detail_url（详情链接未确证补入）
- [common] common.story.commit-format 缺 detail_url（详情链接未确证补入）
- [common] common.story.script-exec 缺 detail_url（详情链接未确证补入）
- [common] common.story.spec-granularity 缺 detail_url（详情链接未确证补入）
- [common] common.story.codearts-linkage 缺 detail_url（详情链接未确证补入）
- [common] common.story.codearts-ownership 缺 detail_url（详情链接未确证补入）
- [common] common.story.pr-format 缺 detail_url（详情链接未确证补入）
- [common] common.story.repo-layout 缺 detail_url（详情链接未确证补入）
- [common] common.feature.spec-naming 缺 detail_url（详情链接未确证补入）
- [common] common.story.naming-prefix 缺 detail_url（详情链接未确证补入）
- [common] common.story.naming-boundaries 缺 detail_url（详情链接未确证补入）
- [common] common.story.spec-migration 缺 detail_url（详情链接未确证补入）
- [common] common.feature.prototype-workflow 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-source-of-truth 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-branch 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-exemption 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-construction 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-apk 缺 detail_url（详情链接未确证补入）
- [common] common.story.proto-goal 缺 detail_url（详情链接未确证补入）

**主 SPEC 缺 CodeArts 关联区**（44）

- [backend--admin-web-hosting] backend--admin-web-hosting 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--ai-report] backend--ai-report 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--api-contract] backend--api-contract 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--containerized-deployment] backend--containerized-deployment 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--data-access] backend--data-access 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--data-model-common] backend--data-model-common 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--department] backend--department 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--goal] backend--goal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--journal] backend--journal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--role-permission] backend--role-permission 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--server-foundation] backend--server-foundation 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--task] backend--task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--task-user] backend--task-user 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--team] backend--team 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--transport-security] backend--transport-security 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user] backend--user 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user-department] backend--user-department 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user-team] backend--user-team 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-home] frontend--admin-home 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-organization] frontend--admin-organization 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-personnel] frontend--admin-personnel 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-shell] frontend--admin-shell 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-system] frontend--admin-system 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-task] frontend--admin-task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--client-entrypoints] frontend--client-entrypoints 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--design-language] frontend--design-language 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-ai] frontend--field-ai 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-calendar] frontend--field-calendar 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-home] frontend--field-home 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-journal] frontend--field-journal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-navigation] frontend--field-navigation 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-profile] frontend--field-profile 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-task] frontend--field-task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-task-detail] frontend--field-task-detail 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--ci-pipeline] procedure--ci-pipeline 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--prototype-workflow] procedure--prototype-workflow 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--spec-naming] procedure--spec-naming 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--code-style] standard--code-style 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--codearts-traceability] standard--codearts-traceability 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--pull-request-format] standard--pull-request-format 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--repo-layout] standard--repo-layout 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--scope-boundaries] standard--scope-boundaries 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--self-contained-build] standard--self-contained-build 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--test-coverage] standard--test-coverage 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）

- PENDING：无。

## 6. 失败项（FAIL）

- [user] `remote_detail_url_missing`：user.epic 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.feature.identity 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.roster-write 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.roster-list 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.roster-read 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.phone-text 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.position-facts 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.feature.profile 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.profile-view-edit 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.activity-workload-pending 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.password-self 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.feature.session 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.logout-session 缺 detail_url（详情链接未确证补入）
- [user] `remote_detail_url_missing`：user.story.login-authorization 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.epic 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.record 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.persist 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.enums 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.source-derivation 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.creation-review 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.create 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.review-scope 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.review-state 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.termination 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.terminate 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.completion-rate 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.progress 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.progress-pending 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.admin 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.admin-crud 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.top-ten-config 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.admin-home-stats 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.field-list 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.field-list 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.detail 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.calendar 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.calendar-levels 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.calendar-month-cell 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.calendar-month-picker 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.feature.home 缺 detail_url（详情链接未确证补入）
- [task] `remote_detail_url_missing`：task.story.home-readonly-expand 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.epic 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.feature.daily-write 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.record-fields 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.day-edit-record 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.save-before-report 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.no-ai-split 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.feature.access-and-query 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.resource-permission 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.recent-journal-query 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.feature.page-reading 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.history-read 缺 detail_url（详情链接未确证补入）
- [journal] `remote_detail_url_missing`：journal.story.page-task-reference 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.epic 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.feature.record 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.story.record-persist 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.story.create-edit-identity 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.feature.permission 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.story.goal-permission 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.feature.company-trends 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.story.trends-goal-source 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.feature.home-slot 缺 detail_url（详情链接未确证补入）
- [goal] `remote_detail_url_missing`：goal.story.home-goal-blank 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.epic 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.feature.record 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.record-two-ends 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.unique-key-query 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.feature.write-guard 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.cross-dept-superior 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.write-with-task-review 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.feature.my-tasks 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.my-tasks-top-ten 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.home-tile-framing 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.feature.relation-display 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.task-face-two-kinds 缺 detail_url（详情链接未确证补入）
- [task-user] `remote_detail_url_missing`：task-user.story.detail-assignees 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.epic 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.feature.record-and-head 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.story.record-fields 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.feature.create-and-scope 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.story.create-and-appoint 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.story.head-edit-scope 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.feature.org-tree-presentation 缺 detail_url（详情链接未确证补入）
- [department] `remote_detail_url_missing`：department.story.org-tree-dept-segment 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.epic 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.feature.membership 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.story.link-create 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.story.link-integrity 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.feature.facts 缺 detail_url（详情链接未确证补入）
- [user-department] `remote_detail_url_missing`：user-department.story.query-and-tree 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.epic 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.feature.entity 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.story.record-fields 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.story.no-department-field 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.story.derivation-facts 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.feature.scoped-creation 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.story.scoped-create-appoint 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.feature.org-tree 缺 detail_url（详情链接未确证补入）
- [team] `remote_detail_url_missing`：team.story.org-tree-team-node 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.epic 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.feature.membership 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.story.membership-write 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.feature.lead-add 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.story.lead-add-member 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.feature.key-query 缺 detail_url（详情链接未确证补入）
- [user-team] `remote_detail_url_missing`：user-team.story.key-query-tree 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.epic 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.feature.entity-config 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.entity-triple 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.config-storage 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.jrpc-retired 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.feature.matrix-decision 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.authority-matrix 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.decision-facts 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.subordinate-hierarchy 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.feature.access-boundary 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.audit-qualification 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.system-report-exemption 缺 detail_url（详情链接未确证补入）
- [role-permission] `remote_detail_url_missing`：role-permission.story.admin-login-access 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.epic 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.feature.record 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.record-granularity 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.feature.generation 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.system-triggered 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.saved-source-context 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.generate-three-sections 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.feature.model-contract 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.model-json-once 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.external-no-fallback 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.stale-result 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.feature.read 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.read-permission 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.feature.page 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.page-objective-data 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.page-reader 缺 detail_url（详情链接未确证补入）
- [ai-report] `remote_detail_url_missing`：ai-report.story.page-no-fabrication 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.epic 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.server-foundation 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.layering 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.response-errors 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.health-config 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.logical-delete 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.tenant-reserve 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.scope-boundaries 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.scope-info-first 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.scope-ai-core 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.scope-task-schedule 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.scope-no-geo 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.scope-role-permission 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.data-access 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.db-connection 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.schema-requests-split 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.one-table-one-file 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.migrations 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.api-contract 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.contract-export 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.contract-clients 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.contract-ci 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.admin-web-hosting 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.admin-hosting 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.containerized-deployment 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.container-single 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.container-config 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.container-db-health 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.transport-security 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.tls-transport 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.tls-cert 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.self-contained-build 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.offline-build 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.ci-pipeline 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.ci-pipeline 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.ci-quality 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.coverage 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.ui-entrypoints 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.entrypoints 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.drag-single-line 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.drag-stacked 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.drag-consistency 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.ui-navigation 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.field-nav-bottom 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.field-nav-flip 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.admin-shell 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.admin-system 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.home-frame 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.home-grid 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.home-summary 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.spec-standards 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.commit-format 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.script-exec 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.spec-granularity 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.codearts-linkage 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.codearts-ownership 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.pr-format 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.repo-layout 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.spec-naming 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.naming-prefix 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.naming-boundaries 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.spec-migration 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.feature.prototype-workflow 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-source-of-truth 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-branch 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-exemption 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-construction 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-apk 缺 detail_url（详情链接未确证补入）
- [common] `remote_detail_url_missing`：common.story.proto-goal 缺 detail_url（详情链接未确证补入）
- [backend--admin-web-hosting] `spec_footer_missing`：backend--admin-web-hosting 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--ai-report] `spec_footer_missing`：backend--ai-report 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--api-contract] `spec_footer_missing`：backend--api-contract 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--containerized-deployment] `spec_footer_missing`：backend--containerized-deployment 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--data-access] `spec_footer_missing`：backend--data-access 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--data-model-common] `spec_footer_missing`：backend--data-model-common 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--department] `spec_footer_missing`：backend--department 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--goal] `spec_footer_missing`：backend--goal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--journal] `spec_footer_missing`：backend--journal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--role-permission] `spec_footer_missing`：backend--role-permission 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--server-foundation] `spec_footer_missing`：backend--server-foundation 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--task] `spec_footer_missing`：backend--task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--task-user] `spec_footer_missing`：backend--task-user 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--team] `spec_footer_missing`：backend--team 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--transport-security] `spec_footer_missing`：backend--transport-security 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user] `spec_footer_missing`：backend--user 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user-department] `spec_footer_missing`：backend--user-department 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [backend--user-team] `spec_footer_missing`：backend--user-team 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-home] `spec_footer_missing`：frontend--admin-home 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-organization] `spec_footer_missing`：frontend--admin-organization 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-personnel] `spec_footer_missing`：frontend--admin-personnel 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-shell] `spec_footer_missing`：frontend--admin-shell 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-system] `spec_footer_missing`：frontend--admin-system 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--admin-task] `spec_footer_missing`：frontend--admin-task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--client-entrypoints] `spec_footer_missing`：frontend--client-entrypoints 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--design-language] `spec_footer_missing`：frontend--design-language 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-ai] `spec_footer_missing`：frontend--field-ai 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-calendar] `spec_footer_missing`：frontend--field-calendar 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-home] `spec_footer_missing`：frontend--field-home 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-journal] `spec_footer_missing`：frontend--field-journal 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-navigation] `spec_footer_missing`：frontend--field-navigation 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-profile] `spec_footer_missing`：frontend--field-profile 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-task] `spec_footer_missing`：frontend--field-task 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [frontend--field-task-detail] `spec_footer_missing`：frontend--field-task-detail 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--ci-pipeline] `spec_footer_missing`：procedure--ci-pipeline 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--prototype-workflow] `spec_footer_missing`：procedure--prototype-workflow 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [procedure--spec-naming] `spec_footer_missing`：procedure--spec-naming 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--code-style] `spec_footer_missing`：standard--code-style 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--codearts-traceability] `spec_footer_missing`：standard--codearts-traceability 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--pull-request-format] `spec_footer_missing`：standard--pull-request-format 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--repo-layout] `spec_footer_missing`：standard--repo-layout 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--scope-boundaries] `spec_footer_missing`：standard--scope-boundaries 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--self-contained-build] `spec_footer_missing`：standard--self-contained-build 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）
- [standard--test-coverage] `spec_footer_missing`：standard--test-coverage 缺 `## CodeArts 关联` 关联区（纳入范围主规格须在末尾记录关联）

## 7. 待父审查项（REVIEW）

- 无。

## 8. 观察项（INFO）

- [common] `text_observed`：14 条同类观察：epic.features[4].stories[0].acceptance[0] 含尖括号为模式记法或示例值；epic.features[4].stories[0].acceptance[0] 含草稿含 URL 字样（须确认不是需求项链接）；epic.features[4].stories[0].acceptance[1] 含尖括号为模式记法或示例值｜证据：浏览器访问 http://<host>:<port>/admins 时返回管理端应用的入口页面；入口页面加载完成后应用界面正常渲染，无因资源路径错误导致的空白页 ｜ 浏览器访问 http://<host>:<port>/admins 时返回管理端应用的入口页面；入口页面加载完成后应用界面正常渲染，无因资源路径错误导致的空白页 ｜ 浏览器直接访问 /admins/<任意客户端路由> 时返回管理端入口页面且应用渲染出该路由对应的界面
- [common] `declared_nonbusiness_standard_common`：10 条同类观察：common 声明非业务规格 standard--code-style（职责内：标准与流程按实际职责挂公共模块）；common 声明非业务规格 standard--repo-layout（职责内：标准与流程按实际职责挂公共模块）；common 声明非业务规格 standard--pull-request-format（职责内：标准与流程按实际职责挂公共模块）
- [frontend--admin-organization] `frontend_segmented_requirement`：frontend--admin-organization 的 Requirement「组织架构以树形结构呈现」由 5 个模块分段覆盖｜证据：department: department.story.org-tree-dept-segment；team: team.story.org-tree-team-node；user: user.story.roster-read；user-department: user-department.story.query-and-tree；user-team: user-team.story.key-query-tree
- [user] `same_module_multi_story`：2 条同类观察：frontend--admin-personnel 的同一 Requirement「完整的人员生命周期」由同模块 2 个 Story 拆分覆盖（允许）；frontend--admin-personnel 的同一 Requirement「人员管理以列表形式呈现」由同模块 3 个 Story 拆分覆盖（允许）｜证据：user.story.roster-write、user.story.roster-list ｜ user.story.roster-list、user.story.roster-read、user.story.position-facts
- [frontend--field-home] `frontend_segmented_requirement`：2 条同类观察：frontend--field-home 的 Requirement「主页四格固定标题与位置」由 4 个模块分段覆盖；frontend--field-home 的 Requirement「主页摘要允许详情阅读」由 4 个模块分段覆盖｜证据：common: common.story.home-grid；goal: goal.story.home-goal-blank；task: task.story.top-ten-config；task-user: task-user.story.home-tile-framing ｜ common: common.story.home-summary；goal: goal.story.home-goal-blank；journal: journal.story.history-read；task-user: task-user.story.home-tile-framing
- [journal] `same_module_multi_story`：frontend--field-journal 的同一 Requirement「当天编辑与历史阅读分区」由同模块 2 个 Story 拆分覆盖（允许）｜证据：journal.story.day-edit-record、journal.story.history-read
- [frontend--field-task-detail] `frontend_segmented_requirement`：frontend--field-task-detail 的 Requirement「任务的可见属性」由 2 个模块分段覆盖｜证据：task: task.story.detail；task-user: task-user.story.detail-assignees

## 9. 校验入口

```powershell
python openspec/codearts/audit/verify.py                    # 文本报告，FAIL 时退出码 1
python openspec/codearts/audit/verify.py --json             # 机器可读
python openspec/codearts/audit/verify.py --require-remote   # 最终严格模式（证据不全即 FAIL）
python openspec/codearts/audit/verify.py --require-remote --write-report openspec/codearts/audit/coverage.md
python openspec/codearts/audit/test_remote_stage.py         # 离线 fixture 验证（audit 内）
python openspec/codearts/audit/assoc_footer.py plan        # 关联区计划（只读，写 audit/assoc-plan.*）
python openspec/codearts/audit/assoc_footer.py render --spec <spec>       # 打印将写入的关联区（需 URL 确证）
python openspec/codearts/audit/assoc_footer.py apply  --spec <spec> --owner <key> --write
python openspec/codearts/audit/test_assoc_footer.py        # 关联区助手 fixture 验证
```

> 第 10–12 节是人工叙述（生成器重跑只产出第 1–9 节）；耐久副本见 `openspec/codearts/audit/audit-notes.md`。

## 10. 本轮阶段结论与后续（公共能力协作代理补充）

> 本节记录**第一轮（draft 阶段）**的结论与其时间点；其中「remote 阶段未开始」等描述已被第 11 节
> 取代。最终门槛以第 11 节与生成报告第 1–9 节（`--require-remote` 视图）为准。

### 10.1 阶段

- **draft 阶段已完成核验**：12 个模块目录均已存在 `draft.json`，全部解析成功；FAIL 0。
- **remote 阶段未开始**：`modules/*/remote.json` 一个都不存在，故本节不作任何远端完成度结论。
  脚本对远端只用证据判定：形状为 checkpoint-like（`items`/`modules` 字典，字段与
  `scripts/codearts_req.py` 的 `Checkpoint` 一致）时按脚本自身规则核对 issue_id 与
  详情链接；形状对不上支持脚本时不判通过/失败，只报 `remote_json_schema_unconfirmed` 待人工确认。
  **不猜测 remote.json 的最终 schema。**

### 10.2 运行期间草稿正在被修订（实证）

本次生成报告时读到的时间与哈希（生成报告第 1.1 节）显示草稿在核验期间仍在变化：

| 模块 | 首次派发后可见时间 | 本次读取时间 | 说明 |
|---|---|---|---|
| task-user | 17:54:40 | 18:00:53 | 已被对应代理修订 |
| role-permission | 17:55:06 | 18:00:21 | 已被对应代理修订 |
| ai-report | 17:55:27 | 18:05:38（另有 18:01:48 一次） | 连续修订 |
| common | 目录为空 | 18:03:42（15 Feature / 53 Story） | 草稿在本次核验期间才出现 |
| user | 17:50:44 | 18:07:19 | 第二次修订；18:06:21 那次运行报的 `source_not_declared` 与「缺组织树分段」在修订后消失 |
| task | 17:54:59 | 18:07:12 | 第二次修订；18:06:21 那次运行报的 6 处 `source_not_declared` 在修订后消失 |

同一会话内共观察到 4 个模块的二次修订（user、task、ai-report、task-user）与 1 次新稿出现（common）。
报告第 1–9 节绑定一次独立运行：`18:06:21` 那次为 FAIL 0 / REVIEW 9 / PENDING 1，
`18:07:40` 那次为 FAIL 0 / REVIEW 0 / PENDING 1，当时采用后者。
**主代理在草稿停止修订后需重跑**。脚本对「缺稿」始终报 PENDING 而不是算作已覆盖
（common 出现前后分别报 PENDING 26 → 1）。

### 10.3 已核到的真实覆盖（机制口径）

- 11 张业务表主规格 Requirement 全部由**本表所属模块**覆盖，无一遗漏、无一跨模块重复：
  user 9/9、task 15/15、journal 7/7、goal 4/4、task-user 6/6、department 3/3、
  user-department 3/3、team 5/5、user-team 4/4、role-permission 15/15、ai-report 12/12。
  与 `review.md` 首批四模块记录的 9 + 7 + 4 + 3 一致（本次为独立重算）。
- 前端页面 16 份、共 59 条 Requirement 均有覆盖；其中 `frontend--admin-shell` 3/3
  （role-permission 承担准入、common 承担布局导航）、`frontend--field-home` 6/6
  （goal/task/task-user/journal 分段 + common 四格框架）。
- 非业务后端 7 份、`standard--` 7 份、`procedure--` 3 份，共 17 份规格在 common 草稿中有覆盖，
  但**不作为逐条挂表的强制项**（生成报告第 3 节标为「观察（不要求逐条挂表）」/
  「不在逐条挂表范围」），避免把非业务标准强挂到业务表。44 = 11 业务后端 + 16 前端 + 17 非业务。
- 未决问题：12 个模块引用的 21 条编号全部命中当前 `QUESTIONS.md`（无编号漂移）；台账 21 条中
  其余条目未被任何草稿引用属正常（不要求每条都被引用）。

### 10.4 校验器灵敏度（故障注入探测，临时目录，未污染 modules/）

探测副本建在 `%TEMP%\codearts-audit-probe`，以 `--modules-dir` 指向副本运行真实规格与台账：

| 探测 | 注入 | 观察到的结果 |
|---|---|---|
| p1 | 假规格 `backend--ghost`、不存在的 Requirement 标题、`Q-999`、重复 Story key | FAIL 7、退出码 1 |
| p2 | `draft.json` 截断为非法 JSON | FAIL 1、退出码 1；该表 Requirement 转为 `business_primary_draft_missing`（PENDING，不冒充已覆盖） |
| p3 | checkpoint-like `remote.json`：verified 缺 issue_id、详情链接带 `access_token`、来源标识不在草稿中；另一模块为未知形状 | FAIL 3、退出码 1；另有 REVIEW（未知形状不判通过/失败） |

探测使用真实规格与真实台账，不复制一份实现来对拍（不写镜像实现测试）。

### 10.5 待父审查项

第一轮运行时 REVIEW 为 0，即没有留下必须人工裁决的机制性疑点。为便于父代理核对草稿演进，
记录本次会话中曾经出现、并已由对应模块修订消除的两类问题：

1. **草稿声明与实际来源不一致（已消除）**：`user`、`task` 的 `specs` 曾只声明后端主规格，Story 却
   引用前端页面规格（共 8 处）。18:07 的修订后 `source_not_declared` 归零。
2. **组织树缺 user 分段（已消除）**：`frontend--admin-organization` 曾由 department、team、
   user-department、user-team 分段覆盖而无 user 分段；department 的 Story 自述完整验收需 user 模块
   提供人员事实分段。18:07 的 user 修订后该提示消失。

仍建议父代理人工确认（脚本只给观察，不代判业务）：

3. **分段 Story 是否重复建设**：生成报告 INFO 节列出「同一 Requirement 跨模块/同模块多 Story」
   明细（组织树 4 段、主页四格与摘要各 4 段、任务详情 2 段）。本次未发现名称相似度 ≥0.80 的重复
   Story；主页四格框架归 common、具体任务就地展开归 task 的分工与任务书一致。
4. **100% 是机制口径**：覆盖判据是「来源 Requirement 标题精确存在」，不校验 Story 语义是否真正
   承接了该 Requirement。common 草稿一次性覆盖全部标准与流程（15 Feature / 53 Story），尤需人工抽样。

### 10.6 后续（前置条件）

远端全部录入并验证后，才会被串行派发「共享 frontend SPEC 关联区整合」任务；**届时才允许编辑
`openspec/specs/**`**。在此之前本代理只写 `audit/`，不改 `scripts/`、`modules/`、共享 SPEC/README，
不提交 Git、不改认证、不写远端、不新开代理。

## 11. 最终 remote 阶段验收能力（第二轮补充）

### 11.1 本轮新增的判据（全部复用支持脚本，不另立一套）

`verify.py` 新增 `--require-remote`（最终严格模式）、`--project-id`、`--repo-url`，以及「主 SPEC
关联区 norm」核对与「最终阶段需补证据」清单（生成报告第 3.2 / 3.3 / 5.1 节）。判据直接取
`scripts/codearts_req.py` 的当前实现：`Checkpoint.SCHEMA_VERSION=2`、`modules`/`items` 字段集、
状态语义、`compare_issue`、`validate_detail_url`、`build_description`（importlib 载入后调用）。

**顺带修复一处会让判据静默失效的缺陷**：支持脚本使用 `@dataclass`，直接 `exec_module()` 会因
`sys.modules` 未注册而由 `dataclasses` 抛 `AttributeError`，被 `except` 吞掉后
`support_module_loaded` 变为 `False`，所有「必须复用支持脚本」的判据静默退化为回退实现。
现已在载入前注册 `sys.modules`，并加了回归用例。

| 判据 | 实现口径 | 未满足时的严重度 |
|---|---|---|
| 12 模块齐全 | 每个模块目录都必须有 `remote.json` | 严格 FAIL / 草稿 PENDING |
| 草稿节点全覆盖 | `epic`/`feature`/`story` 每个 key 都要在 `items` 中 | 同上 |
| 真实 ID | `issue_id` 为整数，且与回读 `response.id` 一致 | 缺失同上；不一致=FAIL |
| verified | `state == "verified"`；其余（planned/creating/created_unverified/unknown_outcome）只算待补；`conflict`=FAIL | 同上 |
| 无 problems | 支持脚本 `problems` 必须为空 | verified 条目非空=FAIL |
| 模块 ID | `modules[远端模块名].state == verified` 且有整数 `module_id` | 同上 |
| 层级与父级 | `tracker_id` 5/6/7 对应 epic/feature/story；`parent_source_key` 与草稿层级一致且父级 verified；`response.parent_issue.id` 与父级 ID 一致 | FAIL |
| 分类模块 | `module_remote_name` 等于归一化后的远端模块名；`response.module.id` 等于模块 ID | FAIL |
| 详情 URL | `detail_url` 存在、https、含项目 ID、无凭据参数，且记录了 `detail_url_checked_at` | 缺失=严格 FAIL；非法=FAIL |
| 描述反向引用 | `来源标识：<key>` 正确；每个来源规格有可点击仓库链接；逐 `(spec, Requirement)` 与验收条件均保留 | FAIL |
| 描述等价 | 与支持脚本 `build_description` 重建结果逐字符一致 | 严格 FAIL / 草稿 REVIEW |
| 唯一性与归属 | 全项目 `issue_id` 唯一；同一来源 key 不得出现在两个模块；远端模块名与模块 ID 唯一；项目 ID 一致 | FAIL |
| 关联区 norm | 末尾 `## CodeArts 关联`：项目名+ID、四列表头、每行 `[ID 与标题](真实详情 URL)`、层级/模块与 checkpoint 一致、覆盖范围写出该行承载的 Requirement、全规格 Requirement 至少被一行覆盖；模板占位与「尚未录入」不算通过 | 缺失=严格 FAIL / 草稿 PENDING；不符=FAIL |

### 11.2 实测（第二轮读取时间 2026-10-10 18:27:45 +0800）

当时 10/12 模块已有 checkpoint、192 项全部 verified、0 条详情 URL；严格模式 FAIL 238 =
`remote_detail_url_missing` 192 + `spec_footer_missing` 44 + `remote_missing_final` 2，
草稿模式 FAIL 0 / REVIEW 0 / PENDING 56。192 项的 ID、状态、层级、父级、分类、描述反向引用、
描述重建等价、跨模块唯一性与来源归属全部通过。

### 11.3 最终阶段仍缺的证据

1. **确证详情 URL**：`DETAIL_ROUTE_TEMPLATE` 仍为 `None`，需真实路由证据后用 `record_detail_url`
   补 `detail_url` + `detail_url_checked_at`；在此之前严格模式必然 FAIL，不得以「大部分已录入」放行。
2. **主 SPEC 关联区**：44 份纳入范围规格末尾的 `## CodeArts 关联`（243 条 Requirement）；
   当前 44/44 缺失，0 行可对应到 checkpoint 工作项。
3. **实时回读**：脚本只核对离线证据；由主代理调用 `codearts_req.py verify` 做线上复核。

### 11.4 离线 fixture 灵敏度（19 个用例，全部通过）

fixture 只在 `audit/fixtures/`（`fixtures/specs/*/spec.md` 是带注记的样例规格；运行时目录
`fixtures/_run/` 用后即删），checkpoint 由用例按 `build_description` 真实格式生成，再注入故障并
断言到具体 code。覆盖：空 items/modules 不得通过、未 verified、缺 ID、重复 ID（同模块/跨模块）、
错 tracker/父级/模块分类、缺或带凭据的详情 URL、跨模块重复来源 key、描述反向引用四要素、
描述重建漂移、关联区缺失/占位/层级不符/链接不在 checkpoint/Requirement 未覆盖、「尚未录入」只能
PENDING、围栏与行内代码里的 `## CodeArts 关联` 不误判。

### 11.5 边界与待父审查项

- **纳入范围口径**：12 份草稿声明的 `specs` ∪ 实际来源 specs ∪ 登记表中的业务/前端主规格 = 44 份
  （243 条 Requirement）。若认为个别 `standard--`/`procedure--` 不该纳入，应调整草稿 `specs` 声明，
  而不是放宽脚本。
- **关联区覆盖是机制口径**（Requirement 标题出现 + 全规格至少被一行覆盖），不校验语义承接；
  `common`（15F/53S）仍需人工抽样。
- **共享前端 SPEC 关联区仍须串行整合**：待真实详情路由确证、远端全部完成后再动
  `openspec/specs/**`。

## 12. 关联区计划与写入助手（第三轮补充）

### 12.1 交付物

| 文件 | 作用 |
|---|---|
| `audit/assoc_footer.py` | `plan`（只读计划）/ `render`（打印将写入的关联区）/ `apply`（显式 `--write` 才落盘 SPEC）/ `check`（现有 footer 与计划比对） |
| `audit/assoc-plan.json` | 机器可读计划：44 份 SPEC 的行、真实 ID、URL 状态、覆盖列文本、阻断项、归属 |
| `audit/assoc-plan.md` | 可审查计划：分工、逐 SPEC 行清单、覆盖/未覆盖 Requirement、阻断项、写入规则 |
| `audit/test_assoc_footer.py` | 13 个离线 fixture 用例（计划映射、URL 门禁、写入语义、归属门禁、单元格合法性、**CRLF 字节保留**、清理边界、`--json` 输出） |

```powershell
python openspec/codearts/audit/assoc_footer.py plan                     # 任何人可跑，只读
python openspec/codearts/audit/assoc_footer.py render --spec backend--user
python openspec/codearts/audit/assoc_footer.py apply  --spec backend--user --owner user --write
python openspec/codearts/audit/assoc_footer.py apply  --owner audit --write      # 16 份前端串行
python openspec/codearts/audit/assoc_footer.py check  --owner common
```

### 12.2 计划口径（draft.sources → 真实 checkpoint）

- **行只引用实际覆盖该规格的工作项**：来自 `draft` 中 Story 的 `sources`（来源规格 + Requirement），
  再带上该 Story 所属 Feature 与该模块 Epic；不引用只覆盖别的规格的 Feature/Story。
- **Feature 覆盖列 = 其入选 Story 的来源 Requirement 并集**（精确标题）；
  **Epic 覆盖列 = 该模块对本规格的 Requirement 并集**，多模块共享规格时补机械分段说明
  `（<远端模块名> 段）`（可由 `audit/assoc-notes.json` 逐 source_key 覆盖，未提供则不加）。
- **绝不新建远端项**：计划只有引用，没有创建；页面分段不得另建工作项。
- 当前计划：**44 份 SPEC / 243 条 Requirement / 292 行**（12 Epic + 56 Feature + 137 Story 被多份
  规格复用引用），Requirement 覆盖完整（`incomplete_coverage = 0`）。

### 12.3 写入门禁（助手强制）

1. 每行必须 state=verified、有整数 issue_id、`detail_url` 存在、`detail_url_checked_at` 非空、
   URL 通过 `validate_detail_url` 且内含该 issue_id；任一不满足 → 该 SPEC 只出计划、拒绝写入
   （当前 292/292 行 `missing_url`，`writable = 0`，实测 44 份全部 blocked、退出码 1、无文件改动）。
2. `--owner` 必须与计划归属一致：11 份业务表后端 → 各自模块代理；17 份（7 非业务后端 +
   10 standard/procedure）→ `common`；16 份 `frontend--*` → `audit`。归错即拒绝。
3. `apply` 默认 dry-run，必须显式 `--write`；只替换/追加末尾 `## CodeArts 关联`，正文与规格内
   围栏模板逐字节不变（写入前后比对围栏片段，不一致则拒绝落盘）。
4. 重复执行为覆盖式更新（内容相同 → `identical` 不落盘；不同 → 覆盖），绝不重复追加；
  `check` 判 `differs`（内容与计划不一致）、`duplicate_footer`（多个关联区标题）、
  `spec_missing` 为失败；**`absent`（该规格尚未写入）不算 check 失败**——最终门槛由
  `verify.py --require-remote` 的 `spec_footer_missing` 判定，避免两处各有一套「完成」口径。
5. 单元格合法：`|` 转义为 `\|`、换行/制表折叠为空格；渲染结果再由解析器解析回来逐行核对，
   解析不符一律拒绝写入。

### 12.4 本轮顺带修掉的缺陷

1. **围栏/索引错位**：原先「先 `strip_code_fences` 再按下标切原文」在规格内已有围栏模板时会把正文
   切掉。现改为同一套围栏边界的 `real_footer_matches()`（保持原文偏移）+ `mask_code_fences()`
   （解析表格时屏蔽围栏内容），解析器与写入助手共用；fixture 里「围栏模板在前 + 真实 footer 在后」
   的用例已覆盖。
2. **stdout 载荷被污染**：`--json`/`--markdown` 与 `--write-report` 同用时，
   「报告已写入：…」提示改走 stderr，stdout 只剩单一可解析 JSON。已加回归用例。
   同时新增 `split_md_row()`：按未转义管线切分并还原 `\|`。
3. **Windows CRLF 字节保留（本轮最后发现并修复）**：写 SPEC 前用 `Path.read_text()` 读取会做
   universal-newline 转换（CRLF→LF），`detect_eol` 因此永远看不到真实换行，「正文逐字节不变」
   名不副实。现改为 `read_bytes().decode("utf-8")` 读取、`write_text(..., newline="")` 写入；
   并把围栏正则改为 CRLF 容忍（`[ \t]*\r?$`）——否则 CRLF 文本中围栏模板的收尾行匹配不上，
   模板内的 `## CodeArts 关联` 会被当成真实关联区，`locate_footer` 定位到模板处而把正文切掉。
   **只读实测：`openspec/specs/**` 44 份中 43 份是 CRLF**，该缺陷一旦落到真实写入就是全量正文改写。
   新增用例断言：CRLF 正文（含围栏模板）在 append/update 后**原正文 bytes 完全一致**、
   footer 保持 CRLF、全文无孤立 LF、重复执行字节不变。
4. **fixture 清理边界**：`fixtures/_run` 删除前先 `resolve()` 并断言父目录就是 `audit/fixtures`、
   目录名就是 `_run`，不满足即拒绝；满足时用同一个 Python 工具（`shutil`）删除。
   已加「拒绝 fixtures 之外的路径」用例，并实测清理后 `audit/` 内无 `_run` 残留。

### 12.5 当前状态与后续前置条件

- 实时核验（生成报告第 1–9 节）：**12/12 模块、205/205 项 verified、详情 URL 0/205、
  关联区 0/44**；严格模式 FAIL 249 = `remote_detail_url_missing` 205 + `spec_footer_missing` 44，
  无其他矛盾；草稿模式 FAIL 0 / REVIEW 0 / PENDING 56。
- 计划侧：44 份 `footer_state = absent`，`writable = 0`，全部被 URL 阻断；工具已就绪，
  一条 URL 确证即可按 SPEC 写入。
- 待用户提供真实工作项详情链接样例（71163314）确证路由并补 `detail_url` +
  `detail_url_checked_at` 后：模块代理用 `apply --spec <自己后端规格> --owner <自己> --write`；
  common 用 `--owner common`；16 份前端由本代理 `--owner audit` **串行**写入。
  在此之前不写任何 SPEC，也不猜路由。
