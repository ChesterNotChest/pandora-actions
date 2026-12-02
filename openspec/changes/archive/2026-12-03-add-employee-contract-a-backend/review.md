# 实现复审

## 审查记录

- PR：#108，`feat/contract-a-backend`。
- 本轮实现：`e1ebacd1947306b921361b522bd282fd5275c16f`，对照前轮 `fc9e80e8`；新增内容全部为测试，未修改业务实现。
- 依据：本分工两份正式 SPEC、design D1–D5、tasks/test-plan、前轮全量核对及本次五个测试文件的实际增量；已核对 B 在 #108 的正式客户端依赖评论及 A 的最新答复。
- Git 整体同步遇到连接中断，本轮从 GitHub API 读取精确提交的完整源码与差异；没有在本地运行新版测试、修改实现或触发 CI。

## 结论

VERDICT: APPROVE

新增了清理跨轮、删除失败重试、读库失败保护、并发停用/新增、随机端口 multipart 上限、五职位列表授权及空密钥原位复用测试，属于实质验收补充。正式契约仍未导出，新 HTTP 验收有以下可直接定位的问题，其他既定场景继续按原 SPEC 收尾。

## 修改意见

### 1. [P2] 正式契约及生成客户端仍未交付

依据：`backend--employee-contract`、design D3/D5、tasks 4.2/4.3；[B 的依赖说明](https://github.com/ChesterNotChest/pandora-actions/pull/108#issuecomment-7316666756)。

本次五个文件都是测试，没有新增两份 openapi.json 的合同操作或正式生成方法。继续由 A 沿用既有导出/生成链路交付七个操作的 path、operationId、schema，以及六个 JSON 响应端点的生成方法/DTO，核对 DATE、PENDING、停用结果、分页/defaultContractId/asOfDate、multipart 和字段错误。附件仍为认证后的原始 PDF，B 继续使用共享 fetchBinary。

A 最新评论明确缺少可连 MySQL 的环境；在项目既有可用环境完成导出并向 B 提供提交和方法，再完成对接验收。不伪造生成物，不让 B 手写另一份规格。4.2/4.3 保持待办。

### 2. [P2] 新真实上传测试重复添加 Bearer 前缀，会先因认证失败而无法验收上传上限

定位：[EmployeeContractHttpUploadTest.upload](https://github.com/ChesterNotChest/pandora-actions/blob/e1ebacd1947306b921361b522bd282fd5275c16f/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpUploadTest.java#L71)，对照 [TestUsers.authorization](https://github.com/ChesterNotChest/pandora-actions/blob/e1ebacd1947306b921361b522bd282fd5275c16f/pandora_server/src/com/pandora/server/tests/shared/ModuleTestConfiguration.java#L260)。

authorization 返回并登记的是完整 `Bearer <uuid>` 字符串；upload 又调用 setBearerAuth(token)，实际发出 `Bearer Bearer <uuid>`，与测试身份登记值不同。合法 20 MiB 的成功断言会在认证阶段失败；超限只断任意 4xx，也可能把认证失败误记成体积校验成功。按“管理员专属受控附件 / 上传准入与提交前提”传递正确的完整 Authorization，验证合法上限返回成功凭据，超一字节返回对应文件大小错误，再在真实随机端口入口执行。

### 3. [P2] 下载内容断言尚未正确消费异步响应，且比较的是另一次生成的 PDF

定位：[EmployeeContractHttpTest.uploadAndCreate](https://github.com/ChesterNotChest/pandora-actions/blob/e1ebacd1947306b921361b522bd282fd5275c16f/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java#L98)。

控制器返回 StreamingResponseBody，本次测试 perform 后直接读取响应字节，没有等待异步完成并 asyncDispatch；随后又调用 pdf() 生成新文件作为预期，未保存本次实际上传的原字节。按“历史附件命名不依赖上传临时名称 / 历史下载命名与内容”，保留上传原字节，等待实际流完成后断言响应内容、规范名和所选合同绑定；补不同历史及中文编号输入，不通过去掉字节断言规避。

### 4. [P2] 新增用例仍有关键断言未落实，继续按既定 Scenario 整体验收

- `清理宽限与引用保护`：新增跨轮测试对 list 使用任意游标并顺序返回两页，即使每轮仍传 null 也会得到相同结果。断言第二轮实际使用上一轮 c2、单轮页数有界、末尾重置，并保留未知提交/已停用引用等既定保护输入。
- `并发新增和停用`：新停用/新增用例已按 receipt 分离对象，但原两个新增用例仍在共享的 anyString 桩上并发覆盖返回对象；两请求应各有独立附件事实，最终断言真正由期间互斥保证最多一个成功。停用先获锁的输入也需明确控制和断言，而非仅接受任意竞态结果。
- `劳动合同五职位矩阵`：新增循环只检查列表，继续补已有 Scenario 要求的上传、详情、创建、停用、下载、提醒与合同归属检查。
- 其余前轮已列的 BusinessDate 午夜、提醒批量查询次数/完整排除条件、未来默认合同及持久密钥跨实例闭环，按原 test-plan 的真实输入完成。新空 KEY 测试已有正文，需在可执行脚本的 Linux 环境验证。

保留已有修复和有效测试，先完成一轮业务验收并汇总失败，再集中修正；任务勾选与实际断言对齐。只补本分工已有业务场景，不新增 SPEC 文字检查器。

## 验证记录

- 实现方最新评论报告：test-compile 通过，状态/OSS/清理单元测试共 14 项通过；MySQL、HTTP、真实 multipart 和密钥脚本未执行。
- 本轮审查核对了源码和新断言，未重跑测试。测试结果来自实现方，认证及异步流问题由代码路径检出。
- 原有密钥初始化、头像式清理调度/跨轮游标、跨页夹具、幂等顺序等业务修复继续保留；本轮新增测试不改变前轮确认的业务实现。

## 2026-12-03 合入后统一补漏复核

按现有 A 规格复核实现与断言：七个操作已导出到两份一致的 OpenAPI；正式生成客户端已补齐。保留真实 PDF 字节及异步下载断言，五职位矩阵覆盖各合同入口；并发新增使用独立附件事实，停用先获锁、清理游标、未知提交及业务午夜用例已补入现有测试。

真实测试发现审计表 CHECK 未接纳 EMPLOYEE_CONTRACT，V60 单向迁移仅增加该目标类型并保留既有全部取值。随机端口上传改用既有 JDK HTTP 客户端模式，保留 20 MiB 成功及超一字节拒绝。清理直接判定继续抛出锁和数据库异常，调度轮次隔离失败并保留对象。

- 测试编译通过；清理、OSS、状态单元测试共 19 项通过；Linux 密钥初始化测试 5 项通过。
- MySQL、HTTP、真实 multipart、业务午夜及 A/B 真实接口联调待合入 dev 后由现有 Jenkins 执行；对应验收项保持待办，完成后归档。

## 2026-12-03 首轮 Jenkins 问题修复复核

真实 Jenkins `pandora-actions-dev #132` 检出 dev `30779547487e`；后端执行 2163 项，6 项失败、47 项错误，部署未执行。合同 HTTP、业务午夜和真实 20 MiB multipart 已通过；失败集中在旧权限/仓储清单、停用测试的事务观察时机，以及共享测试清理遗漏合同外键引用。

复核本轮修复：保留所有原权限格值并补齐 ectr，停用测试 flush 后检查首次时间和重复停用，测试员工删除前先清理合同引用；生产权限、事务和外键未调整。UserTableQuery 整体进入现有 UserRepository 源文件，忽略缩进后查询正文一致，四处调用类型同步，无独立旧类型残留。现有实体/仓储清单加入第 31 张表 employee_contract，未放宽检查。

- 干净测试编译通过，旧顶层 class 不存在，嵌套 class 存在；人员 SQLite 查询及 Spring 上下文测试 10 项通过，权限解析和既有仓储对应测试 7 项通过，部署暂存夹具测试 3 项通过。
- 新 MySQL 修复与完整回归继续由合入 dev 后的既有 Jenkins 验证；真实 A/B 联调和最终归档仍待完成。

## 2026-12-03 最终闭环（父独立实现审查：APPROVE）

父独立实现审查结论：APPROVE。原正式契约/生成客户端、multipart 认证、异步下载、并发与清理等意见已由 PR112、PR113、PR114 统一处理；PR114 仅修测试 fixture，生产代码无改动。真实 Jenkins `pandora-actions-dev #134` 在 commit `7fbe8b25e08e2726f7fb2963bead33c07381d9e3` 成功：前端 3633 通过，后端 2163 项 0 failures/0 errors/3 项既有条件 skip，Web、契约导出、生成客户端分析及骨架通过，真实 CD 部署成功且数据库为 V60。

DSH 通过已部署的 ECS 服务执行真实 A/B 联调，父独立核对用例及执行日志：登录→PDF 私有 OSS 上传→创建→同 receipt 返回同 id→新 receipt 重叠 409→分页/default/详情→原字节与规范名下载→0 天提醒→停用→重复 disabledAt 不变→提醒消失→历史 PDF 仍可读；employee=4、contract=1。A 并发测试另在同一真实 MySQL 连续两遍各 12/12 通过。800×900、2.0 字级实际生产 pane 截图父已核阅。原历史意见与验证记录保留。
