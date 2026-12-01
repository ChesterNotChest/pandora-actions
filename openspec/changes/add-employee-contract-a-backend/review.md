# 实现审查

## 审查记录

- PR：#108，`feat/contract-a-backend`。
- 本轮实现提交：`f36bdeee7412404325a7091b7064a91b0d1b41a9`。
- 依据：本分工全部两份增量 SPEC、proposal、design、tasks、test-plan，以及后端、迁移、部署和测试正文。清理接线按本轮要求沿用头像策略。
- 本轮只修改审查记录，实现和任务勾选由实现方修正。

## 结论

VERDICT: REQUEST_CHANGES

已修正同对象幂等判断顺序、multipart 容量、离职员工访问、完整 Key/用户复核、锁内附件复核与逐用户清理事务、宽限期约束。附件经后端中转并复用共享 `OssStorage`，仅管理员 mng，其余职位 stp。以下问题仍须按既有 SPEC 完成。

## 审查意见

### 1. [P1] 生产部署没有接入首次密钥初始化

定位：[Jenkinsfile](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/Jenkinsfile#L140)、[初始化脚本](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/deploy/ensure-employee-contract-signing-key.sh#L5)。

脚本只被 `deploy-dev.sh` 调用；生产 Jenkins 直接检查 `ai.env` 后构建、启动，没有分发或执行初始化脚本。首次未配置密钥的环境不会自动生成密钥，合同上传仍不可用。按照 `backend--employee-contract / 上传凭据密钥首次生成并持久复用`、design D4/D5 和任务 3.7，让现有部署入口共用初始化逻辑，完成持久化后再向实例注入同一配置；已有合法值原样保留。两个入口及行为验证完成后再勾选 3.7。

### 2. [P1] 空密钥配置会在每次部署时重新生成

定位：[读取首个值](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/deploy/ensure-employee-contract-signing-key.sh#L40)、[复制后追加](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/deploy/ensure-employee-contract-signing-key.sh#L79)。

已有 `EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY=` 空行时，脚本保留空行并追加新值；下次 `head -n1` 仍读空值，再次生成。并发调用经过 flock 后也会依次生成不同密钥，重新部署的生效值改变，原有效凭据验签失败。按上述密钥 Requirement 及两个 Scenario，原位处理空配置，保证再次或并发初始化读取首次保存的同一值，其他配置保留；补充空值初始化、再次部署及并发复用的行为断言。

### 3. [P2] 清理无触发方，跨轮扫描仍会饿死后续页

定位：[cleanupOnce](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/pandora_server/src/com/pandora/server/services/EmployeeContractCleanupService.java#L90)、[头像现有调度](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/pandora_server/src/com/pandora/server/services/AvatarCleanupService.java#L79)。

生产代码没有调用 `cleanupOnce`。即使周期调用，每轮局部 `cursor=null`，只扫描前 `5×limit` 条；这些全是已引用历史附件时，后页孤儿永久留存。按 design D4 及本轮要求，沿用头像的 Spring 定时调度、有界批次和跨轮内存游标，失败记录后下轮继续；保留用户锁、宽限期及全部引用（含停用合同）保护，不另建 cron、运维平台或游标表。覆盖多轮跨过已引用前页后回收后页孤儿，以及失败后的继续扫描。

### 4. [P2] 跨页默认合同测试仍在构造时违反期间互斥

定位：[defaultContractIsGlobal](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java#L180)。

先创建 2000–2099 的未停用合同，再创建 2010 年起的历史合同，后者在调用停用前就与前者冲突，首轮即 409，走不到分页断言。按 `全局默认合同与分页一致 / 默认合同不在历史第一页`，先合法创建并停用历史，再创建覆盖今天、排序落在后页的生效合同；真实执行并断言默认 id、分页内容和 total，保留期间互斥规则。

### 5. [P2] 分工 A 的契约导出尚未交付

定位：[tasks.md](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/openspec/changes/add-employee-contract-a-backend/tasks.md#L25)。

七个合同接口的 OpenAPI 和生成客户端尚未导出，4.2、4.3 仍未完成。按 proposal 分工及 design D5 完成真实接口导出、生成客户端和 A/B 对接，核对 DATE、分页/defaultContractId/asOfDate、字段错误、multipart 和二进制下载合同，沿用既有生成链路。

### 6. [P2] 已勾选事务与清理能力仍缺业务验收

定位：[任务 2.3、3.2、3.4](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/openspec/changes/add-employee-contract-a-backend/tasks.md#L12)、[EmployeeContractOssTest](https://github.com/ChesterNotChest/pandora-actions/blob/f36bdeee7412404325a7091b7064a91b0d1b41a9/pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java#L1)。

新增 HTTP/OSS 测试已覆盖部分上传、验签和权限路径；审计失败回滚、提交响应丢失后同主键重试/改字段冲突，以及宽限内外、停用引用、未知提交和删除失败的清理删除集合断言仍未落实。并发用例只覆盖两个新增，缺少任务 2.4 的停用与新增交错。按既有 test-plan 对应 Scenario 补齐真实事务及对象替身测试并执行，按实际完成情况调整勾选和映射，不新增 SPEC 文字检查器。

## 本轮验证

- `mvnw.cmd -B -ntp -o -Dtest=EmployeeContractStatusTest,EmployeeContractOssTest test`：8 项通过，0 失败。
- `python -m unittest scripts.ci.tests.test_employee_contract_signing_key`：3 项因本机缺少 bash/openssl/flock 完整组合而跳过。
- 当前 Docker Linux 引擎未运行，本轮未执行 MySQL HTTP/事务测试。跨页夹具冲突由实际创建顺序及互斥逻辑检出。

## QUESTIONS 清退

本分工 Q1–Q5 已删除，根 QUESTIONS 合计为 0。签名密钥已有自动生成并持久复用的确认规格；清理按头像现有调度实施；契约、接线和验证是既定任务。以上继续在任务及审查意见跟进，无需再列为用户决策 Q。
