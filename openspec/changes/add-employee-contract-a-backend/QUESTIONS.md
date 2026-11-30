# QUESTIONS

问题编号：`分支名-序号`。本文件记录 `add-employee-contract-a-backend` 实施中的决策性两难。

## feat/contract-a-backend-1

**签名密钥未配置时的启动行为。**

规格要求 `EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY` 由部署注入且至少 32 字节，但未说明缺失时是否阻断启动。我的处理：密钥为空时不阻断启动，上传端点明确返回内部错误；密钥非空但不足 32 字节时启动失败。这样本地/CI 的 `@SpringBootTest` 不必为了合同模块注入假密钥，同时生产缺失时也不会静默签发弱凭据。若要求「缺失即启动失败」，改一行 `@PostConstruct` 即可。

## feat/contract-a-backend-2

**孤儿清理的触发方式。**

设计只描述 CleanupService 的扫描语义（有界分页、24 小时宽限、用户锁后复核），没有指定调度器。当前实现提供 `cleanupOnce(limit)`，不加 `@Scheduled`：避免在未配置 OSS 的 profile 里定时打外部存储，也避免引入新的调度配置。需要定时触发时由部署侧 cron/运维调用，或后续加配置开关。

## feat/contract-a-backend-3

**PDFBox 版本。**

规格要求「稳定 3 系」并锁定版本。我选了 `3.0.3`（当前 3.x 线稳定版）。若团队要求固定到某个已审计的小版本，改 `pom.xml` 一处即可。

## feat/contract-a-backend-4

**OpenAPI 快照与 Dart 客户端尚未导出。**

`check_contract.py --refresh` 需要可连接的 MySQL 启动 jar 导出 `/v3/api-docs`；本机没有测试数据库，我没有手工改两份快照（手工改会与运行时导出漂移，CI 的 contract 比对会失败）。已在 `tasks.md` 4.2 保持未勾选；有数据库的环境执行：

```bash
python scripts/ci/check_contract.py --refresh
```

## feat/contract-a-backend-5

**并发与真实 OSS 集成测试未执行。**

`EmployeeContractMysqlTest`、`EmployeeContractHttpTest`、`EmployeeContractOssTest` 需要 `PANDORA_MYSQL_TEST=true` 与可用的 OSS 测试替身；本机没有 MySQL，只运行了纯函数 `EmployeeContractStatusTest`（4 个用例通过）。并发新增/停用与真实 PDF 读写留待 CI 或具备数据库的环境验证，test-plan 对应项保持未勾选。
