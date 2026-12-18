# Proposal

## Why

变更目录内的 `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 已整理出身份认证与会话、资源权限、SQL 注入防护、文件上传与下载四类共 56 条安全测试用例，但目前只有方案表格，缺少可重复执行的自动化用例、隔离夹具和脱敏验收证据。需要以单个 Anvil Change 规划这些用例的落地与证据交付。

## What Changes

- 落地 `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 中的 56 条安全用例，覆盖 AUTH、ACL、SQL、FILE 四类边界，并新增逐用例可执行的自动化测试与只读 SQL 注入扫描入口。
- 新增 `security/` 运行与报告资产，统一记录测试版本、隔离 MySQL 测试库、测试配置、执行命令、通过/失败/跳过/阻塞结果与脱敏证据路径。
- 优先复用现有 JUnit、MockMvc、MySQL/Flyway 和测试存储夹具；仅补充安全场景需要的合成代码/夹具，不改变生产接口、权限行为或部署配置。
- 保持 `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 为用例定义来源，执行结果和证据整理到独立安全测试报告，不将真实口令、令牌、敏感正文或未脱敏日志写入仓库。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。本 Change 仅规划安全测试资产、运行脚本和验收证据，不修改系统行为规格，采用 `skip_specs`。

## Impact

范围限于 `pandora_server/src/com/pandora/server/tests/SecurityTest/`、`security/` 下的测试/运行/报告资产及必要的测试夹具配置。使用本机隔离测试数据库、合成账号、客户、任务、通知和文件；不连接生产或共享环境，不修改线上配置和主规格。
