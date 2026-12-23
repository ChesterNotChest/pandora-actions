## 1. 合同页图与单次模型请求

- [ ] 1.1 按 D2、D3 实现 `backend--employee-contract / 管理员上传凭据合同的模型图片字段识别 / 成功识别六字段与空值、模型按序读取中文 PDF 页图`。复用 PDFBox 逐页渲染、编码和释放图像，现有模型通过同一条请求读取有序页图与文字提示。用 `modelReadsChinesePdfPageImagesInOrder` 和 `recognitionUsesConfiguredModelAndResponseFormatModes` 检查实际消息结构、单次调用、六字段与普通报告兼容性。
- [ ] 1.2 核对 `backend--employee-contract / 管理员上传凭据合同的模型图片字段识别 / 凭据、权限与角色隔离、模型或整体不可解析失败不造数据、外部网络不占事务且不泄露内容`。改造 `EmployeeContractHttpTest` 的权限、失败、日志及并发测试，验证缺少模型配置、非成功响应、超时和异常内容的处理。

## 2. 待入职与已有员工入口

- [ ] 2.1 落实 `backend--employee-contract / 新员工无 userId 的待入职上传与识别凭据 / 新员工上传与识别无需 userId、凭据作用域、角色与单文件约束`。用 `pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline`、`pendingReceiptCrossScopeRejected` 与 OSS 凭据测试核对作用域、对象和无写入行为。
- [ ] 2.2 验证 `backend--employee-contract / 合同识别统一截止时间与请求超时一致 / 剩余预算不足停止后续识别、浏览器调用显式使用统一超时`。运行 `recognitionDeadlineStopsBeforeNextPageOrModel`、`recognitionModelRequestTimeoutUsesRemainingDeadline` 与两入口的 `backend_employee_contract_repository_test.dart` 用例。
- [ ] 2.3 核对 `frontend--admin-personnel / 已有员工合同上传后识别预填与差异警告 / 上传成功后自动预填合同字段、识别失败保留附件与表单并可重试或手填、三个身份字段分别显示差异警告且不阻断提交、手改保护、提交清理与迟到结果丢弃`。用人员合同控制器、窗格测试验证交互和人工修改保护。

## 3. 运行镜像与发布

- [ ] 3.1 按 D1 处理 `backend--employee-contract / 管理员上传凭据合同的模型图片字段识别 / 模型按序读取中文 PDF 页图` 的依赖和交付。移除本地识别适配器、JNA、运行包及其生产和 dev 发布步骤，用部署契约、暂存目录检查及发布镜像核实交付内容。
