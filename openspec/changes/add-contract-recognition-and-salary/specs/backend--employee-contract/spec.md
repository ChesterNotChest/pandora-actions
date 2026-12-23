# Spec Delta

## REMOVED Requirements

### Requirement: 管理员上传凭据合同的 OCR 与模型字段识别
**Reason**: 完全移除微信 OCR/JNA/运行包，识别改为现有模型读取 PDF 页图。
**Migration**: 由同能力的“管理员上传凭据合同的模型图片字段识别”承接，权限、六字段与失败语义不变。

## ADDED Requirements

### Requirement: 管理员上传凭据合同的模型图片字段识别

管理员 SHALL 凭上传凭据调用 `POST /api/users/{userId}/employee-contract-recognitions`，将已校验 PDF 逐页渲染为 JPEG 页图后与文字提示一次提交现有兼容 `/chat/completions`（复用 `AI_BASE_URL`/`AI_API_KEY`/`AI_MODEL`）并返回 `idCard`、`name`、`phone`、`startsOn`、`endsOn`、`salary` 六字段候选；仅管理员 `mng:edit:ectr`，凭据/对象不符返回 `VALIDATION_FAILED` 且不调用模型，单字段无效为 `null`，模型失败/超时/整体不可解析 MUST 返回 502 `AI_UPSTREAM_FAILED`。识别 MUST NOT 落库/改合同/占事务行锁，不依赖本地 OCR/JNA/运行包或额外模型；日志与错误响应不输出身份、凭据、原文、正文、图片或原始响应。

#### Scenario: 成功识别六字段与空值

- **WHEN** 管理员上传有效合同 PDF 并以凭据请求识别，模型基于全部页图返回可解析 JSON 对象，其中部分字段缺失或单字段类型/日期/月薪格式无效
- **THEN** 返回 HTTP 200 与六字段候选：合法字段原样保留，缺失、空白或无效单字段置为 `null`，日期为 `yyyy-MM-dd`、`salary` 为两位小数正金额字符串；不新增或修改人员/合同、不保存识别结果

#### Scenario: 模型按序读取中文 PDF 页图

- **WHEN** 管理员以含中文合同字段的多页 PDF（含空白页）调用识别，全部页面经 PDFBox 按原顺序逐页渲染约 150 DPI JPEG（必要时等比控制长边约 2000px，逐页释放）并一次提交模型
- **THEN** 请求 JSON 的用户内容按页序包含全部页的 `image_url` 的 `data:image/jpeg;base64,...` 内容块与文字提示，无业务页数上限、不截断页或改页序；模型返回对应六字段候选，且不依赖或启动本地 OCR、JNA、OCR 运行包或额外模型请求

#### Scenario: 凭据、权限与角色隔离

- **WHEN** 员工、创始人、部门负责人、团队长或另一员工请求识别，或管理员使用他人/他员工/过期/伪造凭据、对象大小或摘要不符的凭据请求识别
- **THEN** 非管理员被拒绝且不返回字段或合同信息；凭据或对象不符返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.uploadReceipt`）且不调用模型；仅管理员本人本员工有效凭据可识别

#### Scenario: 模型或整体不可解析失败不造数据

- **WHEN** 模型请求上游/超时失败，或模型未配置/返回内容整体不可解析或非 JSON 对象
- **THEN** 返回 HTTP 502 `AI_UPSTREAM_FAILED`，响应不含候选字段，不创建或修改人员与合同，不改变上传凭据与已上传对象；之后重试成功可返回真实候选字段；单字段无效不属于整体失败

#### Scenario: 外部网络不占事务且不泄露内容

- **WHEN** 识别请求等待模型响应期间，同一员工并发执行合同创建或停用事务
- **THEN** 识别不持有数据库事务或该员工行锁，不阻塞并发写事务；日志与错误响应不包含 PDF 正文、页图或 data URL、模型原文、身份证号、姓名、手机号、薪资、凭据或对象 Key

## MODIFIED Requirements

### Requirement: 合同识别统一截止时间与请求超时一致

整次合同识别 SHALL 在服务入口读取 OSS 前创建统一绝对截止时间（采用 `min(pandora.ai.read-timeout-seconds, 180秒)` 总预算，不新增业务页数上限或截断配置），同一 deadline 覆盖 OSS 完整 body 读取/校验（超时中止并关闭流）、PDF 逐页渲染/JPEG 编码与单次模型请求；剩余预算不足 MUST 不发起模型请求并立即返回 `AI_UPSTREAM_FAILED`，模型 HTTP 超时取既有读取超时与剩余预算的较小值。浏览器识别请求 SHALL 通过实际 API 调用的 `requestTimeout` 参数显式传递覆盖后端总预算的超时，复用当前超时配置、不新增识别专用配置项，不得沿用普通请求默认超时导致提前断开。

#### Scenario: 剩余预算不足停止后续识别

- **WHEN** 多页 PDF 在渲染/编码或模型请求前耗尽统一截止时间，或 OSS 读取耗尽剩余预算
- **THEN** 立即返回 `AI_UPSTREAM_FAILED`，不再渲染后续页面且不发起模型请求，不返回伪造字段；不设业务页数上限、不截断页面或图片、不重试或分页请求

#### Scenario: 浏览器调用显式使用统一超时

- **WHEN** 前端识别适配器调用合同识别端点
- **THEN** 实际 API 调用显式传入覆盖后端总预算的 `requestTimeout` 参数，不沿用普通请求默认超时导致客户端提前超时而后端继续识别

### Requirement: 新员工无 userId 的待入职上传与识别凭据

新员工尚无 `userId` 时，管理员 SHALL 经 `POST /api/employee-contract-uploads` 上传单个真实 PDF（沿用 20 MiB/单文件规则并写入待入职 Key `pending/{actorId}/{uuid}.pdf`），返回绑定管理员、待入职范围、对象 Key、大小、摘要与时效的 HMAC 凭据；不新增草稿表、不要求 `userId`。管理员 SHALL 用该凭据调用 `POST /api/employee-contract-recognitions` 取六字段结果（复用同一页图模型识别与统一截止时间）。待入职与已有员工凭据 MUST NOT 互用于创建/识别；两端点仅管理员 `mng:edit:ectr`，非管理员、跨操作者、篡改、过期或对象不符均拒绝且不访问模型。上传与识别 MUST NOT 占用数据库事务或行锁，不记录/输出敏感识别内容。

#### Scenario: 新员工上传与识别无需 userId

- **WHEN** 管理员向 `POST /api/employee-contract-uploads` 上传合法单文件 PDF，再以返回的待入职凭据请求 `POST /api/employee-contract-recognitions`
- **THEN** 上传返回既有形状的 `uploadReceipt`、文件名、大小与到期时刻，响应不含对象 Key；待入职 Key 形态为 `pending/{actorId}/{uuid}.pdf` 且 `actorId` 为上传管理员标识；识别返回六字段候选结果（缺失/无效为 `null`，入口在 OSS 读取前创建绝对 deadline 且覆盖 OSS 读取、逐页渲染/编码与单次模型请求），全部页按序提交且不要求也不创建 `userId`、不写草稿或合同记录

#### Scenario: 凭据作用域、角色与单文件约束

- **WHEN** 非管理员上传或识别；或使用已有员工凭据调用待入职识别/创建；或使用待入职凭据调用已有员工识别/创建；或凭据过期、篡改、用于另一管理员、对象大小/摘要不符；或上传缺少 `file`、字段名错误、重复文件部分、伪 PDF、超过 20 MiB
- **THEN** 权限或单文件约束按既有规则拒绝；跨范围/过期/篡改/跨操作者凭据返回 `VALIDATION_FAILED` 且不修改数据、不访问模型、不返回凭据或对象 Key；仅管理员本人待入职有效凭据用于待入职流程
