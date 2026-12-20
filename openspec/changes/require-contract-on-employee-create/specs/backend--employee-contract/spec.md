# Spec Delta

## ADDED Requirements

### Requirement: 新员工无 userId 的待入职上传与识别凭据

新员工尚无 `userId` 时，管理员 SHALL 经 `POST /api/employee-contract-uploads` 上传单个真实 PDF（沿用 20 MiB/单文件规则），写入待入职 Key `pending/{actorId}/{uuid}.pdf` 并返回绑定管理员、待入职范围、对象 Key、大小、摘要与时效的 HMAC 凭据；不新增草稿表、不要求 `userId`。管理员 SHALL 用该凭据调用 `POST /api/employee-contract-recognitions` 取六字段结果（复用基础本地 OCR/模型契约与统一截止时间，失败可人工填写）。待入职凭据 MUST NOT 用于已有员工创建/识别，已有凭据 MUST NOT 用于新员工流程；两端点仅管理员 `mng:edit:ectr`，非管理员、跨操作者、篡改、过期或对象不符均拒绝且不访问 OCR/模型。上传与识别 MUST NOT 占用数据库事务或行锁，不记录敏感识别内容。

#### Scenario: 新员工上传与识别无需 userId

- **WHEN** 管理员向 `POST /api/employee-contract-uploads` 上传合法单文件 PDF，再以返回的待入职凭据请求 `POST /api/employee-contract-recognitions`
- **THEN** 上传返回既有形状的 `uploadReceipt`、文件名、大小与到期时刻，响应不含对象 Key；待入职 Key 形态为 `pending/{actorId}/{uuid}.pdf` 且 `actorId` 为上传管理员标识；识别返回六字段候选结果（缺失/无效为 `null`，空白页不导致整份失败，入口在 OSS 读取前创建绝对 deadline 且覆盖 OSS 读取、锁等待、逐页 OCR 与模型），全过程不要求也不创建 `userId`、不写草稿或合同记录

#### Scenario: 凭据作用域、角色与单文件约束

- **WHEN** 非管理员上传或识别；或使用已有员工凭据调用待入职识别/创建；或使用待入职凭据调用已有员工识别/创建；或凭据过期、篡改、用于另一管理员、对象大小/摘要不符；或上传缺少 `file`、字段名错误、重复文件部分、伪 PDF、超过 20 MiB
- **THEN** 权限或单文件约束按既有规则拒绝；跨范围/过期/篡改/跨操作者凭据返回 `VALIDATION_FAILED` 且不修改数据、不访问 OCR/模型、不返回凭据或对象 Key；仅管理员本人待入职有效凭据用于待入职流程

### Requirement: 待入职首份合同引用与待入职附件清理保护

员工与首份合同原子创建成功时，`employee_contract.attachment_object_key` SHALL 保存待入职凭据对应的对象 Key，既有详情、下载、审计与引用判断按该 Key 正常工作，不移动或复制对象。待入职对象创建与清理 SHALL 以现有上传管理员用户行锁互斥：创建事务持锁至提交或回滚并在锁内复核对象匹配后写入，清理事务持同一锁后复核无引用再删除；清理先完成时创建 MUST 以 `VALIDATION_FAILED` `contract.uploadReceipt` 原子拒绝且不写任何行。未引用对象仅在超过宽限期且确认无引用时删除；已引用对象（含停用）MUST NOT 删除；读库失败、删除失败或删除结果不明 MUST 不丢失已引用对象，并对仍存在的对象保留供后续轮次重试。待入职对象 MUST NOT 被解析为伪造用户标识，同一对象至多被一份合同引用。

#### Scenario: 提交失败后待入职对象安全清理

- **WHEN** 待入职上传成功但人员或首份合同创建因校验、冲突、审计或数据库失败回滚，随后清理轮次扫描该待入职对象
- **THEN** 宽限期内保留对象；超过宽限期且数据库确认无引用时删除；数据库读取失败、删除失败或提交结果不明时保留并等待后续轮次，不产生合同或用户记录

#### Scenario: 已引用待入职对象不被清理

- **WHEN** 人员与首份合同原子创建成功，之后清理轮次扫描该待入职对象，或合同被停用后再扫描
- **THEN** 合同引用该待入职对象 Key，详情与下载可读取同一附件；清理确认引用存在后不删除对象，已停用历史同样受到保护

#### Scenario: 创建与清理交错时按上传者行锁互斥

- **WHEN** 创建预检通过后，清理轮次与创建事务并发处理同一待入职对象：清理先取得上传管理员用户行锁并删除对象，或创建先取得该锁并提交首份合同
- **THEN** 清理先完成时，创建取得同一锁后在锁内复核对象不存在，返回 HTTP 400 `VALIDATION_FAILED` 定位 `contract.uploadReceipt`，不创建用户、合同或成功审计，不保存悬空引用；创建先提交时，清理取得锁后在锁内看到已提交合同引用并保留对象，不删除附件；锁为数据库行锁并覆盖各自事务提交/回滚，不依赖 JVM 锁或仅加大宽限期
