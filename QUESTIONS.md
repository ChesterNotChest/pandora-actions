# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 数据与接口约定 | 0 |
| 任务 | 5 |
| 用户与AI | 11 |
| 前端边界 | 4 |
| 接口联调 | 3 |
| 组织 | 8 |
| 用户与AI分支审查 | 11 |
| 合计 | 42 |

## Q-105 完成率的统计作用域

- **要决定什么**：完成率按全公司、查看者可见范围还是仅本人统计；是否受任务查看权限收窄。
- **现状与影响**：`backend--task` 的「完成率分子仅统计已关闭任务」未说明完成率的作用域：全公司，还是当前查看者的可见范围，还是仅本人。本次实现为全公司范围，不按查看者收窄；入口要求已认证，但不把聚合收窄到个人。若应为「本人」或「可见范围」，聚合的读取语义与权限判据都要改；「集合与详情判据一致」这条也会延伸到聚合上。
- **依据**：`backend--task` 的「完成率分子仅统计已关闭任务」。

## Q-106 `month` 参数是否允许查询任意历史月份

- **要决定什么**：是否允许指定其它月份；历史月份是否受任务可见范围限制；若只允许当前月，是否删除 `month` 参数。
- **现状与影响**：`backend--task` 的「默认使用当前自然月」中「默认」二字暗示可以指定其它月份，但规格未说明是否允许查询任意历史月份。本次保留可选参数 `month=YYYY-MM`，不传取当前自然月（东八区）。若只允许当前月，这个参数是没有需求的接口面；若允许查历史，需要确认历史月份是否受可见范围限制。
- **依据**：`backend--task` 的「默认使用当前自然月」；`month=YYYY-MM`。

## Q-108 接口路径与分页参数命名未在规格固定

- **要决定什么**：是否把路径与分页参数命名写进规格并作为跨模块统一约定。
- **现状与影响**：`standard--api-read-pattern`、`standard--backend-api-contract` 只定义读取形状，不规定路径与分页参数命名。合并 dev 后分页已统一为共享零起始 `PageResult`（`page` 0 基、`size` 1–100、`items/page/size/total/last`）；任务路径仍取 `/api/tasks`，`status` 可重复，`month=YYYY-MM`。路径与参数命名仍未在规格固定；各模块若继续自定接口面，两端客户端仍会出现多套调用约定。
- **依据**：`standard--api-read-pattern`、`standard--backend-api-contract`；共享 `PageResult`；`/api/tasks`。

## Q-109 已关闭任务能否被一般编辑改内容

- **要决定什么**：已关闭任务是否允许一般编辑；若允许，改内容后状态是否仍为已关闭、是否影响完成率。
- **现状与影响**：`backend--task` 的「已关闭任务 SHALL NOT 再次提交」禁止已关闭任务再次提交，但未说明它能否被一般编辑改内容。本次把已关闭当终态：一般编辑返回 `STATE_CONFLICT`。这是解释而非规格明文。若允许改内容，需要定义「内容变了、状态仍是已关闭」的口径以及它是否影响完成率。
- **依据**：`backend--task` 的「已关闭任务 SHALL NOT 再次提交」；一般编辑路径。

## Q-112 任务—用户、用户—团队关系的端点与请求／响应形状

- **要决定什么**：两类关系接口的端点、请求／响应形状与分页参数是否写进规格。
- **现状与影响**：`backend--task-user`、`backend--user-team` 全文定义行为、错误映射与「按任一端查询」，但未规定端点、请求／响应形状与分页参数。合并 dev 后分页已统一为共享 `PageResult`；关系读取仍只返回两端标识，姓名与团队名由用户／团队模块的读取接口提供。端点与形状仍未在规格固定；若各模块继续自定路径，两端客户端会出现多套调用约定。
- **依据**：`backend--task-user`、`backend--user-team` 全文；共享 `PageResult`。

## Q-79 `ai_report` 增加 `source_digest` 一列

- **要决定什么**：是否确认报表列集增加 `source_digest` 并同步设计文档 3.3.3 表 3-12；已定的 SHA-256 核验方案不重新讨论。
- **现状与影响**：`backend--ai-report` 的「报告更新只采用当前已保存原文」要求「提交报告前核验该输入仍是当前日志原文」「过时的生成结果不得覆盖新原文对应的报告」。日志表没有版本列，所以「版本」这个事实没有现成的落点。2026-10-17 已按以下处理：不取日志版本号，改取被分析原文的 SHA-256，写入 `source_digest`；核验与写入压进同一条 SQL（`INSERT ... SELECT ... WHERE journal.content = :原文 ON DUPLICATE KEY UPDATE`），判据不依赖进程内锁、也不依赖时钟，跨实例成立。表 3-12 的列集之外增加一列 `source_digest VARCHAR(64) NULL`，设计文档的列集需同步；报告模块会读 `journal` 表的当前内容 —— 这是规格「提交前核验」要求的读，只读该行、只比对内容。
- **依据**：`backend--ai-report` 的「报告更新只采用当前已保存原文」；设计文档 3.3.3 表 3-12；`source_digest` 写入 SQL。

## Q-80 生成失败的记录放在进程内

- **要决定什么**：接受重启丢失，还是给报告表加列／另建表来持久化最近一次失败。
- **现状与影响**：`backend--ai-report` 的「报告读取显式区分缺席与失败」要求「同一天已存在旧报告而最近一次生成失败」必须与「存在既有报告」可区分，但报告表只存成功结果，失败没有落点。本次用进程内的一份尝试记录解决。代价是服务重启后这条记录丢失，读取会退化成「有报告、无最近尝试」。要彻底解决需要给报告表加列或另建一张表，两者都要动表设计。
- **依据**：`backend--ai-report` 的「报告读取显式区分缺席与失败」。

## Q-81 首个管理员的引导与「首次登录授权引导」的形态

- **要决定什么**：首个管理员如何产生（部署配置还是引导创建）；「首次登录授权引导」是否必须、由哪份规格承载；初始密码是否必须首次登录修改。
- **现状与影响**：`backend--user` 要求账号由具备管理权限的人员建立并自动生成初始密码，同时不提供自助注册；两者同时成立时，第一个管理员从哪来没有答案。设计文档 4.5.1（1）写「首次登录，完成授权引导后，方可继续」，但 `backend--user` 规格里没有这条要求，且「引导创建」被列为一条密码写入路径。本次按「空库启动时从部署配置建立首个管理员」处理（配置缺失只打警告、不阻断启动），并把「首次登录必须先改初始密码」当作未实现。两条都需要明确。
- **依据**：`backend--user` 的「账号由具备管理权限的人员建立并自动生成初始密码」；设计文档 4.5.1（1）。

## Q-82 口令强度规则未定

- **要决定什么**：最短长度、字符类别、弱口令表等口令强度规则；是否接受当前最小规则。
- **现状与影响**：`backend--user` 的「密码只以带盐不可逆散列持久化」「用户可修改自己的密码」要求「新密码不被接受」时返回 `VALIDATION_FAILED`，但没有给出可接受的口令规则（最短长度、字符类别、是否禁弱口令表）。本次取最小合理规则：非空、不少于 8 个字符、UTF-8 编码不超过 72 字节（BCrypt 的有效输入上限，超过会被静默截断）。规则过松，需要需求方定档。
- **依据**：`backend--user` 的「密码只以带盐不可逆散列持久化」「用户可修改自己的密码」。

## Q-83 用户资料不返回部门与团队归属

- **要决定什么**：用户—部门归属与组织树查询归用户模块还是独立 Epic；用户资料是否要返回部门与团队。
- **现状与影响**：设计文档 4.5 把用户与部门的归属关系、以及「以某人为中心返回相邻一层」的组织树查询都算进用户模块，类设计里也列了 `UserDepartment` / `UserDepartmentRepository`；但规格库与排期把「用户—部门关系」「用户—团队关系」列为独立 Epic。本次归属关系与组织树查询一概未实现，用户资料因此不返回部门与团队。若组织树查询实际归用户模块，需要补回。
- **依据**：`backend--user`（用户记录职位联系信息与个人信息）、`backend--user-department`、`backend--user-team`、设计文档 4.5.1（3）与 4.5.2 类设计。

## Q-84 报告生成在本分支没有发布者

- **要决定什么**：无；按该接缝执行，保留处理留痕。
- **现状与影响**：`backend--ai-report` 的「触发时机为日志变动之后」要求报告生成由日志原文保存成功后的事件触发；实现时日志模块尚未落地，本分支没有发布者。2026-10-17 已按 dev 日志模块的接缝处理：实现 `JournalReportPort`（`InsightService`），自建事件通道已删除；`JournalService` 在原文提交后同步调用，失败只影响 `JournalSaveResult`，不回滚原文。端到端链路在真实环境可用；生成在保存请求线程内完成（受 `AI_READ_TIMEOUT_SECONDS` 约束），报告慢了会拖慢保存响应 —— 这是日志模块既定的接缝形态，不是本分支另加的选择。
- **依据**：`backend--ai-report` 的「触发时机为日志变动之后」；`backend--journal`；`JournalReportPort`、`InsightService`。

## Q-85 MBTI 的取值校验范围

- **要决定什么**：MBTI 是只校验四个字母，还是必须属于十六型之一。
- **现状与影响**：`backend--user` 的「用户记录职位联系信息与个人信息」与设计文档 3.3.3 表 3-2 把 `mbti VARCHAR(4)` 定为「仅作 AI 上下文与展示」，但没定可接受取值是「十六型之一」还是任意四字母。本次只校验「四个字母」并统一转大写；不校验是否十六型之一。若要求严格，会把 `INFPX` 这类输入也挡在门外。
- **依据**：`backend--user` 的「用户记录职位联系信息与个人信息」；设计文档 3.3.3 表 3-2。

## Q-86 报告输出的「一次性 JSON」与「弱 Agent 式工具调用」表述冲突

- **要决定什么**：以「一次性 JSON」还是「弱 Agent 式工具调用」为准；若选后者，需要改掉前者并重新说明校验与写入方式。
- **现状与影响**：`backend--ai-report` 的「模型输出为一次性 JSON，键为固定集合；报告内容经校验后整体写入」中，同一份规格一处要求「一次性 JSON，SHALL NOT 采用长链多工具逐个调用的形式」，另一处写「以弱 Agent 式工具调用完成新建或更新」。两句话指向两种实现。本次按前者实现（一次请求、一个完整 JSON、服务端统一校验），未做任何工具调用编排。若需求方要的是后者，需要把前者改掉并重新说明。
- **依据**：`backend--ai-report` 的「模型输出为一次性 JSON，键为固定集合；报告内容经校验后整体写入」。

## Q-87 可信代理边界未定

- **要决定什么**：代理链的信任边界与转发头采信范围；多层代理／CDN 的部署规范由谁定义、覆盖到什么程度。
- **现状与影响**：`standard--backend-transport-security` 与 `backend--user` 的「登录失败按账号与来源两个维度频控」中，来源维度的频控依赖客户端地址，而部署形态是反向代理之后，请求的来源地址是代理的。代理链的信任边界与 `X-Forwarded-For` 的采信范围在规格里没有规定。2026-10-18 当前实现：默认只使用 TCP 对端地址，不按私网或回环地址自动信任转发头；部署方可用 `AUTH_TRUSTED_PROXIES` 显式声明可信对端地址／IPv4 CIDR，仅对匹配的直接对端采信转发头。多层代理／CDN 应如何构造、清洗和逐跳校验来源链仍需部署规范明确，当前实现不宣称覆盖任意代理链。
- **依据**：`standard--backend-transport-security`；`backend--user` 的「登录失败按账号与来源两个维度频控」；`AUTH_TRUSTED_PROXIES`。

## Q-94 本人资料修改与职位变更的字段边界

- **要决定什么**：是否将职位变更限制为管理员维护、普通本人编辑仅修改姓名、年龄、电话号码与 MBTI？如需其他职位任命路径或字段限制，应明确授权者及其边界，不能由页面可见性代替服务端校验。与 `Q-feat-ai-user-09` 的职位变更授权问题相邻，但本条只定本人资料可写字段，不替该条作答。
- **现状与影响**：`backend--user` 的「用户记录职位联系信息与个人信息」「用户读写采用用户资源权限」、`backend--role-permission` 的「权限矩阵决定放行结果」、`frontend--field-profile` 的「修改个人信息」、`frontend--admin-personnel` 的「完整的人员生命周期」之间，用户记录含姓名、年龄、职位名、电话号码与 MBTI，职位名又用于权限判定；用户增改对非管理员采用「自己」准则，但普通资料修改的可写字段没有明确区分职位名。若把本人记录的所有字段都开放编辑，会允许经普通本人资料路径改变权限来源；若把本人资料整体设为只读，又违背已有自己准则。影响 APP 本人资料表单、Web 本人行与人员变更表单、用户更新请求的字段级校验；已有资源权限矩阵不因此自动调整。
- **当前处理**：图稿与本人资料页面继续提供普通资料编辑，用户 id 与职位名只读；管理员人员管理保留既有职位枚举。答复前不通过普通本人编辑路径开放权限来源字段，不将该边界写回为已确认业务要求；服务端字段授权及实际接口仍待确认，不表示接口已实施。相关图稿及索引只指向本问题，不重复维护问题正文。
- **依据**：上述 `backend--user`、`backend--role-permission`、`frontend--field-profile`、`frontend--admin-personnel` 的对应条款。

## Q-95 AI 报告手动触发与失败重试

- **要决定什么**：当前不决策。恢复该议题时需先明确：主动重试是否仅限本人当日最近一次失败，或也允许重试可查看的他人／历史报告？查看资格不等于生成触发资格；需明确服务端校验与系统执行入口，不把重试解释为用户可直接写入报告内容或扩大 `airp:edit` 权限。结论确认后由前后端规格同步定义重试、进行中与失败反馈。
- **现状与影响**：用户已明确暂缓「手动触发 / 生成失败后点击重试」；后续单独确认后再落规格，不阻断当前工作。仍按 `backend--ai-report` 执行：当天日志新增或改写成功保存后由系统自动触发生成，同一用户同一天最多一份报告；模型输出不合格时内部至多一次重采样，不等于用户主动重试；普通下拉刷新只读现有客观数据与报告，不重新发起生成；生成失败时如实提示失败，旧报告按其报告日期继续可读。以上继续执行，本轮不因搁置而改变。
- **已搁置**：本轮不开放任何手动生成入口，不为失败态提供重试按钮，不新增 `airp:edit` 权限，也不以页面可见性代替服务端校验。
- **既有版本保护**：`backend--ai-report` 的「报告更新只采用当前已保存原文」已要求写入前核验日志输入版本，过时结果不得覆盖当前原文对应的报告；此项不再列为规格缺口。未来若恢复主动重试议题，应沿用该约束并补清重复触发的复用或作废规则。
- **图稿现状**：`frontend--field-ai` 失败态维持现有呈现（如实提示失败 + 旧报告按自身日期可读 + 下拉只重读），不新增手动生成或重试入口，与本搁置一致。
- **依据**：`backend--ai-report` 的「触发时机为日志变动之后」「报告内容经校验后整体写入」「报告更新只采用当前已保存原文」；`backend--role-permission` 的「用户权限不约束系统报告生成」；`frontend--field-ai` 的「报告日期与生成失败如实呈现」。

## Q-97 表单字段的可空、长度及密码策略缺少统一口径

- **要决定什么**：统一姓名、年龄、电话及 MBTI 的可空和边界；本人改密的口令策略；日志两部分的保存校验口径。
- **现状与影响**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel`、`backend--journal`、`frontend--field-journal` 之间，独立实现曾分别给姓名设置 50／64 字上限、年龄设置 1／0 的下限，并给本人改密增加至少 8 位限制；主规格没有这些数值。日志规格要求当天工作与未来计划两部分，但未明确是否允许只填写其中一部分。最终具体 API 契约同样需要反映已确认规则，不能由页面各自推断。
- **当前处理**：仅保留明确必填、整数类型、确认密码一致等必要的输入结构检查；未规定的长度、年龄上限和密码强度不在前端自行阻断。保留两段日志编辑，不擅自要求每段均非空；服务端的字段拒绝如实反馈且保留草稿。已选的临时校验不得当成已确认需求写回主规格。
- **依据**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel`、`backend--journal`、`frontend--field-journal`。

## Q-98 部门老总修改部门记录的页面入口边界

- **要决定什么**：部门老总能否在组织架构页面编辑本人负责部门的名称及部门负责人；若不能，前后端规格按哪一边对齐。
- **现状与影响**：`frontend--admin-organization` 的「组织架构以树形结构呈现」将部门老总的维护范围写为“仅维护本人负责部门下的团队及负责人”，`backend--department` 的部门增改规则则允许部门老总修改本人负责的部门记录。部门名称等记录编辑是否应在本页面提供入口，两份描述没有明确对齐。影响部门老总能否在组织架构页面编辑本人负责部门的名称及部门负责人；不改变其可见组织范围，也不扩大团队或成员维护权限。
- **当前处理**：页面暂按前端更窄的明确描述，仅向管理员与创始人提供部门记录维护，部门老总继续维护本部门下团队及负责人。该选择不写回为已确认需求，后端仍独立校验授权；待结论后对齐两份规格及相应入口测试。
- **依据**：`frontend--admin-organization` 的「组织架构以树形结构呈现」；`backend--department` 的部门增改规则。

## Q-115 现有集合缺少页面搜索与日历范围所需的服务端过滤

- **要决定什么**：不是重新决定业务规则；需要服务端定义搜索字段、日期区间交集及分页口径，并明确本期是否提供这些过滤能力。
- **现状与影响**：`frontend--admin-personnel`、`frontend--admin-task`、`frontend--design-language` 的分页按需读取依赖 `UserController.list`、`TaskController.list`，但现有生成契约没有关键字参数，管理页面搜索不能在服务端得到过滤后的分页及总数；适配器明确提示不可用。人员跨状态列表通过两个状态的总数和所需分页组合读取。日历没有任务起止范围参数，当前需读取可见任务后再筛选日期，大数据量时无法只传输可见范围内的任务。
- **待办**：协调服务端定义搜索字段、日期区间交集及分页口径，重新导出契约后接入；普通状态分页已按现有接口接通。公司十大任务的旧独立配置已按 Q-107 的用户确认退役，不再作为待补接口。
- **依据**：`frontend--admin-personnel`、`frontend--admin-task`、`frontend--design-language` 的分页按需读取；`UserController.list`、`TaskController.list`。

## Q-116 任务内容与关联人修改分为两个提交

- **要决定什么**：不是重新决定业务规则；需要服务端提供同事务更新的合同，或明确分阶段结果，不能由前端自行假定原子性。
- **现状与影响**：`backend--task`、`backend--task-user` 与 `TaskController` 的一般编辑／重新提交、关联人替换之间，新建任务可同时携带关联人并原子写入，但一般编辑和重新提交的请求未携带关联人；页面完整编辑需要先提交内容，再提交关联人。第二步拒绝或网络失败时第一步可能已经提交，无法把一次表单保存视为整体原子成功。两端任务 API 适配器受此限制。
- **待办**：由服务端提供同事务更新的合同，或明确分阶段结果；前端应保留未完成草稿并如实反馈已提交阶段，不自动回滚或假报整次成功。相应关联人变化的状态重判歧义仍归 Q-89。
- **依据**：`backend--task`、`backend--task-user`；`TaskController` 的一般编辑／重新提交和关联人替换；两端任务 API 适配器。

## Q-117 可选资料字段清空无法由现有更新请求表达

- **要决定什么**：不是自行定义 null 的新语义；需要逐字段确认缺省、null、空文本的更新语义，并以服务端派生契约支持。
- **现状与影响**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel` 与 `UserService` 资料更新路径及生成请求 DTO 之间，可选字段的空值在当前后端可能被解释为不修改，不能稳定区分保留和清空。适配器遇到不能表达的清空操作明确提示并保留输入，不把服务端保留原值说成已清空。
- **待办**：逐字段确认缺省、null、空文本的更新语义，以服务端派生契约支持后接入。MBTI 的有效取值仍归 Q-85，字段长度和可空业务边界仍归 Q-97，不在本条重复决定。
- **依据**：`backend--user`、`frontend--field-profile`、`frontend--admin-personnel`；`UserService` 资料更新路径及生成请求 DTO。

## Q-90 团队长对本人负责团队的修改范围

- **要决定什么**：团队长能否修改本人负责团队的名称；若可以，是拆端点还是在规格中把名称修改纳入成员维护资格。
- **现状与影响**：`openspec/specs/backend--team/spec.md` 的「团队组织操作 SHALL 同时核验…」中，条款「团队长 SHALL NOT 凭成员维护资格创建团队、任命团队负责人或修改团队部门归属」禁止团队长创建团队、任命负责人与改属，但未说明他能否修改本人负责团队的名称。修改端点同时承载名称与负责人，本轮因此一律拒绝团队长的修改请求 —— 不放行未被确认的能力。若需求方希望团队长能改团队名，需要把名称与负责人拆成两个端点，或在规格中写明这一项属于其成员维护资格。
- **依据**：`openspec/specs/backend--team/spec.md` 的「团队组织操作 SHALL 同时核验…」；条款「团队长 SHALL NOT 凭成员维护资格创建团队、任命团队负责人或修改团队部门归属」。

## Q-91 移除用户—部门关系时部门本身不存在

- **要决定什么**：部门本身不存在时，移除关系应保持成功还是返回 `NOT_FOUND`。
- **现状与影响**：`openspec/specs/backend--user-department/spec.md` 的「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」中，「关系不存在」是否包含「部门本身不存在」未说明。本轮按 `NOT_FOUND` 处理：维护资格必须针对一个真实部门判定，部门不存在时无从判断调用方是否有权维护它，报成功会掩盖这一点。若需求方认为对不存在的部门移除也应答成功，需要改这一处判定。
- **依据**：`openspec/specs/backend--user-department/spec.md`；条款「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」。

## Q-99 创建团队时未强制提供负责人

- **要决定什么**：无新业务决策；按现有规格补齐创建路径对负责人缺失、显式 null 的校验。
- **现状与影响**：`openspec/specs/backend--team/spec.md` 的「团队接口面」要求创建请求携带所属部门标识与负责人标识；`CreateTeamRequest.java`、`TeamService.java` 中创建 DTO 允许 `leaderId` 为空，服务的 `requireExistingLeader` 与部门归属校验也直接跳过空值，因此可创建未任命负责人的团队。更新时清空负责人是另一条已明示的语义，不应据此放宽创建要求。创建行为不符合现有规格。
- **待办**：补齐创建路径校验及缺失、显式 null 的回归验证；不将部门创建允许暂不任命的规则直接套用于团队创建。
- **验证边界**：复查版本仍保留上述路径，新增业务集成测试也用空负责人创建团队，测试通过不能证明该行为符合规格。
- **依据**：`openspec/specs/backend--team/spec.md` 的「团队接口面」；`pandora_server/src/com/pandora/server/requests/CreateTeamRequest.java`、`services/TeamService.java`（后者相对 `pandora_server/src/com/pandora/server/`）。

## Q-100 并发重复新增部门归属未保证成功幂等

- **要决定什么**：无新业务决策；按现有幂等规格实现跨事务有效的写入。
- **现状与影响**：`openspec/specs/backend--user-department/spec.md` 的「关系维护在接口层的幂等语义」要求重复新增保持成功幂等；`UserDepartmentService.add`、`UserDepartmentRepository`、`V14__user_department.sql` 先按用户与部门查询、未命中再插入。两个请求可同时读到不存在，随后其中一个插入触发 `(user_id, dept_id)` 唯一键异常；当前没有原子写入或等效的并发幂等处理，可能返回 500，而非重复新增仍成功。顺序重复提交虽可成功，并发重复提交仍可能失败。
- **待办**：实现跨事务有效的幂等写入，并在独立测试库验证两次并发请求均成功、存储仍只有一条有效关系。
- **验证边界**：此前服务层受控交错探针观察到唯一键异常，最新版本相关流程未变；尚未做真实 MySQL 并发复验。新增 MySQL 集成测试覆盖的是顺序重复新增。
- **依据**：`openspec/specs/backend--user-department/spec.md` 的「关系维护在接口层的幂等语义」；`pandora_server/src/com/pandora/server/services/UserDepartmentService.java` 的 `add`、`repositories/UserDepartmentRepository.java`（后者相对 `pandora_server/src/com/pandora/server/`）、`pandora_server/src/resources/db/migration/V14__user_department.sql`。

## Q-101 团队负责人任命与部门归属移除存在并发一致性窗口

- **要决定什么**：无新业务决策；按现有规格协调任命与移除路径的事务并发保护。
- **现状与影响**：`openspec/specs/backend--team/spec.md` 的「团队归属一个部门」与 `openspec/specs/backend--user-department/spec.md` 的「部门关系维护不得破坏团队归属一致性」要求团队负责人属于团队所在部门；`TeamService` 的创建／更新路径先确认负责人有部门归属，`UserDepartmentService.remove` 先确认用户未担任该部门的团队负责人或成员，两边缺少共同的并发保护。若团队请求已通过归属检查，但团队写入前另一事务移除了归属，最终可能留下负责人不属于所在部门的有效团队。单请求校验正确仍不足以保持跨事务约束。
- **待办**：协调任命与移除路径的事务并发保护，在独立测试库验证交错提交后不会留下不一致状态；管理员也不能绕过该约束。
- **验证边界**：此前以真实服务加仓储替身构造交错，观察到有效团队与已停用部门归属并存；最新版本相关检查与写入流程未变。尚未做真实 MySQL 并发复验，当前集成测试未覆盖此交错。
- **依据**：`openspec/specs/backend--team/spec.md` 的「团队归属一个部门」、`openspec/specs/backend--user-department/spec.md` 的「部门关系维护不得破坏团队归属一致性」；`pandora_server/src/com/pandora/server/services/TeamService.java` 的创建／更新路径及 `UserDepartmentService.java` 的 `remove`。

## Q-feat-dept-team-1 部门老总任命新负责人与部门归属校验互为前置

- **要决定什么**：允许部门老总在创建团队或任命负责人时于同一事务内一并写入该部门关系，还是规格写明「先把人纳入部门」这一步归管理员。两种结论的接口形状不同；结论前维持现状并登记于此。
- **现状与影响**：`TeamService.createTeam` 的 `requireLeaderBelongsToDepartment` 与 `UserDepartmentService.requireDirectManagementBoundary` 使两条约束互为前置。`backend--team` 的「部门负责人创建团队并任命负责人」「负责人及成员的用户—部门归属 SHALL 包含团队所属部门」要求创建团队时负责人已属于该部门；`backend--user-department` 的「部门老总 SHALL 只能维护本人负责部门下团队负责人的部门关系」又要求部门老总把用户加入本部门时，该用户已经是本部门下属团队的负责人。结果是部门老总无法把一个还没进本部门的人任命为团队负责人，只有管理员或创始人能完成「先把人纳入部门」这一步。规格写的是部门老总 SHALL 能在本人负责的部门下创建团队并任命负责人，任命权实际依赖管理员代办。
- **依据**：`pandora_server/src/com/pandora/server/services/TeamService.java`（`createTeam` → `requireLeaderBelongsToDepartment`）、`services/UserDepartmentService.java`（`requireDirectManagementBoundary`）；`backend--team` 的「部门负责人创建团队并任命负责人」「负责人及成员的用户—部门归属 SHALL 包含团队所属部门」；`backend--user-department` 的「部门老总 SHALL 只能维护本人负责部门下团队负责人的部门关系」。

## Q-feat-dept-team-2 负责人只校验存在性，不校验职位，且允许被清空

- **要决定什么**：负责人是否必须是团队长（团队）／部门老总（部门）职位；部门负责人是否允许清空。团队侧「null 表示清空」已在主规格明示，部门侧没有对应表述。结论前不改现状。
- **现状与影响**：`TeamService`、`DepartmentService` 的 `requireExistingLeader` 与 `UserFactsAdapter`（停用用户不提供事实）只校验「用户存在且未离职」，不校验职位。员工可被任命为团队负责人，但员工的团队增改准则是拦截、组织边界也只放行管理员、创始人与部门老总，于是该团队此后除管理员与部门老总外无人能维护，负责人自己也改不了。部门侧同理：负责人换成非部门老总职位的用户后，该部门即脱离「本人负责」的维护范围。另外 `updateDepartment` 允许把负责人置空，部门老总清空自己的负责人身份后即失去该部门维护权，属自锁。`backend--team` 只写「负责人 SHALL 引用已存在用户」；`backend--department` 只写「部门负责人 id SHALL 对应一名用户」。
- **依据**：`services/TeamService.java`、`services/DepartmentService.java` 的 `requireExistingLeader`；`adapters/UserFactsAdapter.java`（停用用户不提供事实）；`backend--team` 的「负责人 SHALL 引用已存在用户」；`backend--department` 的「部门负责人 id SHALL 对应一名用户」。

## Q-feat-dept-team-3 用户—部门关系集合的读取范围未定义

- **要决定什么**：若组织架构对全员公开属有意，规格需补一句读取准则；若不是，需要为这张表单独定义查看准则或按调用方裁剪返回。
- **现状与影响**：`UserDepartmentService.readRelations` 复用 `view:dept`；`V2__role_permissions.sql` 中五职位「部门看」均为完全放行；`backend--user-department` 的「用户—部门关系接口面」只写「查询 SHALL 按任一端给出该端的完整关系集合」，未写读取准则。关系集合的读取沿用了「部门看」准则，而矩阵中五个职位对部门看都是完全放行，因此任何已认证用户都能按用户端或部门端读出全员的部门归属，含他人归属。权限矩阵的七类资源里不含这张关系表，规格也没有给出它的读取范围。`frontend--admin-organization` 的取数方式受此结论影响。
- **依据**：`services/UserDepartmentService.java`（`readRelations` 复用 `view:dept`）；`pandora_server/src/resources/db/migration/V2__role_permissions.sql`（五职位「部门看」均为完全放行）；`backend--user-department` 的「用户—部门关系接口面」。

## Q-feat-dept-team-4 字段校验、引用存在性与授权的判定顺序三个端点各不相同

- **要决定什么**：统一顺序（字段格式 → 授权 → 引用存在性，或相反）并写进服务端基础规格。结论前不改现状。
- **现状与影响**：`DepartmentService.createDepartment` 先判角色再看负责人；`TeamService.createTeam` 先字段、再部门存在、最后授权；`UserDepartmentService.add` 先两端非空、部门存在、授权，最后判用户存在。三份规格的业务异常表与 `standard--backend-server-foundation` 的错误族只列触发条件，没有规定优先级。同一种「请求既缺字段又无权」的场景，三个端点给出三种 code：部门老总带不存在的负责人创建部门得 `FORBIDDEN`；员工创建团队缺部门得 `VALIDATION_FAILED`；无权的调用方新增关系得 `FORBIDDEN` 而用户不存在则得 `NOT_FOUND`。客户端无法用一套规则处理错误，测试只能按各端点现状固化行为。
- **依据**：`services/DepartmentService.java`（`createDepartment` 先判角色再看负责人）、`services/TeamService.java`（`createTeam` 先字段、再部门存在、最后授权）、`services/UserDepartmentService.java`（`add` 先两端非空、部门存在、授权，最后判用户存在）；三份规格的业务异常表与 `standard--backend-server-foundation` 的错误族。

## Q-feat-dept-team-5 离职用户的部门归属无法通过接口移除

- **要决定什么**：离职用户的归属保留为历史事实（那就需要给出停用部门或团队时的清理口径），还是允许移除（那就不该在移除路径上要求用户为在用状态）。结论前不改现状，避免移除语义被实现自行改写。
- **现状与影响**：`UserDepartmentService.remove` 中的 `userFacts.exists` 检查与 `UserFactsAdapter`（`DISABLED` 用户不提供事实）使移除路径也校验用户存在；用户事实对离职用户返回空，于是离职人员的部门归属无法通过接口移除，也没有其他接口可以清理。`backend--user-department` 错误表的 `NOT_FOUND` 只写「写入时任一端（用户或部门）记录不存在」，而「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」表明移除的原意是维护动作，两者不一致。
- **依据**：`services/UserDepartmentService.java`（`remove` 中的 `userFacts.exists` 检查）、`adapters/UserFactsAdapter.java`（`DISABLED` 用户不提供事实）；`backend--user-department` 错误表 `NOT_FOUND` 与「移除关系 SHALL 以逻辑唯一键定位；关系不存在时 SHALL 保持成功」。

## Q-feat-ai-user-01 「删除人员」是否等同于「离职」

- **要决定什么**：「删除人员」是否就是「离职」；是否需要独立的 `DELETE` 入口。
- **现状与影响**：`backend--user` 的「人员增删仅限管理员」「完整的人员生命周期」两句话同时在约束「删除」：一句要求增删只由管理员执行，另一句要求「离职」以 `DISABLED` 表达、不从存储移除。`UserController` 只有 `POST /api/users/{id}/disable`，没有删除端点，只有离职。规格没有说清「删除」是不是就是「离职」。若「删除」应当存在独立入口，当前缺少一条路径；若两者等价，规格应把「增删」改成「新增与离职」，避免读者按字面去找 `DELETE`。
- **建议（只是建议，不自动采纳）**：「删除」即「离职」：不提供 `DELETE` 端点，人员只离职不物理删除；规格把「人员增删」改为「人员新增与离职」。（原审查成立度：弱；处理方式：可自行裁定，规格改措辞。）
- **依据**：`backend--user` 的「人员增删仅限管理员」「完整的人员生命周期」；`UserController`（只有 `POST /api/users/{id}/disable`）。

## Q-feat-ai-user-02 报告读取的持有者与日期缺省，与错误表冲突

- **要决定什么**：缺省持有者／日期是合法语义，还是缺失即校验失败；错误表如何改。
- **现状与影响**：`backend--ai-report` 的「报告生成与读取异常按统一错误族映射」错误表首行把「读取参数缺失或非法」列为 `VALIDATION_FAILED`；`AIReportController` 的 `holderId`、`date` 均为 `required = false`。实现把缺省解释成「本人」「东八区业务当天」，缺失参数不会返回 400。客户端漏传参数时会被静默当成本人当天，页面拿到的结果与它请求的对象不一致，且没有任何信号。二者必须选一个。
- **建议（只是建议，不自动采纳）**：承认「持有者缺省 = 本人、日期缺省 = 东八区业务当天」，错误表改为「持有者或日期的格式非法 → 400」；不要求前端显式传 `holderId`（员工端 AI 页正是省略它表示本人）。（原审查成立度：强；处理方式：需群里确认（牵动前端契约）。）
- **依据**：`backend--ai-report` 的「报告生成与读取异常按统一错误族映射」错误表首行；`AIReportController` 的 `holderId`、`date` 均为 `required = false`。

## Q-feat-ai-user-03 没有报告时，报告日期回填了请求日期

- **要决定什么**：缺席时 `reportDate` 的语义；是否新增 `generatedAt` 之类的生成事实字段，还是保持返回结构不变。
- **现状与影响**：`backend--ai-report` 的「报告读取显式区分缺席与失败」要求报告日期 SHALL 是最近一次成功生成所归属的业务日期；`InsightService.read` 的缺省日期为 `date == null ? businessDate.today() : date`，返回 `found.map(AIReport::getReportDate).orElse(reportDate)`。缺席时返回的日期是调用方传进来的（或东八区业务当天），并不是任何一次生成的事实。字段语义在「有报告」与「没有报告」两种情况下不一致。只靠 `reportDate` 无法判断这一天是否真的生成过；前端必须再看 `status` 才不至于误读。若将来有导出或审计按 `reportDate` 归档，缺席记录会被当成那天生成过。
- **建议（只是建议，不自动采纳）**：缺席时保留 `reportDate` 返回查询日期，但把字段语义写死为「查询日期」并另给 `generatedAt` 判生成事实；不改返回结构。（原审查成立度：中；处理方式：可自行裁定，文档写明。）
- **依据**：`backend--ai-report` 的「报告读取显式区分缺席与失败」；`InsightService.read`。

## Q-feat-ai-user-04 核验过时要读 `journal` 表，与「只消费合同提供的输入」有张力

- **要决定什么**：核验职责归报告模块直读日志表，还是由日志模块提供合同接口；迁移期是否保留现有 SQL。
- **现状与影响**：`backend--ai-report` 的「报告生成读取已保存的日志原文」要求报告模块只消费该合同提供的已保存输入；`AIReportRepository.writeIfSourceCurrent` 的原生 SQL 直接 `from journal j where j.id = :journalId and j.content = cast(:journalContent as binary)`。规格要求「提交报告前核验该输入仍是当前日志原文」，而「当前原文」只有日志表知道，实现因此在报告模块里直接读了日志表。这与「只消费合同提供的已保存输入」的字面表述不一致，但满足「提交前核验」只能这么做。报告模块对 `journal` 的表名与 `content` 列名产生硬依赖，日志模块改列名或拆表时报告模块会直接运行失败。另一条路是由日志模块提供「核验某日志行当前原文」的合同接口，本题需要定这条边界归谁。
- **建议（只是建议，不自动采纳）**：由日志模块提供 `isCurrentContent(journalId, content)` 合同方法，报告模块不再直读 `journal` 表；迁移期保留现有 SQL。（原审查成立度：中；处理方式：需群里确认（跨分支接口归属）。）
- **依据**：`backend--ai-report` 的「报告生成读取已保存的日志原文」；`AIReportRepository.writeIfSourceCurrent` 的原生 SQL。

## Q-feat-ai-user-05 报告生成在日志保存请求内同步执行

- **要决定什么**：同步还是异步生成；若保持同步，是否调整超时并写入规格。
- **现状与影响**：`backend--ai-report` 的「触发时机为日志变动之后」只要求「保存成功后自动触发」，没有说同步还是异步。`JournalService.save` 在保存后同步调用 `JournalReportPort.generate`；保存接口的响应时间包含一次模型调用（`pandora.ai.read-timeout-seconds` 默认 180 秒）。模型变慢时，用户保存日志的等待时间被一起拉长，前端看起来像「保存卡住」；报告失败虽不回滚原文，但这段等待无法避免。若改异步，则需要补「生成中的状态」与失败可见性 —— 这又会牵动读取形状。Q-84 已记录同步接缝的事实；本条仍需决定是否把同步作为规格要求。
- **建议（只是建议，不自动采纳）**：保持同步触发（失败可见、实现简单），把 `pandora.ai.read-timeout-seconds` 降到 30 秒；保存响应已带 `generation` 结果，前端可提示。（原审查成立度：中；处理方式：可自行裁定 + 群里知会。）
- **依据**：`backend--ai-report` 的「触发时机为日志变动之后」；`JournalService.save` 同步调用 `JournalReportPort.generate`；`pandora.ai.read-timeout-seconds` 默认 180 秒。

## Q-feat-ai-user-06 登录名的大小写口径由库排序规则决定

- **要决定什么**：登录名是否统一不区分大小写；大小写归一放在应用层还是依赖库排序规则。
- **现状与影响**：`backend--user` 的「账号由具备管理权限的人员建立并自动生成初始密码」中，`AuthService.normalize` 只做 `trim`；`app_user.username` 列使用 `utf8mb4_unicode_ci`。应用层不做大小写归一，库层却不区分大小写：唯一键与查询都视 `Admin` 与 `admin` 为同一账号，落库保留用户输入的原样大小写，登录时任意大小写都能进。账号的「唯一」与「展示」用了两套口径。换个部署把列改成 `utf8mb4_bin`（或迁到区分大小写的库），同一批数据会突然出现两个账号或登录失败。规格没有定这条。
- **建议（只是建议，不自动采纳）**：明确登录名不区分大小写：应用层统一 `toLowerCase(Locale.ROOT)` 后存取，不再依赖库排序规则。（原审查成立度：中；处理方式：可自行裁定。）
- **依据**：`backend--user` 的「账号由具备管理权限的人员建立并自动生成初始密码」；`AuthService.normalize` 只做 `trim`；`app_user.username` 列使用 `utf8mb4_unicode_ci`。

## Q-feat-ai-user-07 人员列表的默认范围与检索能力未定

- **要决定什么**：列表默认返回全部状态还是在岗状态；是否本期增加姓名／登录名检索。服务端检索能力缺口另见 Q-115，本条只定默认范围与是否本期新增检索。
- **现状与影响**：`backend--user` 的「用户读写采用用户资源权限」「查看人员资料」中，`UserService.list` 的 `status` 缺省为 `ENABLED`，仅按主键排序，无关键字检索。实现默认只返回在岗人员，离职者要显式传 `status=DISABLED` 才看得到；列表没有按姓名或登录名的检索。规格只写了「读取人员列表」，没有写默认范围与检索。管理员在人员多起来之后难以定位具体的人；「离职的人去哪了」取决于是否知道这个参数。默认口径属于业务决定，不该由实现顺手定下。
- **建议（只是建议，不自动采纳）**：列表默认返回全部状态并带 `status` 字段，由前端做在岗／离职筛选；不新增服务端检索（本期）。（原审查成立度：弱-中；处理方式：需群里一句话确认（产品口径）。）
- **依据**：`backend--user` 的「用户读写采用用户资源权限」「查看人员资料」；`UserService.list`（`status` 缺省为 `ENABLED`，仅按主键排序，无关键字检索）。

## Q-feat-ai-user-08 在岗计数没有按「可查看范围」过滤

- **要决定什么**：「可查看范围」是否等于矩阵 `user.view` 放行的范围；代码是否需要按矩阵显式过滤，还是当前矩阵取值下即可。
- **现状与影响**：`backend--user` 的「在岗人员计数排除已离职用户」要求统计当前可查看范围内的在岗人员记录数；`UserService.activeCount` 直接对全表 `countByStatus(ENABLED)`。实现统计的是全表在岗人数。目前 `user.view` 对所有职位都是「完全放行」，两者恰好等价；一旦矩阵把查看范围收窄，计数会越过可见范围。口径的正确性完全搭在矩阵当前的取值上，代码里没有对应的过滤。首页指标一旦被用于跨角色对比，会先在这里出问题。
- **建议（只是建议，不自动采纳）**：「可查看范围」= 矩阵 `user.view` 放行的范围；当前为「完全放行」，代码按矩阵判定即已满足，不加范围过滤。（原审查成立度：弱；处理方式：可自行裁定，规格补一句。）
- **依据**：`backend--user` 的「在岗人员计数排除已离职用户」；`UserService.activeCount` 直接对全表 `countByStatus(ENABLED)`。

## Q-feat-ai-user-09 「非管理员不得改职位」写在代码里，规格与矩阵都没有这条

- **要决定什么**：「职位变更」是否明确为管理员专属，并写进 `backend--user` 而不是矩阵 `edit` 的一部分。与 Q-94 的本人资料字段边界相关，但本条定授权归属，不替 Q-94 决定页面字段边界。
- **现状与影响**：`backend--user` 的「用户读写采用用户资源权限」中，`UserService.update` 有 `actor.role() != ADMIN && wanted != target.getPosition()` → `FORBIDDEN`。矩阵的 `user.edit` 对非管理员是「自己」，按矩阵读法，员工改自己的资料是被允许的；实现额外拦掉了「改自己的职位」。规格没有单独写「职位变更只限管理员」，这条限制只存在于代码里。权限来源分裂成两处 —— 矩阵一处、代码一处。矩阵将来把 `edit` 放到更宽的范围时，职位仍改不了，而且拦截理由不是矩阵给出的，排查时容易误判为矩阵配置错误。
- **建议（只是建议，不自动采纳）**：明确「职位变更」为管理员专属并写进 `backend--user`；不把它当作矩阵 `edit` 的一部分。（原审查成立度：中；处理方式：需群里确认（权限模型归属）。）
- **依据**：`backend--user` 的「用户读写采用用户资源权限」；`UserService.update` 中的 `actor.role() != ADMIN && wanted != target.getPosition()` → `FORBIDDEN`。

## Q-feat-ai-user-10 `ai_report.status` 列存在但没有删除路径，读取也不过滤

- **要决定什么**：保留 `status` 列但不启用删除／过滤，还是现在补停用路径与读取过滤；若保留，规格是否写明「当前无停用路径、读取不过滤」。
- **现状与影响**：`standard--backend-data-model-common` 的逻辑删除约定要求业务表带状态；`V7__business_schema.sql` 的 `ai_report.status` 有 `ENABLED` / `DISABLED` 两态，但本分支没有任何删除或停用报告的路径，`AIReportRepository.findByHolderIdAndReportDate` 读取时也不按 `status` 过滤。这一列目前是空转的。将来一旦出现「停用某份报告」的路径（例如内容违规需要下线），读取会照旧带出它 —— 缺口在那时才暴露，而那时改的是读取语句，属于规格没覆盖的静默行为。
- **建议（只是建议，不自动采纳）**：保留 `status` 列（为将来停用留位），规格写明「当前无停用路径、读取不过滤」；引入停用路径时再补过滤。（原审查成立度：弱；处理方式：可自行裁定。）
- **依据**：`standard--backend-data-model-common`（逻辑删除）；`V7__business_schema.sql` 的 `ai_report.status`；`AIReportRepository.findByHolderIdAndReportDate`（无 `status` 条件）。

## Q-feat-ai-user-11 没有默认模型：缺配置时报告恒为 502，且启动不自检

- **要决定什么**：是否在启动时自检 `AI_BASE_URL`、`AI_API_KEY`、`AI_MODEL`，并把缺项暴露到日志和健康检查；是否维持不设默认模型。
- **现状与影响**：`backend--ai-report` 的「不降级，禁止旁路」「分析由外部大模型服务完成」要求三项都显式配置；`application.yml` 的 `pandora.ai.base-url / api-key / model` 默认值均为空，`ExternalModelClient` 在任一为空时抛 `AI_UPSTREAM_FAILED`。代码里没有默认模型，也不会在启动阶段检查。配置缺失时服务能正常启动，但每一次报告生成都在调用点失败（502），看起来像上游故障而不是「没配」。新环境联调时先看到的是「AI 上游失败」，排查要翻到部署配置才知道根因；同一套代码在配好与没配好的环境里表现差异很大。规格禁止旁路、也不该有模拟模型，所以「补默认模型」不是答案，缺的是「缺配置要早说」。
- **建议（只是建议，不自动采纳）**：不设默认模型（符合「禁止旁路」）；改为启动自检：`AI_BASE_URL` / `AI_API_KEY` / `AI_MODEL` 任一为空时启动日志告警并列缺项，健康检查暴露该状态。（原审查成立度：中；处理方式：可自行裁定 + 部署确认。）
- **依据**：`backend--ai-report` 的「不降级，禁止旁路」「分析由外部大模型服务完成」；`application.yml` 的 `pandora.ai.base-url / api-key / model` 默认值均为空；`ExternalModelClient` 在任一为空时抛 `AI_UPSTREAM_FAILED`。
