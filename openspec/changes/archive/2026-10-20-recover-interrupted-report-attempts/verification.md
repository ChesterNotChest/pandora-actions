# Verification

2026-10-20，在 `e582202` 后的独立产品验收工作树验证。没有调用外部模型、修改生产数据、部署或发送给外部机构。

## 定向回归

共 5 类、68 项测试通过，零失败、零错误、零跳过：

| 测试类 | 项数 | 证据 |
| --- | ---: | --- |
| ReportAttemptLogTest | 8 | 重建门面、过期恢复、未过期保留、旧 token 失效、配置非法/过短/过大拒绝、超时预算同步增长 |
| InsightServiceTest | 46 | 报告生成、读取、修订、受限重试与状态快照回归 |
| JournalServiceTest | 5 | 日志独立提交、异步生成边界回归 |
| ReportWriteMysqlTest | 8 | 真实 MySQL 原文 CAS、并发 claim、真实子 JVM 登记 IN_PROGRESS 后硬退出、重建实例读取与回收、并发回收与重试只有一个赢家 |
| ReportReadRecoveryMysqlTest | 1 | 真实 MySQL，连接池仅 1 条且获取超时 1 秒；本人当天有原文的真实报告读取恢复并允许重试，验证没有外层读事务占连接导致的饥饿 |

测试环境为现有临时 MySQL 8.4 容器的专用 `pandora_test_report_recovery` 库，与界面验收和其他测试库隔离；Java 17。只清理各测试独占的业务键。

测试报告位于本地 `pandora_server/target/surefire-reports/`，过程日志 `pandora_server/report-recovery-final.log`、`report-recovery-config.log`、`report-recovery-read.log`（均不作为产品源文件提交）。

## 规格与限制

- `openspec validate recover-interrupted-report-attempts --strict` 通过。
- `openspec validate backend--ai-report --type spec --strict` 通过。
- `git diff --check` 通过。
- 默认租约 7425 秒（约 2 小时 4 分钟），超过后在下一次读取/重试恢复；不是立即恢复，也不自动重发模型调用。
- 本次补丁定向测试通过不代表全部发布流水线、官方检测或市场准入通过。

## 本段工作的统一 goal 约束

在新分支上工作，完成工作后向 dev 提 PR，定期做 commit/push。当前分支为 `codex/product-acceptance`，基于合并 PR #21 后的 dev `e582202`；原工作区和未推送提交保留。

## 最终独立产品验收（2026-10-20）

结论：本轮软件修复在隔离环境的回归与管理端冒烟验收通过；当前线上部署环境仍有待整改项，因此不作“生产已通过”结论。本报告属于独立软件质量审查，不是官方认证或市场准入决定。

- 最终 `mvn clean verify -Dspring.config.import=`：758 项，0 失败、0 错误、0 跳过，真实 MySQL 8.4，Java 17，新建独立测试库 `pandora_test_acceptance_final`。
- 基础设施回归：87 项通过，1 项平台条件跳过；Git Bash 环境验证，没有用缺少 bash 的 WSL 结果冒充通过。
- 主规格及活动变更严格校验通过；本次已完成任务归档，历史未勾选清单不追改。
- 管理端 release Web 来自 Jenkins dev #20 的 e582202 构建；本轮前端运行逻辑未变，仅修正文档和测试注释。
- 本地 Dart SDK 编译原生异常导致重新构建未完成；没有把该尝试登记通过。改用已核实源码版本的 Jenkins 正式构建产物验收。
- 实际浏览器验证：登录；首页真实指标；人员空表单拦截及新建；组织部门新建及成员加入；任务名称201单元拦截、有效任务创建与关联人、详情及日期读取；目标创建、展示名单保存；系统信息及返回首页。未发现白屏、红屏、未捕获运行异常。
- 所有写入仅发生在本地隔离 UI 库 `pandora_ui_acceptance`，未修改生产业务数据。未调用真实外部模型，未执行 Android 真机验收。
- 最终代码 JAR 加入同一 release Web 后真实启动，健康状态 UP。两份契约与实际 `/v3/api-docs` 一致，未改接口路径/DTO，无需刷新生成客户端。

### 最终 JAR 的真实 HTTP 检查

以下12项均通过：健康UP、入口HTML、深链回落入口、JS gzip及MIME、解压字节一致、Vary协商头、条件GET 304、HEAD无正文、缺失静态资源404、POST 405、真实OpenAPI与快照一致、58份JAR静态文件与源目录逐字节一致。

JAR大小：112966458 字节；SHA-256：`7780a48059d255368731b29677a00574a76282291e6328e8e03154f5dc913415`。最终打包使用 `-DskipTests`，测试通过结论来自上文完整 verify，不来自这次打包。

初次打包因 Windows 正在运行同路径 JAR 导致文件锁失败；停止本任务本地进程后重包成功。后续从独立副本运行，避免锁定构建目录。本地 Docker 曾停止，恢复 Docker 和本任务 MySQL 后最终 JAR 启动及HTTP检查成功；没有重启Windows或操作其他项目容器。

### Jenkins与部署环境现状

- Jenkins服务正常。dev #20（e582202）失败于迁移测试试图创建未授权的随机schema；部署阶段跳过。本轮修复沿用既有专属迁移schema，三项迁移测试及最终758项完整回归通过，没有扩大CI账号权限或跳过测试。
- 学校dev当前仍是 #19 / 2f60707，健康UP；不能当作e582202或本轮补丁已部署。
- ECS仍为旧镜像pandora-server:30（7842fdd）。外部健康UP、管理端HTTP200，但容器探针unhealthy，约1906个ssl_client僵尸由PID1 Java未回收，最终无法再exec探针。
- 仓库Jenkinsfile的应用docker run已加 `--init` 并有基础设施守卫。现有ECS容器须按发布流程重建后才生效；本轮没有重建、部署或清理生产进程。
- 学校dev使用Jenkins内联流水线与独立deploy-release.sh，不会自动读取仓库Jenkinsfile的新启动参数；上线前必须单独同步并验证。

上线前仍须：让新PR的CI完成并获得必需审阅；确认dev专用部署脚本同步；重建相应运行容器后验证健康探针与进程数稳定；按发布范围完成真实模型和Android真机验收。本轮没有将这些待办伪装成通过。

### 浏览器证据

![最终JAR首页](evidence/final-home.png)

![任务创建及详情](evidence/task-detail.png)
