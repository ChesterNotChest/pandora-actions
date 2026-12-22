# Tasks

## 1. 待入职附件与识别接口

- [x] 1.1 在 `EmployeeContractAttachments` 按 design D1 扩展待入职对象 Key（`pending/{actorId}/{uuid}.pdf`）、凭据作用域与校验，复用当前 PDF、OSS、HMAC 和时效规则，新增带绝对 deadline 的 `readVerified(uploaded, deadline)` 并复用 `OssStorage.read(key, deadline)`（在既有 `execute` 有界任务内读完并关闭完整 body，保留原 `get` 惰性流语义），并补充 `requireObjectMatches` 的对象缺失 NOT_FOUND 映射；按 D2 在 `EmployeeContractController`/`EmployeeContractService` 接入无 userId 上传和识别端点，`recognizeForNewEmployee` 入口在 OSS 读取前创建绝对 deadline 并传入 OSS 读取/基础识别层（锁等待、逐页 OCR、模型共用），识别复用基础 change。扩展并运行 test-plan 中 `EmployeeContractHttpTest`、`EmployeeContractOssTest` 对应用例，覆盖 `backend--employee-contract / 新员工无 userId 的待入职上传与识别凭据 / 新员工上传与识别无需 userId、凭据作用域、角色与单文件约束`（含 OSS 读取/锁等待耗尽预算失败断言）。
- [x] 1.2 按 design D4 扩展 `EmployeeContractCleanupService` 的待入职前缀扫描（解析 `pending/{actorId}/{uuid}.pdf`）、引用确认与现有 `UserLifecycleLockPort` 上传管理员用户行锁：清理事务持 `REQUIRES_NEW`/`READ_COMMITTED`，锁内二次查询引用并删除对象，锁覆盖到提交/回滚；继续使用现有宽限与清理路径。扩展并运行 test-plan 中清理用例，覆盖 `backend--employee-contract / 待入职首份合同引用与待入职附件清理保护 / 提交失败后待入职对象安全清理、已引用待入职对象不被清理、创建与清理交错时按上传者行锁互斥`。

## 2. 人员与首份合同原子创建

- [x] 2.1 按 design D3 修改 `UserDtos.CreateRequest`、`UserService`、`UserOperations` 与合同创建编排：管理员 `POST /api/users` 必传首合同；创建事务先以现有 `UserLifecycleLockPort` 锁上传管理员用户行，锁内执行对象复核后再写入人员、合同、两条审计并保留授权修订失效，对象已被清理时整单以 `contract.uploadReceipt` 拒绝且不写任何行。按 D6 更新全部受影响的 DTO 构造器、审计/组织/任务夹具，并为 `UserTest/EmploymentDurationTest.java`、`UserTest/UserActiveCountTest.java`、`UserTest/UserActiveCountHttpTest.java`、`UserTest/UserSearchSqliteTest.java` 的直接 `new UserService(...)` 调用注入测试 fake onboarding port/补合法合同与凭据 fixture。扩展并运行 test-plan 对应的 `UserTest`、`EmployeeContractTest`、`AdminAuditLogTest`、`NotificationTest/ConditionalReadRevisionMysqlTest.java::userCreateAdvancesAuthorizationRevisionAtCommit` 用例，并回归既有 `UserLifecycleLockSqliteTest::不存在用户只空锁，不创建记录`、`UserServiceTest::missingUserDisableReturnsNotFoundWithoutCreatingRow`；真实提交、回滚、并发及创建/清理交错用例采用已设计的事务边界（含可控同步点）。覆盖 `backend--user / 新增员工必须与首份劳动合同原子创建 / 合法人员与首份合同原子创建、缺合同或合同非法整单拒绝、冲突或审计失败整体回滚、同凭据并发或复用仅成功一次`，以及 `backend--employee-contract / 待入职首份合同引用与待入职附件清理保护 / 创建与清理交错时按上传者行锁互斥`；合法创建断言后续读取不含凭据/对象信息。
- [x] 2.2 扩展既有 `AdminSetupHttpMysqlTest::emptyApplicationRegistersWithFixedCode` 的初始化断言，保持单一 fresh-DB 用例；运行既有资料编辑、复职、离职及密码重置相关测试。覆盖 `backend--user / 注册初始化与既有人员路径不受首合同约束 / 首次管理员注册初始化无需合同、既有资料编辑与复职无需合同`。

## 3. 新增人员表单与共享附件预览

- [x] 3.1 按 design D5 更新 `personnel_models.dart`、人员/合同 repository 及后端适配器，导出 OpenAPI 并通过现有 `scripts/ci/check_contract.py --refresh` 刷新客户端；在 `PersonnelFormController` 创建模式加入首合同草稿、上传、识别、手改保护、错误映射与成功清理。运行 test-plan 指定的人员 controller、API 适配器测试，覆盖 `frontend--admin-personnel / 新增人员表单必传合同并自动识别预填 / 上传成功预填人员身份与首份合同字段、识别失败或字段缺失保留并允许人工提交、未上传或非法 PDF 阻断提交、人工字段、期限与编辑模式`。
- [x] 3.2 在 `personnel_form_dialog.dart` 接入首合同字段和上传状态，沿用现有组件及提交前静态校验；按 D5 用本地文件字节、`closeSignal` 与捕获目标的 `isCurrent` 接入 `preview-employee-contract-inline` 共享弹窗。扩展并运行 `personnel_form_dialog_test.dart` 的 test-plan 对应用例，覆盖 `frontend--admin-personnel / 新员工首份合同附件复用共享预览入口 / 上传成功可预览首份合同本地 PDF、替换失败与提交后预览状态`，识别普通通知保持预览。
- [x] 3.3 接通新增人员提交和结果交付，保留一次性初始密码、重复身份证提示、继续分配与刷新流程；合同/人员字段错误就近回填且草稿、附件和有效凭据保留。运行 controller、表单及 `admin_personnel_page_test.dart` 对应用例，覆盖 `frontend--admin-personnel / 新增人员原子提交与失败保留 / 完整表单提交原子创建成功、合同或人员字段错误就近回填并保留、重复身份证冲突保留并走复职提示`。

## Workflow follow-up

- 基础变更的本地 WeChatOCR 适配器、glibc 运行镜像、CD 运行包/权重交付及真实 OCR 用例完成后接入；完成用户界面验收及官方 verify，再同步主规格与 Anvil sidecar、归档本 change。


## 2026-12-23 收尾记录

- 已同步 dev（含 #159、#162、#164 及合同基础实现），保留 PR160 原作者提交与首合同原子创建流程。
- 冲突接线已完成：待入职上传、识别、生成客户端、月薪字段、OCR/OSS deadline 和原子创建入口保持一致。
- 后端 mvnw -B -ntp -DskipTests test-compile 通过；本地未运行 MySQL 集成测试。

