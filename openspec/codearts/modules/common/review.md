# 公共能力模块（common）草稿审查

- 模块：`common`／公共能力（非业务表，Epic `common.epic`）；代理 `b8aca348-c85b-4755-854d-7c126c1cbe92`。
- 阶段：第一阶段仅本地草稿。产物 `draft.json` 与 `features/*.json` 中间文件；未做远端写操作，未改共享 SPEC／README／脚本，未 Git 暂存提交切换，未动认证，未新开子代理。
- 规模：**1 Epic、15 Feature、53 Story**；`specs` 列全部 23 份来源主规格。
- 校验（脚本）：`backend` 7 份共 33 条 Requirement 与全部 `standard--`／`procedure--`／frontend 公共规格 Requirement **精确全覆盖、无错名、无多余引用、无重复 Story key**；仅 `frontend--admin-shell`、`frontend--field-home` 两处为**有意部分覆盖**（见第五节）。

## 一、backend 7 份 Requirement → Story

| 主规格 | Requirement（精确名） | 覆盖 Story |
|---|---|---|
| backend--server-foundation | 分层目录结构／服务层分为门面与模块／跨领域调用走实现层 | common.story.layering |
| | 统一响应体／全局异常处理 | common.story.response-errors |
| | 健康检查端点／分环境配置 | common.story.health-config |
| backend--data-model-common | 所有实体只做逻辑删除 | common.story.logical-delete |
| | 数据模型预留多公司的余地（＋ scope-boundaries 同义条） | common.story.tenant-reserve |
| backend--data-access | MySQL 连接 | common.story.db-connection |
| | 数据实体与通讯形状分处两个目录 | common.story.schema-requests-split |
| | 一个表一个文件 | common.story.one-table-one-file |
| | 表结构由版本化迁移脚本演进 | common.story.migrations |
| backend--api-contract | 契约导出 | common.story.contract-export |
| | 两端由契约生成 API 客户端 | common.story.contract-clients |
| | 契约链路纳入持续集成 | common.story.contract-ci |
| backend--admin-web-hosting | 托管／深链回退／基础路径一致／产物不入库（4 条） | common.story.admin-hosting |
| backend--containerized-deployment | 单一容器承载两端／镜像不含工具链 | common.story.container-single |
| | 运行时配置注入／资源受限运行 | common.story.container-config |
| | 数据库不对外暴露／数据持久化／容器健康检查 | common.story.container-db-health |
| backend--transport-security | 加密传输／明文不可用／健康检查兼容两态 | common.story.tls-transport |
| | 自签名含 IP SAN／证书不内嵌镜像／默认关闭经环境变量启用 | common.story.tls-cert（Q-52） |

## 二、standard 与 procedure → Story

| 主规格 | 条目数 | 覆盖 Story |
|---|---|---|
| standard--code-style | 7 | commit-format（署名／条目式／入库钩子）、script-exec（LF 与执行位）、spec-granularity（按表／按页面／迁移边界） |
| standard--codearts-traceability | 6 | codearts-linkage（关联区格式／真实链接／反向引用）、codearts-ownership（表页边界／公共归属／未录入待办） |
| standard--pull-request-format | 4 | pr-format |
| standard--repo-layout | 3 | repo-layout |
| standard--scope-boundaries | 8 | tenant-reserve（单公司预留）、scope-info-first（汇总为主／对内服务）、scope-ai-core（AI 核心链路）、scope-task-schedule（审核在范围内／排期只呈现）、scope-no-geo、scope-role-permission |
| standard--self-contained-build | 4 | offline-build |
| standard--test-coverage | 4 | coverage |
| procedure--ci-pipeline | 9 | ci-pipeline（编译／顺序／镜像／凭据／阻断／平台复用）、ci-quality（Actions 回归／漂移阻断／报告分离） |
| procedure--prototype-workflow | 15 | proto-source-of-truth、proto-branch、proto-exemption、proto-construction、proto-apk（Q-48／Q-49）、proto-goal |
| procedure--spec-naming | 8 | naming-prefix、naming-boundaries、spec-migration |

## 三、公共前端 → Story

| 主规格 | Requirement（精确名） | 覆盖 Story |
|---|---|---|
| frontend--client-entrypoints | 双入口结构／两套产物独立构建／共享代码边界／共用元素单一实现 | common.story.entrypoints |
| frontend--design-language | 单行横向拖动／两个拖动方向各有所指 | common.story.drag-single-line |
| | 堆叠超出纵向拖动 | common.story.drag-stacked |
| | 手势各处一致／提示不依赖颜色 | common.story.drag-consistency |
| frontend--field-navigation | 底部五入口／无导航外顶层页面 | common.story.field-nav-bottom |
| | 日志页与任务页互为两面、可翻转切换 | common.story.field-nav-flip |
| frontend--admin-shell | 左侧导航加右侧工作区／导航按业务闭环组织 | common.story.admin-shell |
| frontend--admin-system | 展示既有运行时信息／返回管理端首页 | common.story.admin-system |
| frontend--field-home | 主页四格固定标题与位置 | common.story.home-grid |
| | 主页摘要允许详情阅读（仅公共部分：四格保持／整体只读／不增「全部」入口；任务展开归 task、日志全文归 journal.story.history-read） | common.story.home-summary |

## 四、公共模块 Feature 分组

服务端基础（01／02）、数据访问与契约（03／04）、管理端托管与容器化部署（05／06）、传输安全（07）、内网自包含构建（08）、流水线与覆盖率（09）、双入口与共用呈现（10）、导航与外壳（11）、主页四格框架（12）、提交与规格规范（13）、命名与迁移（14）、原型流程（15）。

## 五、有意部分覆盖与跨模块边界

| 未纳入的 Requirement | 归属 | 理由 |
|---|---|---|
| frontend--field-home「公司十大任务读取管理端设置」 | task | 右上数据口径与设置 |
| frontend--field-home「个人关联任务展示前十条」 | task-user | 关联人事实 |
| frontend--field-home「本人日志展示近十个自然日」 | journal | 日志数据口径 |
| frontend--field-home「主页只读，任务可就地展开」 | task | 父代理纠正：具体任务就地展开整条归 task，common 不重复 |
| frontend--admin-shell「管理端登录须具备职位准入资格」 | role-permission | 准入判定与拒绝提示 |
| frontend--admin-home 统计信息 | task | 业务聚合，不归 common |
| 职位—权限矩阵、各业务表字段与操作 | role-permission 及各业务模块 | common 只引用，不重复建 Story |

- `frontend--field-home`「主页四格固定标题与位置」由 common 固定整体框架与四格标题位置；左上目标留空与 goal 数据接入、右上、左下、右下各自数据口径分别由 goal、task、task-user、journal 承接（goal 模块已各自引用该条）。
- 主页摘要只读：common 只覆盖「四格保持不变、整体不直接编辑业务内容、不新增『全部』入口」三项公共行为；任务就地展开合同归 task，日志摘要全文阅读的实际行为归 `journal.story.history-read`，common 不重复该动作、不新增页面职责或接口。`frontend--field-home`「主页摘要允许详情阅读」的公共部分由 `common.story.home-summary` 引用，日志与目标部分分别由 journal、goal 承接。
- `frontend--field-navigation` 两面与翻转控件为公共外壳归 common；两面业务内容归 journal／task。
- 跨表协作一律引用模块 key：`dependencies` = user、role-permission、task、task-user、journal、goal、ai-report。

## 六、未决问题（原样保留，未擅自定值）

| 问题 | 落点 Story | 保留方式 |
|---|---|---|
| Q-48 本机 Flutter/Dart AOT 编译崩溃 | proto-apk | 本机构建受阻时排除本机障碍，不移交 CI；不把工具链问题当作 CI 承担 APK 的理由 |
| Q-49 本机无 Android 设备与模拟器 | proto-apk | 收到答复前按选项 2 以 Windows 桌面构建验证，APK 照常交付 |
| Q-52 客户端如何信任自签名证书 | tls-cert | 只写服务端证书与握手事实，不选定系统库信任或指纹固定 |
| Q-56 按钮全覆盖暴露的规格未写项 | entrypoints（第 1 项）、field-nav-bottom（第 3 项）、field-nav-flip（第 4 项） | 不自行定登录失败转述、加载态修法、tooltip；第 5／6／7 项归 task／journal |
| Q-58 规格说不清或自相矛盾 | drag-single-line（第 2 项多行截断）、drag-consistency（第 3 项纵向提示是否一致） | 不补第三种截断规则、不增删渐隐提示；第 1 项日历省略号归 task，第 4 项「不阻断其余界面」随就地展开归 task |
| Q-59 管理端与横切审计冲突 | tenant-reserve（第 5 项租户列）、scope-ai-core 与 offline-build（第 6 项外网 AI 与构建）、contract-clients 与 entrypoints（第 3／4 项生成物与共享目录、一份或两份）、offline-build（第 7 项 APK 参数语境） | 原样保留冲突，不自行裁定谁让谁，不把 prototype 例外写成正式上线规则 |

## 七、自检

- `draft.json` JSON 可解析，结构符合 README：`schema_version`／`module_key`／`module_name`／`specs`／`dependencies`／`pending_questions`／`epic.features.stories`；每 Story 含 `key`／`name`／`description`／`acceptance`／`sources`／`dependencies`／`pending_questions`。
- `backend` 7 份 33／33 条 Requirement 精确覆盖；`standard--`／`procedure--` 全部条目覆盖；`sources` 名称均取自现存主规格，无错名、无占位。
- 未恢复职称、晋升通道、AI 日志拆解或衍生表；未创建 Task。

## 八、真实远端录入结果（已授权阶段）

命令：`python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/common/draft.json --apply`，随后 `verify --checkpoint openspec/codearts/modules/common/remote.json`。项目 `63a38a7675b34b5a8dfec42659837fe6`（爱与正义的火箭队）。草稿设计未改动。

| 项 | 值 |
|---|---|
| 分类模块 | **6020449**，远端名「公共能力」（`display_name` 同） |
| Epic | **71163317**「公共能力模块（非业务表）」 |
| Feature | **15**（tracker 6），全部挂在 Epic 之下 |
| Story | **53**（tracker 7），全部挂在对应 Feature 之下 |
| 合计工作项 | **69**，`state` 全部 `verified`，`problems` 全空 |

- 逐层验证：`verify` 退出码 **0**；69/69 项 `verified=true`；父级、tracker、module 与完整 description 逐项比对通过；无 `creating`／`unknown_outcome`／`conflict`，未触发任何重建。
- 约束遵守：无 Task／Bug；`intent` 仅含 `operation`／`tracker_id`／`name`／`parent_issue_id`／`module_id`，未设置 assignee、迭代、期限；`priority_id=2`、`status_id=1`（管理默认，不代表业务枚举）；响应中的 `assigned_user` 为服务端默认（创建者），`iteration` 为 null。
- 未决事项原样保留：Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 已随对应 Story 描述与「待确认事项」字段进入远端，未擅自定值。

## 九、遗留（不属于本模块范围）

- **SPEC 关联区**：真实详情链接路由尚未确证（cli-evidence §5），等待用户提供真实链接样本后由 CLI 支持代理启用构造；在此之前不写任何 SPEC、不写入推测链接。
- **共享 frontend 关联**：`frontend--` 公共规格的关联条目由唯一整合代理串行负责，本模块不处理。
- 已有 ID 保留：模块 6020449、Epic 71163317 及 15／53 个工作项 ID 已落 `remote.json`，后续增补复用不重建。

## 十、追踪链接与 SPEC 关联完成记录（本轮）

本轮只做本地追踪链接与 SPEC 末尾关联区：**未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读凭据、未改配置、未 Git 提交、未新开子代理**；草稿与远端层级（Epic 71163317／15 Feature／53 Story）未改动。

### 10.1 remote.json 详情链接（69 项）

- 方式：`importlib` 加载 `codearts_req.py`（正确注册 `sys.modules`），用 `Checkpoint` 与 `derive_detail_url(project_id, issue_id)` 构造，再经 `Checkpoint.record_detail_url(source_key, url)` 落盘与校验，**未手写绕过校验**。
- 样例核对：用户提供的真实 Story 71163314 链接与工具按 `/task/detail/{issue_id}` 路由构造的结果**完全一致**（`sample_matches_tool=True`）。
- 结果：**69/69** 条 `verified` 条目均写入 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at`；69 条 URL 互不相同且均以 `/task/detail/<issue_id>` 结尾，`detail_url_issue_id` 与条目 `issue_id` 逐条相等。
- 逐值保留：真实响应、描述、ID、状态与父级字段均未改动，仅新增上述三项与文件级 `updated_at`；`state` 仍全部 `verified`。

### 10.2 SPEC 末尾关联区（17 份非前端主规格）

- 命令：`python -B openspec/codearts/audit/assoc_footer.py apply --owner common --write`（未运行 `plan`，避免共享快照抢写）。
- 写入 **17 份**（7 份公共 backend ＋ 6 份 standard ＋ 3 份 procedure ＋ codearts-traceability），共 **79 行**关联：

| SPEC | 行 | SPEC | 行 |
|---|---|---|---|
| backend--admin-web-hosting | 3 | standard--code-style | 5 |
| backend--api-contract | 5 | standard--codearts-traceability | 4 |
| backend--containerized-deployment | 5 | standard--pull-request-format | 3 |
| backend--data-access | 6 | standard--repo-layout | 3 |
| backend--data-model-common | 4 | standard--scope-boundaries | 9 |
| backend--server-foundation | 5 | standard--self-contained-build | 3 |
| backend--transport-security | 4 | standard--test-coverage | 3 |
| procedure--ci-pipeline | 4 | procedure--prototype-workflow | 8 |
| procedure--spec-naming | 5 | | |

- 幂等与完整性：`check --owner common` → **17 identical，failures=0，退出码 0**；第二次 `apply --owner common --write` → **17 identical**，且 17 份文件 SHA256 前后一致（17/17 unchanged）。`git diff --numstat` 显示全部为**纯新增（删除 0 行）**，原正文与代码围栏未变。
- 边界：未创建 `backend--common`（不存在该文件，`Test-Path=False`）；只写归属 `common` 的 17 份非前端 SPEC，全部 16 份 frontend（含本模块覆盖的页面）由 audit 串行负责，本模块未触碰；覆盖归属与 Story 数量未改，未新增 Story。

### 10.3 本轮修改文件

- `openspec/codearts/modules/common/remote.json`（补 69 项 `detail_url`／`detail_url_issue_id`／`detail_url_checked_at`／`updated_at`）
- `openspec/codearts/modules/common/review.md`（本节）
- 上述 17 份非前端主规格 `spec.md` 末尾 `## CodeArts 关联` 区（工具生成，纯追加）

### 10.4 未决业务问题仍保留

Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 未解决、未定值；草案业务正文与 `QUESTIONS.md` 未改。共享 frontend 关联、以及真实链接样本以外的其他 SPEC 关联，均由 audit 整合代理负责。