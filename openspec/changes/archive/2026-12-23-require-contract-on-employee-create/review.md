# Plan Review

## 2026-12-22 dev 同步与共享预览对接

- 已正常合并 dev 至本分支（`2d8af5d1`），保留原实现提交。
- 新员工表单沿用 #163 的共享入口，补充自身预览路由引用与重复打开保护；表单销毁后精确移除自身预览，保留其它弹窗及待提交文件、凭据。
- 在既有表单测试文件补入两项共享预览消费端用例：清除/替换/关闭表单时关闭旧预览；识别中、失败、重试成功及普通字段变化保持同一 PDF 视图。
- DSH 会话 `e3caa587-3058-422f-9865-126e3c69652a` 已只读核对本次两个文件的修复及 design D5，未发现明确逻辑错误；父代理复核路由移除、通知判断和文件留存路径。
- 实测现状：四个相关前端测试文件在加载阶段因缺少 `EmployeeContractDraft.salary`、`EmployeeContractRecognition`、`EmployeeContractField.salary`、`AdminApi.requestTimeout` 等基础契约而停止，新增用例待基础能力接入后执行。任务 3.2 保持未完成。
- 后端同样缺少基础 `EmployeeContractRecognition` 类、实体月薪字段及相关 DTO；DSH 核对当前全部本地 refs 后确认尚无可直接集成的完整基础实现。`add-contract-recognition-and-salary` 接入后继续完整验证、主规格同步及归档。

## Review Record

- Change: require-contract-on-employee-create
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/backend--user/spec.md, specs/backend--employee-contract/spec.md, specs/frontend--admin-personnel/spec.md, design.md, test-plan.md, tasks.md（本轮补充复核：design D1/D2 与 tasks 1.1 的 OSS 内部调用已同步为 `OssStorage.read(key, deadline)` 完整读取并关闭 body，业务契约与结论未变）
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## 本轮修订记录（修订者，非审查结论）

- 触发：PR #157 最新 `REQUEST_CHANGES` 两项——同步最新 `origin/dev`（包含 PR #148）并解决 `QUESTIONS.md` 冲突；明确 `require-contract-on-employee-create` 的待入职对象创建/清理互斥并补充交错验收场景。
- 合并状态：已执行 `git merge --no-commit origin/dev`，`QUESTIONS.md` 冲突保留合同到期管理员提醒、合同识别与薪资、MySQL 与连接池采集双方仍有效行及原表格格式；未提交、未推送、未切分支。其余 `origin/dev` 变更按正常合并保留。
- 本轮语义修订文件：`proposal.md`、`specs/backend--employee-contract/spec.md`、`specs/backend--user/spec.md`、`design.md`、`test-plan.md`、`tasks.md`。
- 核心变化：待入职对象 Key 改为 `pending/{actorId}/{uuid}.pdf`；创建事务与 `EmployeeContractCleanupService` 待入职清理共用现有 `UserLifecycleLockPort` 对上传管理员用户行取数据库写锁，锁覆盖到各自事务提交/回滚；创建在锁内 `requireObjectMatches` 并写入，清理在锁内二次查询 `existsByAttachmentObjectKey` 后删除；清理先完成时创建锁内以 `contract.uploadReceipt` 整单拒绝且不写任何行，创建先提交时清理锁内看到引用并跳过删除。新增 `backend--employee-contract` 交错场景与 `test-plan.md` 可控交错测试映射（`EmployeeContractMysqlTest::pendingCreateAndCleanupSerializeOnUploaderRowLock`、`EmployeeContractCleanupTest::pendingCleanupLocksUploaderRowBeforeReferenceCheck`）。
- 需独立复审范围：上述所有修订后的 `proposal.md`、三个 delta specs、`design.md`、`test-plan.md`、`tasks.md`；重点复核互斥是否覆盖锁获取、锁内对象/引用复核、OSS 删除与事务提交/回滚，清理先完成时创建原子拒绝是否无悬空引用，以及新增场景映射与既有测试类扩展是否可实施。基础变更 `add-contract-recognition-and-salary` 经核对仅有既有 v1 用户 Key 对象“保持未引用供清理”的通用断言，无同一待入职创建/清理竞态断言，未改动其规划。
- 审查有效性：本文件上方历史 `APPROVE` 仅覆盖本轮修订前的计划内容；按 Invalidation scope，本轮 requirement、scenario、design decision、scenario mapping、test/check locator、Assertion scope 与 tasks 的语义变化已使其失效。本轮修订者不给出新 `VERDICT`，须由独立 fresh-context 审查者只读复审并按模板结论更新本文件。
- 补充修订（父代理核对后）：`specs/backend--user/spec.md` 新增 `MODIFIED Requirements` 完整修订主规格「不存在用户只空锁且不泄露存在性」，明确不存在目标仍空锁不创建/不泄露存在性，待入职创建为附件引用互斥锁定上传管理员已有用户行且新员工 `userId` 在提交事务建立新行时生成；`test-plan.md` 同步该 requirement 的既有 scenario 并复用真实既有测试定位 `UserLifecycleLockSqliteTest::不存在用户只空锁，不创建记录`、`UserServiceTest::missingUserDisableReturnsNotFoundWithoutCreatingRow`；`design.md` 与 `proposal.md` 消除相反或防御性表述；`tasks.md` 2.1 补充既有空锁用例回归。新增需独立复审范围：`specs/backend--user/spec.md` 的 MODIFIED requirement、`test-plan.md` 新增映射与 Coverage note、`proposal.md`/`design.md` 对应表述及 `tasks.md` 2.1；新增 actor 行锁互斥仍由既有交错 scenario 承接。

## 独立复审记录（fresh-context 审查者，PR #157 两项修正）

## Review Record

- Change: require-contract-on-employee-create
- Reviewer: 独立 fresh-context 审查者（只读）
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/backend--user/spec.md, specs/backend--employee-contract/spec.md, specs/frontend--admin-personnel/spec.md, design.md, test-plan.md, tasks.md（当前工作树修订版；仅覆盖 PR #157 两项审查修正：dev 同步 `QUESTIONS.md` 冲突解决，以及待入职对象上传创建/清理互斥机制及其规划联动）
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: 本次审查覆盖 PR #157 两项意见对应的当前修订计划，结论见本记录末尾；历史审查记录按原样保留。
- 核对证据：`QUESTIONS.md` 合并结果保留双方有效行（合同到期管理员提醒、合同识别与薪资、MySQL 与连接池采集）及原表格排版，合并双方仅该文件同时改动；`UserLifecycleLockPort`/`UserLifecycleLockAdapter` 以 `MANDATORY` 事务内 `lockById` 空更新取真实行锁；`EmployeeContractCleanupService` 既有 `REQUIRES_NEW` 事务模板与 `UserLifecycleLockPort` 可扩展 `READ_COMMITTED` 待入职分支；`EmployeeContractAttachments` 现有对象 Key、v1 凭据与 `requireObjectMatches` 可扩展 v2 待入职形态并映射 `OssStorageException.Reason.NOT_FOUND`；`UserOperations.create` 新建用户行且不锁目标既有行，`EmployeeContractRepository.existsByAttachmentObjectKey`/`findByAttachmentObjectKey` 与唯一约束支撑引用复核；`test-plan.md` 的既有定位 `UserLifecycleLockSqliteTest::不存在用户只空锁，不创建记录`、`UserServiceTest::missingUserDisableReturnsNotFoundWithoutCreatingRow` 均对应真实既有测试，新增交错用例可扩展现有 `EmployeeContractMysqlTest`/`EmployeeContractCleanupTest`。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## 2026-12-22 基础能力接入与收尾验收

- 已将最新 dev（66094ca8，含 #165 基础识别/薪资/OCR 与 #163 共享预览）合入本分支，合并提交 72defaa2；保留原 PR160 贡献提交作者与时钟。
- 冲突解决保留 PR160 待入职上传/识别、清理互斥、人员与首份合同原子创建、表单与共享预览流程，同时接入 dev 的生成客户端、月薪模型、基础识别/OCR 与清理实现。
- 修复基础能力接入后暴露的接口缺口：在合同模型中补齐共享 EmployeeContractRules 草稿/PDF/月薪校验；BackendApi 解码 2xx 原始 JSON 并稳定映射生成响应格式/类型错误为 malformedResponse；去重测试合同替身识别字段/方法；按首份合同必填规则更新既有人员表单/页面测试夹具。
- 通过现有 scripts/ci/check_contract.py --refresh 刷新 OpenAPI（含待入职上传/识别端点）与生成客户端。
- 验证：相关前端测试文件 128 项通过，全量 flutter test --no-pub 4168 项通过（2 项既定跳过），flutter analyze --no-pub 无问题，Dart 格式检查通过；相关后端套件通过（EmployeeContractHttpTest 26 项新流程/回归用例通过，真实 native OCR 用例在无 /opt 运行包的 Windows 本机不可执行，已由 #165 容器验收；EmployeeContractMysqlTest、EmployeeContractCleanupTest、EmployeeContractOssTest、用户/审计/ConditionalReadRevision 相关测试类全部通过）；openspec validate --specs 79 项全部通过。
- 任务与测试清单全部完成，主规格已同步，backend--user、backend--employee-contract、frontend--admin-personnel Anvil sidecar 已按本变更更新，按流程归档本 change。无遗留阻塞项。
- 追加同步最新 origin/dev（`8286083a`，含 #159/#162/#164 归档与客户类型改动）：解决主规格/侧车与 #159 已有员工识别需求并存冲突，合并后再次去除测试合同替身重复的 `recognizeContract` 定义；重新执行相关前端测试 134 项、Dart 静态分析与格式检查均通过，主规格 `openspec validate --specs` 79 项通过。

## 2026-12-23 实现收尾

- PR160 已同步最新 dev，冲突已解决并保留首份合同原子创建、待入职凭据、识别和前端表单接线。
- 后端 Maven test-compile 通过；相关 MySQL 运行依赖留给 dev CI。
- 任务 1.1、1.2、2.1、3.1、3.2、3.3 已完成。

