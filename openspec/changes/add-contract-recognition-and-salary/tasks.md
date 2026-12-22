# Tasks

## 1. 合同月薪事实与单向迁移

- [x] 1.1 按 design D1 创建薪资迁移，清退旧测试合同后添加 `salary DECIMAL(18,2) NOT NULL CHECK (salary > 0)`；更新 `EmployeeContract`、`EmployeeContractDtos`、`EmployeeContractOperations` 的构造、校验、保存、重试比较和读取，日期继续使用 DATE。实施时按最新 dev 衔接可用迁移编号，并同步实际迁移文件引用。扩展并运行 test-plan 中 `EmployeeContractMysqlTest`、`EmployeeContractHttpTest` 用例，覆盖 `backend--employee-contract / 劳动合同人民币月薪必填且为正十进制金额 / 合法月薪入库与读回、非法或缺省月薪整单拒绝、旧测试合同清退后单向升级薪资`。
- [x] 1.2 按 design D5 更新既有合同/安全测试中的实体、请求构造器和前端 `support/fake_employee_contract_repository.dart` 夹具，提供合法正月薪并保留原有断言；运行对应 `EmployeeContractTest`、`SecurityFileTest` 及前端人员合同测试，验证新增必填字段后的编译和原有合同行为。映射同一 Requirement 的 `合法月薪入库与读回、非法或缺省月薪整单拒绝`。

## 2. OCR 与现有模型通道复用

- [x] 2.1 按 design D2 在 `EmployeeContractModule` 实现/复用 `ContractOcrClient` 和 `WechatContractOcrClient`：在 `pom.xml` 固定 `net.java.dev.jna:jna:5.14.0`，JNA 映射 SDK v0.2.1 C ABI，显式路径 `/opt/wechat`、`/opt/wechat/wxocr`、`/opt/wechat-ocr-sdk/bin/wechatocr-worker`；`extractText(pdfBytes, absoluteDeadline)` 使用进程内 `ReentrantLock.tryLock(remaining)`，等待耗尽或剩余 <1ms 即返回 `AI_UPSTREAM_FAILED` 且不创建 engine/临时目录；获锁后逐页 RGB 渲染并调用、同一 deadline、空白页跳过/不截断，`wco_create.startup_timeout_ms`/`wco_recognize.timeout_ms` 传正值并限制在剩余预算/SDK 上限内（避免 0 被解释为默认或非法参数），渲染完成调用 `wco_recognize` 前重算剩余并再次检查，`try(PDDocument)` 管理文档（`PDFRenderer` 非 `Closeable` 不写进 try-with-resources），逐次 `finally` 销毁 result、整次 `finally` 销毁 engine 并清理临时文件，空闲无 `wxocr`/worker 子进程。复用 PDFBox 与现有 `ContractOcrClient` 契约，不新增云 OCR 适配/依赖/RAM 权限。验证 Maven 编译、既有依赖解析与 test-plan 中多页/空页、失败与截止时间用例（fake 替身）；映射 `backend--employee-contract / 管理员上传凭据合同的 OCR 与模型字段识别 / 成功识别六字段与空值、OCR 或整体不可解析失败不造数据`，以及 `合同识别统一截止时间与请求超时一致 / 剩余预算不足停止后续识别`。
- [x] 2.2 按 design D2 更新 `Dockerfile`、`.dockerignore`、`Jenkinsfile`、`deploy/deploy-dev.sh`：业务基础镜像改为基于 Ubuntu 24.04（glibc 2.39）的 Temurin 21 JRE 并安装 `libglib2.0-0t64` 与 `wget`（保持既有 HEALTHCHECK 可用）、设置 `LD_LIBRARY_PATH=/opt/wechat`；Jenkins 构建端从固定官方 URL/受控制品来源按固定 SHA256 准备 SDK v0.2.1（`bin/wechatocr-worker`、`lib/libWeChatOCR.so.0.2.1` 及符号链接）和官方 Linux 微信 4.1.13.29 解包 runtime（`wxocr`、`libwxocr.so`、`libmmmojo.so`、`libowl.so` 等及 `ocr_model/` 全部权重，保留完整约 754MiB 运行树不随意裁剪），组装成固定运行包；在既有 Jenkins“测试并打包服务端”阶段临时启动 Ubuntu 24.04（glibc 2.39 且安装 `libglib2.0-0t64`）JDK 21 测试容器，复用既有后端测试流程挂载仓库源码与既有 MySQL 测试隧道端口/环境、将同一运行包解到容器固定 `/opt/wechat`、`/opt/wechat-ocr-sdk`（不改宿主机 Jenkins agent 镜像、不新增常驻服务/额外 CI 门禁/预检/模拟部署），随既有 CD 上传到部署 staging 并打入最终镜像 `/opt/wechat-ocr-sdk`、`/opt/wechat`；校验输入/运行包 SHA256 与必需文件、镜像内 `test -x /opt/wechat/wxocr` 与 `LD_LIBRARY_PATH=/opt/wechat ldd /opt/wechat/wxocr` 无缺失；目标 ECS 与测试运行期均不下载模型，权重和运行包二进制不入 Git。在既有 `EmployeeContractHttpTest` 增加并运行真实 native/runtime 中文 PDF 用例 `wechatOcrRecognizesChinesePdfWithPackagedRuntime`（以无子进程/临时文件间接观测释放）及 `wechatOcrSerialLockWaitExhaustedFailsWithoutEngine`，覆盖 `backend--employee-contract / 管理员上传凭据合同的 OCR 与模型字段识别 / 真实本地 OCR 读取中文 PDF` 与截止时间锁等待场景；不新增测试类/独立 CI 门禁。
- [x] 2.3 按 design D3 提取 `services/shared/ai/OpenAiCompatibleModelClient` 的现有 HTTP 技术层，使 `ExternalModelClient` 保留原报告 schema、修订工具、配置、错误码及日志行为；在 `EmployeeContractRecognition` 实现六字段 JSON、逐字段无效置 null 与整次 deadline，继续使用原 `AI_MODEL` DeepSeek 接口。运行既有 `ExternalModelClientTest`、`ExternalModelClientTraceTest` 及 test-plan 指定识别用例，验证报告回归和识别字段、整体失败、剩余预算。映射前述识别 Requirement 的 `成功识别六字段与空值、OCR 或整体不可解析失败不造数据`，以及统一截止时间 Requirement 的 `剩余预算不足停止后续识别`。

## 3. 识别端点、契约与客户端超时

- [x] 3.1 按 design D4 接入 `EmployeeContractController` 与无事务的 `EmployeeContractService.recognize`：在服务入口读取 OSS 前创建绝对 deadline，为 `OssStorage` 增加最小 `byte[] read(String key, Instant deadline)`（不改现有 `get` 惰性流语义；在既有 `execute` 有界任务内 `getObject`+读完完整 body+关闭流，读取超时/预算不足中止并关闭）并由 `EmployeeContractAttachments.readVerified(uploaded, deadline)` 使用，将同一 deadline 传入 `EmployeeContractRecognition.recognize(bytes, deadline)`（覆盖 OSS 完整读取、锁等待、逐页 OCR 与模型），复用上传凭据及受控 OSS 读取，保持当前管理员权限与字段错误映射。扩展并运行 `EmployeeContractHttpTest`、`EmployeeContractOssTest`、`OssStorageTest` 的 test-plan 用例（含慢 body/读取超时），覆盖 `backend--employee-contract / 管理员上传凭据合同的 OCR 与模型字段识别 / 凭据、权限与角色隔离、外部网络不占事务且不泄露内容、OCR 或整体不可解析失败不造数据`，以及 `合同识别统一截止时间与请求超时一致 / 剩余预算不足停止后续识别、浏览器调用显式使用统一超时`。
- [x] 3.2 导出 OpenAPI 并按现有 `scripts/ci/check_contract.py --refresh` 流程刷新客户端；在合同 repository/model 接入薪资与识别响应，在 `AdminApi.invoke`/`BackendApi.invoke` 及所有实现（含审计适配器）转发可选 `requestTimeout`，识别请求上限为 180 秒。更新 `TestAdminApi` 并运行 test-plan 中 API 适配器、后端预算用例，覆盖 `backend--employee-contract / 合同识别统一截止时间与请求超时一致 / 浏览器调用显式使用统一超时、剩余预算不足停止后续识别`；核对后端配置 60/180/300 秒时预算分别为 60/180/180 秒。

## 4. 月薪输入与只读展示

- [x] 4.1 按 design D1/D4 更新 `employee_contract_models.dart`、`EmployeeContractRules`、controller 与 `employee_contract_pane.dart`：详情展示月薪，新建表单提供必填月薪输入及提交前静态校验，提交规范两位小数字符串。运行 test-plan 中 controller、pane、API 适配器用例，覆盖 `frontend--admin-personnel / 合同月薪展示与表单校验 / 合法月薪规范化提交与展示、非法月薪就近拦截、已提交合同只读展示月薪`。

## Workflow follow-up

- 接线和界面验收完成后执行官方 verify，同步主规格及 Anvil sidecar，再归档本 change；新员工与已有员工表单消费同一识别基础能力。
