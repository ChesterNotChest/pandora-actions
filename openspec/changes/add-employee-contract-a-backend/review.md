# 实现复审

## 审查记录

- PR：#108，`feat/contract-a-backend`。
- 本轮实现提交：`4e39c2813869b6ec496bcd682360f51536148ff9`，包含修正提交 `06e95555` 及与 dev 的同步。
- 依据：分配的 `add-employee-contract-a-backend` 全部两份 SPEC（11 项 Requirement、23 个 Scenario）、proposal、design D1–D5、tasks、test-plan；实际表、迁移、权限、服务、控制器、附件、部署、清理和测试正文。
- 已阅读 [B 在 #108 的依赖同步评论](https://github.com/ChesterNotChest/pandora-actions/pull/108#issuecomment-7316666756)，核对其所需的七个接口、生成物及二进制附件通道。
- 本轮只更新 review.md 并清退根 QUESTIONS 已解决的客户问题，不修改实现、SPEC、任务勾选或测试。

## 结论

VERDICT: REQUEST_CHANGES

上轮意见 1–4 已修正，撤下原有缺陷；意见 5 的契约导出仍未交付，意见 6 的业务验收已补一部分，尚有既定场景未落实。本轮不再把已修好的密钥初始化、清理接线和跨页夹具列为未修复问题。

## 上轮整改核对

| 上轮意见 | 本轮核对 |
|---|---|
| 生产部署未初始化密钥 | Jenkinsfile 已分发脚本，并在构建/启动前初始化 ai.env；dev 入口共用同一脚本。 |
| 空密钥每次生成新值 | 已读取最后一个配置值、原位处理空行，并在 flock 后重读；已有合法值复用。原缺陷已修正，空值行为测试仍需补齐。 |
| 清理无触发且跨轮饿死 | 已有 Spring 定时入口、可配置有界页数/批次及实例内游标；扫到末尾回到开头。用户锁、新事务、宽限及已停用引用保护保留，符合沿用头像策略的要求。 |
| 跨页默认合同夹具构造冲突 | 已先创建并停用历史，再创建生效合同；20 条输入的首 10 条不含默认合同，构造顺序已修正。 |
| 契约导出 | 仍未完成，见意见 1。 |
| 业务验收 | 已新增同凭据重试/改字段冲突、创建审计失败回滚和三项清理测试；剩余见意见 2。 |

## 全量规格核对

| Requirement | 实现核对及剩余验收 |
|---|---|
| 合同事实日期与永久停用 | V59/实体保存 DATE、唯一对象 Key 和首次 disabled_at；无派生列或恢复/编辑/删除端点。仍需实际事务验证停用历史和失败回滚。 |
| 统一纯函数派生状态 | 状态、列表、详情及提醒统一使用 EmployeeContractStatus 和 BusinessDate；日期边界单测通过，业务午夜输入仍待补。 |
| 同员工未停用期间互斥 | 创建、停用共用用户行锁；闭区间互斥、停用释放及无期限判定已实现。停用与新增并发分支待补。 |
| 管理员专属受控附件 | 七入口逐次校验 ectr，目标员工和合同归属受控；PDFBox 解析、20 MiB 上限、凭据身份和摘要校验、后端流式下载均已实现。完整 HTTP 边界及五职位矩阵待补。 |
| 到期提醒按页面人员批量读取 | 去重本批 id，一次查询未停用合同，再按统一规则派生 0–30 天；不写提醒状态。批量查询次数及全部排除条件的业务断言待补。 |
| 全局默认合同与分页一致 | 默认查询不受页码影响，先生效中、再最早未生效、再最近历史；修正跨页夹具，未来合同分支和真实执行待完成。 |
| 上传幂等重试与有界孤儿清理 | 同对象判断先于期间互斥；清理调度/跨轮推进已接线。未知提交、删除失败、跨轮扫描和并发的业务验收待补。 |
| 上传凭据密钥首次生成并持久复用 | 两部署入口、flock、原子写入和合法值复用已实现；同密钥跨实例验签单测通过，真实初始化的空值与持久配置闭环待验证。 |
| 历史附件命名不依赖上传临时名称 | DTO 与下载共用 safePdfFileName；不存原文件名，下载经所选合同 Key 取 PDF。中文下载头及不同历史内容字节断言待补。 |
| 资源后缀覆盖八类资源 | 保留原后缀并登记 cust/memb/ectr，没有改写既有语义；既有解析回归的实际映射待核对。 |
| 劳动合同权限矩阵增量 | V59 仅 ADMIN view/edit=mng，其余四职位 stp；cust/memb 行未覆盖。HTTP 测试仍只取员工和创始人的部分端点，五职位完整验收待补。 |

## 修改意见

### 1. [P2] 七个劳动合同接口的正式契约及生成客户端仍未交付，直接阻挡 B 的既定对接

定位：[任务 4.2/4.3](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/openspec/changes/add-employee-contract-a-backend/tasks.md#L28)、[EmployeeContractController](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/pandora_server/src/com/pandora/server/controller/EmployeeContractController.java#L42)、[B 的依赖说明](https://github.com/ChesterNotChest/pandora-actions/pull/108#issuecomment-7316666756)。

当前两份 openapi.json 及生成目录仍没有合同接口。合入 #110 带来的 OpenAPI 变化仅为人员表查询，与本分工的合同导出不同。B 已按固定接口准备仓储端口并明确说明，缺少生成方法导致其任务 1.3 只能断 URL，而无法验证正式客户端调用。

依照 proposal 分工、design D3/D5、任务 4.2/4.3，A 应沿用现有契约导出和 Dart 生成链路，交付七个操作的 path、operationId 和 schema，以及六个 JSON 端点的生成方法及 DTO：列表、详情、上传、新增、停用、提醒；核对 multipart 文件名/类型、DATE、PENDING、DisableResult、defaultContractId、attachmentName、asOfDate 和字段错误。附件端点仍为认证后的原始 application/pdf，B 继续复用共享 AdminApi.fetchBinary，不要求改成 JSON、公开 URL 或新 OSS 通道。

先完成 A 的正式导出并在现有依赖评论回复可供 B 接线的提交及方法，再完成 A/B 对接验收。A 负责后端事实、事务、附件和契约；B 负责消费生成客户端和实际 Web 流程，不相互等待对方代做本分工。当前本机没有运行中的 Docker Linux 引擎，导出与真实数据库测试需在项目既有可连库环境完成；不伪造生成物，不另写替代规格，不将环境准备列成新的用户产品决策。

### 2. [P2] 既定 Scenario 的业务验收仍有缺口，任务勾选与实际断言尚未对齐

定位：[并发测试](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java#L250)、[清理测试](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java#L65)、[HTTP 测试](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java#L67)、[密钥初始化测试](https://github.com/ChesterNotChest/pandora-actions/blob/4e39c2813869b6ec496bcd682360f51536148ff9/scripts/ci/tests/test_employee_contract_signing_key.py#L24)。

请按现有两份 SPEC 的 Scenario 和 test-plan 整体补齐实际输入与断言，保持测试属于业务行为，重点完成以下既定路径：

- `同员工未停用期间互斥 / 并发新增和停用`：当前只有两个新增，没有停用与新增交错。为并发请求分别提供独立上传事实，覆盖两个相交新增、先停用后新增、锁序及最终记录集合；避免全局 anyString 上传桩让不同 receipt 共用同一对象，混淆唯一对象冲突与期间互斥。
- `管理员专属受控附件 / 失败与未知提交不误删`、`上传幂等重试与有界孤儿清理 / 清理宽限与引用保护`：清理测试已有宽限内外、引用、无用户和 Key 形状输入，但还没有未知提交/读库失败保护、删除失败后重试、已停用合同引用，以及多轮跨过已引用前页再处理后页的集合断言。新增的审计回滚和幂等测试要在真实事务中执行。
- `管理员专属受控附件 / 上传准入与提交前提、角色与附件隔离`、`劳动合同五职位矩阵`：补真实可解析 20 MiB 和超一字节输入、五职位各合同入口、管理员跨员工/合同归属检查、缺对象或摘要不符不入库。当前 MockMvc multipart 绕过实际 servlet 传输解析，名为“传输层拒绝”的 21 MiB 用例实际只触达业务限制；按既有 HTTP 验收验证真实传输入口的上限。
- `统一纯函数派生状态 / 签订日期和时区不歧义`、`到期提醒按页面人员批量读取 / 提醒边界和批量范围`、`全局默认合同与分页一致`：补 BusinessDate 午夜两侧、提醒完整排除条件及查询次数、只有未来合同/历史时的默认选择。现有纯函数输入和单个 30 天提醒只覆盖其中部分。
- `上传凭据密钥首次生成并持久复用`：补已有空 KEY 的生成后复用，在 Linux 执行真实脚本的首次、并发、非法及不可保存分支；使用保存下来的同一配置验证重启/另一实例原凭据，保留原时效及身份校验。
- `历史附件命名不依赖上传临时名称 / 历史下载命名与内容`：当前 HTTP 测试仅检查下载头；补异步下载实际字节、不同历史绑定及中文/分隔符规范名，验证真实附件流。

完成一轮相关业务测试后集中处理失败，再核对 tasks/test-plan 的实际对应关系。2.4、3.5、4.2、4.3 保持待办；3.4 等已勾选但缺少所要求验收的项目按真实完成情况调整。复用既有解析回归测试与新清理测试的实际位置，修正过时映射，不新增 SPEC 文字检查器，不降低现有业务断言。

## 本轮执行结果

- `mvnw.cmd -B -ntp -o -Dtest=EmployeeContractStatusTest,EmployeeContractOssTest,EmployeeContractCleanupTest test`：11 项通过，0 失败、0 跳过。
- `python -m unittest scripts.ci.tests.test_employee_contract_signing_key`：3 项因本机缺少完整 bash/openssl/flock 运行组合而跳过。
- Docker Linux 引擎当前未运行，本轮未执行 MySQL/真实 HTTP 集成测试或契约导出。
- 未触发 CI、部署或数据库变更；未新增测试和检查器。

## QUESTIONS

本分工原 Q1–Q5 已清退。最新同步 dev 又带入根 QUESTIONS 的 `feat/add-customer-b-app-1`；其正文已确认 #106 和客户端接线完成，#109 已合入，现删除该过时正文，客户 App 与合计均 1→0，保持原有格式。本轮两项待修均有现成 SPEC 和实施依据，无需新增 Q。
