# Spec Delta

## ADDED Requirements

### Requirement: 劳动合同人民币月薪必填且为正十进制金额

新合同创建请求、合同详情与分页项 SHALL 使用 JSON 字段 `salary`：人民币月薪，最多 16 位整数与 2 位小数的正十进制文本，服务端规范化并保存为精确十进制两位小数字符串（如 `"12000.00"`）。缺失、空白、`0`、负数、非十进制、超过 16 位整数或 2 位小数及超范围输入 MUST 返回 HTTP 400 `VALIDATION_FAILED` 且定位 `salary`，不新增合同；固定与无固定期限新合同均必填月薪。升级 SHALL 清退旧测试合同记录，再添加非空正金额薪资列；人员及其他业务表保留。升级后合同统一按此薪资模型读取。

#### Scenario: 合法月薪入库与读回

- **WHEN** 管理员分别为固定期限与无固定期限新合同提交合法人民币月薪 `12000`、`12000.5` 或 `9999999999999999.99`
- **THEN** 创建响应、详情与分页均返回规范两位小数字符串 `"12000.00"`、`"12000.50"`、`"9999999999999999.99"`，固定与无固定期限合同均如此，数据库按精确十进制保存并可读回

#### Scenario: 非法或缺省月薪整单拒绝

- **WHEN** 创建合同时 `salary` 缺失、空白、为 `0`、负数、非十进制、超过 16 位整数或 2 位小数、超范围
- **THEN** 返回 HTTP 400 `VALIDATION_FAILED`，`error.fields.salary` 存在，不新增合同，仅上传对象保持未引用供清理

#### Scenario: 旧测试合同清退后单向升级薪资

- **WHEN** 对含旧测试合同的数据库执行薪资升级
- **THEN** 旧合同记录被清退，人员及其他业务表保留，薪资列为非空精确十进制且必须大于 0；新合同按统一薪资模型创建与读取

### Requirement: 管理员上传凭据合同的 OCR 与模型字段识别

管理员 SHALL 凭上传凭据调用 `POST /api/users/{userId}/employee-contract-recognitions` 取 `idCard`、`name`、`phone`、`startsOn`、`endsOn`、`salary` 六字段候选。仅管理员 `mng:edit:ectr`；凭据/对象不符返回 `VALIDATION_FAILED` 且不调用后续。OCR SHALL 本机经 JNA 直调 WeChatOCR-SDK v0.2.1 与官方 Linux 微信 4.1.13.29；worker/引擎/`ocr_model` 权重 MUST 随既有 CD 进最终镜像、可由官方包解出（不入 Git、ECS 不下载）。模型仍用 `AI_MODEL`，缺失/无效为 `null`，日期 `yyyy-MM-dd`，`salary` 两位小数正金额。OCR/模型失败/超时/整体不可解析 MUST 返回 502 `AI_UPSTREAM_FAILED`。识别 MUST NOT 落库/改合同/占事务行锁，日志不记原文/字段/薪资/模型输出；权限不扩展。

#### Scenario: 成功识别六字段与空值

- **WHEN** 管理员上传有效合同 PDF 并以凭据请求识别，OCR 得到含空白页的多页文本，模型返回可解析 JSON 对象，其中部分字段缺失或单字段类型/日期/月薪格式无效
- **THEN** 返回 HTTP 200 与六字段候选：合法字段原样保留，缺失、空白或无效单字段置为 `null`，日期为 `yyyy-MM-dd`、`salary` 为两位小数正金额字符串；空白页不导致整份失败、文本不截断，不新增或修改人员/合同、不保存识别结果

#### Scenario: 真实本地 OCR 读取中文 PDF

- **WHEN** 使用交付的 SDK v0.2.1、官方 Linux 微信 4.1.13.29 runtime 与 `ocr_model` 权重，通过 `WechatContractOcrClient` 识别含中文关键字段的一页/多页合同 PDF
- **THEN** 返回文本包含预期中文关键字，多页按页序完整、空白页跳过且不截断；识别返回后 result/engine 已销毁、临时文件已清理，无 `wxocr`/`wechatocr-worker` 子进程残留

#### Scenario: 凭据、权限与角色隔离

- **WHEN** 员工、创始人、部门负责人、团队长或另一员工请求识别，或管理员使用他人/他员工/过期/伪造凭据、对象大小或摘要不符的凭据请求识别
- **THEN** 非管理员被拒绝且不返回字段或合同信息；凭据或对象不符返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.uploadReceipt`）且不调用 OCR 或模型；仅管理员本人本员工有效凭据可识别

#### Scenario: OCR 或整体不可解析失败不造数据

- **WHEN** OCR 未取得文本或上游/超时失败，或模型未配置/超时/返回内容整体不可解析或非 JSON 对象
- **THEN** 返回 HTTP 502 `AI_UPSTREAM_FAILED`，响应不含候选字段，不创建或修改人员与合同，不改变上传凭据与已上传对象；之后重试成功可返回真实候选字段；单字段无效不属于整体失败

#### Scenario: 外部网络不占事务且不泄露内容

- **WHEN** 识别请求等待 OCR 与模型响应期间，同一员工并发执行合同创建或停用事务
- **THEN** 识别不持有数据库事务或该员工行锁，不阻塞并发写事务；日志与错误响应不包含 OCR 文本、模型原文、身份证号、姓名、手机号或月薪

### Requirement: 合同识别统一截止时间与请求超时一致

整次合同识别 SHALL 在服务入口读取 OSS 前创建统一绝对截止时间（采用 `min(pandora.ai.read-timeout-seconds, 180秒)` 总预算，不新增业务页数上限或文本截断配置），覆盖 OSS 完整 body 读取/校验（超时中止并关闭流）、串行锁等待、每页 OCR 与模型调用；获取串行锁 MUST 使用 `tryLock(remaining)`，锁等待耗尽或剩余预算不足 MUST 立即返回 `AI_UPSTREAM_FAILED`、不再发起后续 OCR 页/模型调用且不创建 engine/临时目录。浏览器识别请求 SHALL 通过实际 API 调用的 `requestTimeout` 参数显式传递覆盖后端总预算的超时，复用当前超时配置、不新增识别专用配置项，不得沿用普通请求默认超时导致提前断开。

#### Scenario: 剩余预算不足停止后续识别

- **WHEN** 多页 PDF 在识别过程中耗尽统一截止时间，或 OSS 读取、串行锁等待、某页 OCR/模型调用耗尽剩余预算
- **THEN** 立即返回 `AI_UPSTREAM_FAILED`，不再渲染/调用后续 OCR 页，也不在预算不足时继续调用模型；锁等待耗尽不创建 engine/临时目录；不设业务页数上限、不截断文本、不返回伪造字段

#### Scenario: 浏览器调用显式使用统一超时

- **WHEN** 前端识别适配器调用合同识别端点
- **THEN** 实际 API 调用显式传入覆盖后端总预算的 `requestTimeout` 参数，不沿用普通请求默认超时导致客户端提前超时而后端继续识别
