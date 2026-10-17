# 范围收缩验收记录

实施日期：2026-10-17。基线 HEAD：`8fe911cfa7a4bbcea6a6c1e3badb1863305b39e1`，分支 `spec-hsxxV2.0`。实施范围为 `backend--goal`、`backend--journal`、`backend--role-permission`，依赖模块只保留调用边界。

## 文件范围核对

| 文件组 | 处理与核对 |
|---|---|
| GoalController、JournalController、GoalService、PermissionService | 改为通过 CurrentActorPort 获取可信 ID、UserFactsPort 获取当前角色事实；保留目标业务和权限判断 |
| JournalAccess、JournalReader、JournalRepository、JournalWriter、JournalService | 移除用户表关联及用户行锁；权限条件在数据库分页、计数、聚合之前执行；日志唯一约束与行锁处理并发；原文提交后调用报告接口 |
| ports/、adapters/ | 仅新增三个接口和三个明确失败的默认适配器，无生产用户、认证、报告成功模拟 |
| Auth/Report 控制器、用户/会话/密码/AI 报告实体仓储服务及专用 DTO | 按 design.md 清单撤回；保留 ReportView、ReportContent 仅为日志响应 DTO |
| 测试 | 改造 GoalMysqlTest、JournalMysqlTest、RolePermissionMysqlTest；新增 ModuleTestConfiguration、JournalReportBoundaryTest、UnavailableDependenciesTest；撤回完整认证、AI 报告业务测试 |
| 数据库迁移 | 删除未共享的 V3/V7；V4/V6 仅去掉 app_user 外键；V1/V2/V5 无差异，版本不重编号 |
| 管理端 | admin_app.dart、entrypoints_test.dart 与 HEAD^ 原文件字节一致；删除新增登录页和 session |
| 契约及生成客户端 | 正常导出 OpenAPI、使用生成脚本更新两个 JSON 和四个已跟踪 Dart 文件，无手工补丁；认证、报告端点均已移除 |
| 配置 | .env.example 仅修正已接通 AI 的说明；application.yml 未修改 |
| 原有工作 | QUESTIONS.md、两份已修改主规格、Journal.java 的实施前 SHA256 均一致；历史归档未修改；交接文件仅追加当前状态 |

除上述实现、其必要测试和派生产物外，没有增加其他模块业务。打包 JAR 已核对不含撤回的认证/报告实现及 V3/V7。HEAD、分支未改变，暂存区为空；没有 pull、merge、commit、push 或部署。

## 本次验证

- `mvn.cmd -B -o -f pandora_server/pom.xml verify`：46 项，0 失败、0 错误、0 跳过。最终日志：`outputs/restrict-scope/backend-final.log`，退出码记录：`backend-result.json`。
- 真实 MySQL 隔离新库 `pandora_scope_final_20261017_1115`（本地 13316）：V1/V2/V4/V5/V6 全部成功；只有 Flyway 历史及 goal、goal_home、goal_home_slot、journal、role_permission 表。日志唯一约束、目标内部外键与检查约束保留。证据：`outputs/restrict-scope/schema-audit.txt`。没有修改原有库或 Flyway 历史。
- 并发首次提交与删除后恢复各重复 5 次；同日同人保持同一 ID。历史日期拒绝，跨午夜首次插入/恢复回滚。角色变化、空可见集合、分页总数和绿墙统计均验证。
- Q81 验证报告调用时原文事务已结束且独立连接可读；502/422/409/500、异常及空结果均不回滚原文。默认 HTTP 502、外层失败、`saved=true`、`generation.report=null`；rewrite 保持原 ID。
- 默认认证接口对空 token、伪造 token 和客户端自报身份返回 401；用户事实未接入明确失败，无假用户。
- `python scripts/ci/check_contract.py --refresh` 导出成功。生成器缓存曾保留旧客户端，随后执行 `dart run build_runner clean` 和 `scripts/generate-clients.sh` 重新生成，已直接检索确认无认证/报告端点。
- `flutter analyze --no-pub` 无问题；`flutter test --no-pub --coverage` 6 项通过；`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn` 成功。未将构建产物部署到后端。退出码均为 0，见 `outputs/restrict-scope/frontend-results.json` 及对应日志。
- 再次运行 `scripts/generate-clients.sh` 后，所有生成文件 SHA256 一致。静态核对和保护基线均通过，见 `outputs/restrict-scope/audit.txt`。`git diff --check` 通过（只有 Git 行尾提示）。
- `openspec.cmd validate --all --strict`：49 项通过、0 失败，见 `outputs/restrict-scope/openspec-validate.log`。

首次并发测试暴露 Hibernate refresh 复用锁后快照不可见的问题，已改为脱离旧实体后再次锁定读取，并通过上述完整验证。首次离线 clean 缺少 Maven 插件依赖，联网补齐后构建成功。

## 接入限制

生产环境的 CurrentActorPort 默认拒绝认证（401），UserFactsPort 默认依赖不可用（500），JournalReportPort 默认生成失败（502）。因此当前验证证明三个目标模块的独立业务和依赖边界；完整登录、用户目录与报告生成尚未接入。测试替身仅存在于测试配置中。没有归档此变更，也没有部署。
