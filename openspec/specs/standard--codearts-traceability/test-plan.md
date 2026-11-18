# standard--codearts-traceability Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 主规格末尾统一记录 CodeArts 关联

#### Scenario: 记录已录入的表模块

- Test/check:
  - [X] openspec/codearts/audit/test_assoc_footer.py:138-166：`test_plan_maps_sources_to_real_checkpoint` 断言关联计划的项目 id/name 来自真实 checkpoint，关联行序列为 Epic + Feature + Story + Story，覆盖列是精确 Requirement 名（`人员身份与生命周期、人员增删仅限管理员`）
  - [X] openspec/codearts/audit/verify.py:2207-2215：关联区项目 ID 必须等于 `PROJECT_ID`（verify.py:95 `63a38a...`），表头必须等于 `FOOTER_COLUMNS`，无关联行则按 missing 报告
- Assertion scope: 关联区的项目身份、行层级与覆盖列由解析+核对双向断言；fixture 用的是合成的 `backend--user`，不是真实用户表规格正文。

#### Scenario: 使用统一表头

- Test/check:
  - [X] openspec/codearts/audit/verify.py:1234-1236：`FOOTER_SECTION = "## CodeArts 关联"`、`FOOTER_COLUMNS = ["模块", "层级", "CodeArts 链接", "本 SPEC 覆盖范围"]`
  - [X] openspec/codearts/audit/verify.py:2113-2153：`parse_spec_footer` 只解析末尾真实标题（忽略围栏示例），缺「项目：<名称>（<ID>）」或表头即报问题
  - [X] openspec/codearts/audit/verify.py:2210-2213：表头与 norm 不符判 FAIL `spec_footer_columns`
  - [X] openspec/codearts/audit/test_assoc_footer.py:240-261：写入后 `footer["columns"] == V.FOOTER_COLUMNS`，正文逐字节保持在前
- Assertion scope: 四列表头与项目行是硬性 norm，占位尖括号在关联行内被判 `含尖括号模板占位`（verify.py:2219-2220）。

### Requirement: 需求关联保留表模块与页面边界

#### Scenario: 首页涉及多个表模块

- Test/check:
  - [X] openspec/codearts/audit/verify.py:182：`FRONTEND_SEGMENTS["frontend--field-home"] = ["goal", "task", "task-user", "journal", "common"]`
  - [X] openspec/codearts/audit/test_assoc_footer.py:168-189：`test_plan_reports_shared_spec_segments_and_owner` 断言一份前端规格被多个模块覆盖时，Epic 行覆盖列以「（<模块> 段）」标注，后端独占规格不带段说明
  - [ ] 覆盖缺口：未断言首页规格关联区每行“标明各项覆盖的页面行为”的具体文本内容。
- Assertion scope: 断言被多模块共用的首页规格仍由 audit 独占写入、每个模块各生成一条 Epic 行且覆盖列以「（<模块> 段）」标注段归属，独占后端规格不带段后缀；只核段标注，不核覆盖列里的页面行为文字。

#### Scenario: 一项需求覆盖前后端

- Test/check:
  - [X] openspec/codearts/audit/test_assoc_footer.py:139-166：同一计划里 `backend--user`（owner `user`）与 `frontend--field-profile`（owner `audit`）分别成表，同一 Story 的来源按 spec.Requirement 精确落到覆盖列
  - [X] openspec/codearts/audit/verify.py:49-50：前端多模块分段中的相同行为重复 Story / 跨模块引用同一后端 Requirement 归入 REVIEW 类，而不是重复建项
  - [ ] 覆盖缺口：无测试断言“同一日志 Story 同时被 backend--journal 与 frontend--field-journal 引用，并各自写明服务端约束/页面行为”。
- Assertion scope: 断言同一计划内前后端规格各自成表且按各自 owner 串行写入，Story 来源按 `spec.Requirement` 精确落到覆盖列，跨模块重复行为只归 REVIEW 不重复建项；不核对两侧是否分别写明服务端约束与页面行为。

### Requirement: 公共能力按实际职责关联

#### Scenario: 关联接口契约公共能力

- Test/check:
  - [X] openspec/codearts/audit/verify.py:2170-2175：纳入范围 = 草稿声明 specs ∪ 实际来源 specs ∪ 登记表的 primary/frontend/**nonbiz** 规格，非业务规格可自带关联区
  - [X] openspec/codearts/audit/test_assoc_footer.py:437-537：`standard--backend-data-access` 作为非业务规格走计划与写入（owner `common`），不为旧业务名新建幻影 SPEC
  - [ ] 覆盖缺口：未对真实 `standard--backend-api-contract` 的关联区内容做断言，也没有“不虚构接口契约业务表”的反向检查。
- Assertion scope: 断言纳入范围把登记表的 nonbiz 规格算进来，非业务规格能自带关联区并按 owner `common` 计划与写盘，且不为旧业务名新建幻影 SPEC；未断言真实接口契约规格的关联区内容。

### Requirement: 未录入内容明确保留待办状态

#### Scenario: 模块已建立但 Story 尚未建立

- Test/check:
  - [X] openspec/codearts/audit/verify.py:2221-2223：关联行出现「尚未录入」即报 `spec_footer_pending_marked`，不当作已完成
  - [X] openspec/codearts/audit/verify.py:2181、2202-2205、2294-2296：非 strict 下缺失记 PENDING 而非 FAIL，并如实列出未被任何行覆盖的 Requirement
  - [X] openspec/codearts/audit/verify.py:51-52、1254-1257：PENDING/未录入与“缺关联区”编码在原因表中单列
  - [ ] 覆盖缺口：无“只链接真实 Epic 并在正文标明哪些行为尚未录入”的正向样例断言（目前只检查关键字「尚未录入」）。
- Assertion scope: 断言关联区残留「尚未录入」被判 `spec_footer_pending_marked` 而不算完成，非 strict 下缺失/空关联区记 PENDING 并列出未被任何行覆盖的 Requirement，两种状态在原因表中与“缺关联区”分列。

#### Scenario: 统计口径未确定

- Test/check:
  - [X] openspec/codearts/audit/verify.py:209：`QUESTION_RE = ^####/s+(Q-/d+)` 解析 `QUESTIONS.md`，verify.py:482-506 `load_questions`
  - [X] openspec/codearts/scripts/tests/test_codearts_req.py:424-461：`pending_questions`（如 `Q-42 统计口径`）写入需求项描述，Requirement 与所属 spec 成对出现（`backend--user :: 人员增删仅限管理员`）
  - [ ] 覆盖缺口：未断言“展示需求真实链接 + 引用原问题 + 标明口径待确认、不填推测公式”的组合写法，也未检查关联区与 QUESTIONS 条目的对应关系。
- Assertion scope: 断言 `QUESTIONS.md` 的 `Q-<id>` 标题被解析为待办问题，并以 `spec :: Requirement` 成对形式随 `pending_questions` 写进需求项描述；不核对关联区是否引用同一问题条目。

### Requirement: 链接直接定位真实需求项

#### Scenario: 复制实际详情链接

- Test/check:
  - [X] openspec/codearts/audit/verify.py:2227-2263：链接必须是 `[ID 与标题](URL)`，链接文字含数字 ID，末段 ID 与 checkpoint `issue_id` 一致，且与 `detail_url` 记录一致
  - [X] openspec/codearts/audit/verify.py:195-198：`<项目名称>/<需求项 ID>` 等占位词、CodeArts 链接字样与 `access_token|secret|x-auth-token` 凭据字样被禁
  - [X] openspec/codearts/audit/test_assoc_footer.py:213-228、193-211、230-236：末段 ID 子串碰撞（100003 vs 9100003）判 `url_id_mismatch`，缺 `detail_url` 判 `missing_url`，未记录核对时间判 `unchecked_url`，三种情况都拒绝写入且计划行不出现真实链接
- Assertion scope: 链接与工作项 ID 的三处一致性（链接文字、URL 末段、checkpoint）都有断言；凭据字样是正则黑名单，不构成完整凭据扫描。

### Requirement: 需求项反向引用规格并同步维护

#### Scenario: 规格路径调整

- Test/check:
  - [X] openspec/codearts/audit/test_assoc_footer.py:505-537：`test_plan_and_write_use_the_current_spec_name` 断言改名后计划键与写盘目标都归一到当前规格名，旧名只作 `legacy_specs` 记录
  - [X] openspec/codearts/audit/test_assoc_footer.py:539-557：无迁移映射时传旧名 fail-closed（`spec_missing`），绝不新建旧名文件
  - [X] openspec/codearts/scripts/tests/test_codearts_req.py:463-471、473-484：反向引用基址从 `manifest.source_revision` 解析成 40 位提交，显式 `repo_url` 优先，坏 manifest 抛错
- Assertion scope: 规格改名后的双向关联更新与反向引用固定提交都有断言；未验证远端既有需求项链接是否被保留。

#### Scenario: 需求项合并

- Test/check:
  - [ ] 覆盖缺口：无“原 Story 合并到另一有效 Story 后关联行改为承接 Story、反向引用同步、保留历史追溯”的检查；verify.py:2184-2193 只按当前 checkpoint 建 ID/URL 索引，没有合并映射入口或合并后回归用例。
- Assertion scope: 该场景目前没有断言——唯一相关证据是 `verify.py:2184-2193` 仅按当前 checkpoint 的 `issue_id`/`detail_url` 建索引，因此“合并后关联行改指承接 Story”既无正向样例也无反向检查。
