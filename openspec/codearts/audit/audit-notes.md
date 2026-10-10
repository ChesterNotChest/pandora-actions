# audit 人工叙述（生成报告之外的部分）

> `openspec/codearts/audit/coverage.md` **只由** `verify.py --write-report` 生成（第 1–9 节），
> 是最新一次严格验收的原始结果，本代理不再向其中手工追加任何叙述，避免陈旧结论与当前结果打架。
> 本文件是全部人工叙述与历史阶段的**唯一耐久来源**：第 10–12 节是历史阶段留档（**均已完成，
> 不作为现状**），第 13 节是最终阶段的目标完成事实与证据绑定。

---

> ⚠️ **历史阶段标记**：以下第 10、11、12 节分别是第 1、2、3 轮的阶段叙述，其"尚待…/未开始/不可写"
> 等表述**均已过期**，只作过程留档；当前事实一律以**第 13 节**和 `coverage.md`（verify.py 生成）为准。

## 10. 本轮阶段结论与后续（历史阶段：第 1 轮 draft 核验）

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

## 11. 最终 remote 阶段验收能力（历史阶段：第 2 轮，判据已并入 verify.py）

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

## 12. 关联区计划与写入助手（历史阶段：第 3 轮，工具已交付）

### 12.1 交付物

| 文件 | 作用 |
|---|---|
| `audit/assoc_footer.py` | `plan`（只读计划）/ `render`（打印将写入的关联区）/ `apply`（显式 `--write` 才落盘 SPEC）/ `check`（现有 footer 与计划比对） |
| `audit/assoc-plan.json` | 机器可读计划：44 份 SPEC 的行、真实 ID、URL 状态、覆盖列文本、阻断项、归属 |
| `audit/assoc-plan.md` | 可审查计划：分工、逐 SPEC 行清单、覆盖/未覆盖 Requirement、阻断项、写入规则 |
| `audit/test_assoc_footer.py` | 14 个离线 fixture 用例（计划映射、URL 门禁、**ID 子串碰撞拒写**、写入语义、归属门禁、单元格合法性、**CRLF 字节保留**、清理边界、`--json` 输出） |

```powershell
python openspec/codearts/audit/assoc_footer.py plan                     # 任何人可跑，只读
python openspec/codearts/audit/assoc_footer.py render --spec backend--user
python openspec/codearts/audit/assoc_footer.py apply  --spec backend--user --owner user --write
python openspec/codearts/audit/assoc_footer.py apply  --owner audit --write      # 16 份前端串行
python openspec/codearts/audit/assoc_footer.py check  --owner common
python openspec/codearts/audit/verify.py --check-url <URL> --issue-id <ID>   # 只校验一个详情链接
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
5. **详情链接的 ID 子串漏洞（第四轮修复）**：原先 `str(issue_id) in url` 会被
   `/task/detail/91234` 冒充 `123`（`1234`、`7116331`→`71163314` 同理）。现改为
   `detail_url_issue_id()` 取**最后一段路径**并做整数精确相等，`_check_detail_url(..., issue_id=)`
   再叠加「路径与已确证路由逐段一致」（模板优先取支持脚本 `DETAIL_ROUTE_TEMPLATE`，取不到才用本地
   已确证常量）、官方主机精确匹配、无凭据参数/端口/片段，因此**入口列表（含带 ID 的列表页）、
   错误主机、相似主机、错误项目、旧假路由 `/workitem/detail/`、多余路径段**全部不通过。
   与支持脚本的接入方式是**签名兼容**：新签名收 `issue_id`（`inspect.signature` 探测），
   旧签名只收 `project_id`；两者判据取并集（都通过才算通过），并对返回值里可能回带的
   `issue_id`/`detail_issue_id`/`path_issue_id` 做交叉核对——**没有任何放宽型 fallback**。
   新增 6 个用例：纯函数末段解析、4 组子串碰撞、无支持脚本时的等价精确判据、端到端碰撞 FAIL、
   错误主机/项目/入口列表 9 种坏链接、关联区撞车链接不得被当作覆盖证据；写入助手侧再加
   `url_id_mismatch` 拒写用例。
   另新增只读入口 `verify.py --check-url <URL> [--issue-id N]`（只输出 JSON 判定，不读草稿、
   不写文件），可直接核验真实样例：71163314 样例通过。

### 12.5 当前状态与后续前置条件

- 实时核验（生成报告第 1–9 节）：**12/12 模块、205/205 项 verified、详情 URL 0/205、
  关联区 0/44**；严格模式 FAIL 249 = `remote_detail_url_missing` 205 + `spec_footer_missing` 44，
  无其他矛盾；草稿模式 FAIL 0 / REVIEW 0 / PENDING 56。判据收紧后（第四轮）逐项复核：代码集合与
  数量均未变化——因为当前 0 条 URL，坏链接规则尚未有机会触发，一旦回填即逐条生效。
- 计划侧：44 份 `footer_state = absent`，`writable = 0`，全部被 URL 阻断；工具已就绪，
  一条 URL 确证即可按 SPEC 写入。
- 路径已确证（用户提供 Story 71163314 真实链接）：`https://devcloud.cn-north-4.huaweicloud.com/
  projectman/scrum/<项目 ID>/task/detail/<工作项 ID>`；`/workitem/detail/` 为旧假例，fixtures 已改。
- 待回填 `detail_url` + `detail_url_checked_at` 后：模块代理用
  `apply --spec <自己后端规格> --owner <自己> --write`；common 用 `--owner common`；
  16 份前端由本代理 `--owner audit` **串行**写入。在此之前不写任何 SPEC。
  **（历史：该前置条件已于 2026-10-10 19:41 满足——205 条 URL 已由原模块代理回填、28 份非前端
  关联区已写完、16 份前端由本代理串行写完，全部通过严格验收；见第 13 节。）**

## 13. 最终阶段：页面关联整合完成事实与证据绑定（当前状态）

### 13.1 本代理执行的动作（仅 audit/ 与 16 份 frontend）

1. **串行写入 16 份 `frontend--*` 主 SPEC 末尾关联区**，命令与该轮实际执行完全一致：
   `python -B openspec/codearts/audit/assoc_footer.py apply --owner audit --write`
   → 结果 `appended 16 / failures=0`，共 **106 行**关联行，引用 **79** 个不同工作项
   （16 份前端之间共享 Story 属正常分割覆盖，未新建任何远端项）。
2. **幂等与正文保护**：`check --owner audit` → `identical 16 / failures=0`；
   紧接着再执行一次 `apply --owner audit --write` → 仍 `identical 16 / failures=0`，
   且 16 份文件 sha256 **逐个不变**（第二次写入 0 字节变化）。
3. **写入前后逐字节对照**（快照比较，`problems: []`）：
   - 关联区之前的正文与**围栏代码块**逐段一致（同一套围栏边界判据，模板示例不算关联区）；
   - 每份文件真实关联区标题恰好 1 个，无重复追加；
   - 所有链接为 `https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/<项目>/task/detail/<ID>`，
     链接文字均以完整 ID 开头；
   - 除这 16 份外，**44 份主 SPEC 中的另外 28 份、12 份 `draft.json`、12 份 `remote.json`、
     CLI 脚本与 audit 工具哈希全部未变**。
4. **刷新关联快照**：`assoc_footer.py plan --json` →
   `specs 44 / writable 44 / url_blocked 0 / rows 292 / rows_url_confirmed 292 / requirements 243`，
   `footer_state` 44 份全部 `present`。
5. **最终严格验收**（唯一报告来源，未手工追加叙述）：
   `python -B openspec/codearts/audit/verify.py --require-remote --strict --write-report openspec/codearts/audit/coverage.md --json`
   → 退出码 **0**，`FAIL 0 / REVIEW 0 / PENDING 0 / INFO 7`，`started_at 2026-10-10 19:41:49 +0800`。

### 13.2 目标达成的核对结果（只读复算，独立脚本）

| 核对项 | 结果 |
|---|---|
| 12 模块 `remote.json` | 12/12 存在，`module_id`/分类/层级/父级/描述反向引用全通过 |
| 205 个工作项 | 205/205 `state=verified`、有整数 `issue_id`、有 `detail_url`、有 `detail_url_checked_at` |
| 正反向追溯 | **205/205 工作项各被至少一份主 SPEC 真实关联**（`items_not_referenced: []`）；44 份 SPEC 共 **292 行**，每行 URL 都能精确对上 checkpoint 项，链接文字 ID 与工作项 ID 全部一致，无一个 URL 被两个工作项共用 |
| 关联区完整性 | 44/44 存在且无 `problems`，`uncovered` 全空 |
| Requirement 覆盖 | **243/243 全覆盖，0 缺项**（独立复算 44 份正文的 `### Requirement:` 合计亦为 243） |
| 唯一 URL/ID | 关联区中唯一 URL = 唯一 ID = **205**（与实际工作项数一致，无多余或幽灵链接） |
| 详情路由 | 全部 `/task/detail/<ID>`，主机 `devcloud.cn-north-4.huaweicloud.com`，项目 `63a38a7675b34b5a8dfec42659837fe6` |

### 13.3 证据哈希绑定（生成本节的同一时点）

| 对象 | 聚合 sha256 |
|---|---|
| 44 份主 SPEC（按 `名称:sha256` 排序拼接，43/44 为 CRLF） | `cb9a530191bdcf3d7097704055a06e19a3aae50221352aaa164a08a5c5787233` |
| 16 份 frontend 主 SPEC | `10892efcaff3daf8d08c7af496dfb221d0bf87b5d3f6c179a4df934c6342ca95` |
| 12 份 `remote.json` | `dce42c76beb0f8e645bcacc7a2c0eb9a423a9a4b8862c3cd2b3b0bb8b29e3e05` |
| 12 份 `draft.json` | `da94b3a219633f7af18dfae5ae24b4916ff74f4289ce759086dc217b81e10b0a` |

| 单文件 | sha256 |
|---|---|
| `scripts/codearts_req.py`（CLI，b740 所有，本阶段只读） | `f5c150831d69bce298425fddeac1eebf9594a25bf6eee392d437a8a6b2a63a4d` |
| `audit/verify.py` | `7e87f7067be11424e0053148da2e5d268be580696ae630348d84071972b99525` |
| `audit/assoc_footer.py` | `5300d11de7bfa625e38cc98cb93a0fcf554b82c359753afa951795bbb9251460` |
| `audit/test_remote_stage.py` | `792ba0d3beb923380860b12bb18a4f2414b68ee79306f4a18f4ec4e4b63a8825` |
| `audit/test_assoc_footer.py` | `f7a6f1126759928bde41e66996f345378d5e804c2d55e8f4ec688daa8dc1a955` |
| `audit/coverage.md`（最终严格报告，纯生成） | `7796bddcdd89aa4d46e7742321acd4bdbe05b317e73812204265dd78a44fee99` |
| `audit/assoc-plan.json` | `f344d90e8d2ea6a6e26a874e87cc1e87bede167824217271fd97bf1a10e92441` |
| `audit/assoc-plan.md` | `26199db6bfa045cc3e780d0101853f75e57bec61ca6c1f58649988475392471e` |

### 13.4 PENDING 与未决问题的性质

- **最终严格验收 PENDING = 0**：初始化阶段该补的证据（真实 ID、verified、模块 ID、205 条详情 URL、
  44 份关联区）**全部到位**，不存在"初始化未完成"型缺口。
- `QUESTIONS.md` 台账 21 条**全部被草稿引用**（编号无漂移）。这些条目是**设计未决**
  （如"登录与凭据形式未规定""主页时间优先级排序口径未规定"），属于业务取值待定，
  **不是**初始化欠账；它们不应因本阶段验收被当作 FAIL，也不应由本工具代为裁决。
- 7 条 INFO 全部是观察项、非门槛：非业务规格由 common 承担（职责内）、前端分段覆盖
  （组织树 5 段、主页四格/摘要各 4 段、任务详情 2 段）、同模块多 Story 拆分（允许）、
  common 草稿中尖括号模式记法与"含 URL 字样"的文字观察。

### 13.5 新增风险（每条附来源，均不阻塞当前结论）

1. **路由词对所有层级同一性依赖单一样例**（来源：用户仅提供 Story 71163314 的 `/task/detail/`；
   `scripts/codearts_req.py` 的 `DETAIL_ROUTE_TEMPLATE` 亦据此确证）。当前 205/205 条链接
   全部通过"路径与模板逐段一致 + 末段完整 ID"判据，**未观察到任何层级偏离**；若将来出现
   Epic/Feature 使用别的路径词，`verify.py` 会直接报 `remote_detail_url_invalid`（可检测、不静默）。
2. **Requirement 覆盖是机制口径**（来源：`verify.py` 判据为"标题精确出现在覆盖列 + 全规格至少被
   一行覆盖"，不做语义承接判定）。建议对 `common`（15 Feature / 53 Story）与 INFO 中的
   分段覆盖做人工抽样；这属于验收深度选择，不是证据缺失。
3. **围栏模板是本仓库的固有误报源**（来源：`standard--codearts-traceability` 内含
   `<真实详情 URL>` 占位模板；本代理第一版朴素扫描把它算成第 206 个"唯一 URL"，
   改用围栏感知解析后为 205）。后续任何人做临时统计都应使用围栏感知解析，否则会多算一条。
4. **本阶段未触网**（来源：本代理全部命令只读/只写 `audit/` 与 16 份 frontend SPEC，
   未调用任何远端接口、未写 `remote.json`、未 commit/push）；因此"远端对象仍存在"这一事实
   的最终确认仍以主代理的线上复核为准，离线证据只证明其凭据形态与反向引用一致。