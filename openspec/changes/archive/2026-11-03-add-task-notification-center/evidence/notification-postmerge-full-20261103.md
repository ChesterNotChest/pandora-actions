# 通知中心合并后完整测试

日期：2026-11-03。基线为 `feat-modify-department-tree-display` 的 `ed10fee5` 加本地未提交实现；执行前已刷新远程引用，HEAD 与 origin/dev 差异为 0/0。用户明确要求补齐未完成测试。本报告取代合并前及合并后的定向测试结论，所有结果以本轮实际日志为准。

## 范围与隔离

- Flutter 全量测试，包含员工端、管理端、任务/日志、通知、认证会话和布局回归；最终运行采集 LCOV。
- 后端 Maven `clean verify`，启用 `PANDORA_MYSQL_TEST=true`，包含真实数据库迁移、组织权限、任务编辑重审、通知、并发与回滚，并重新打包、生成 JaCoCo。
- 本轮独立 MySQL 9.3 仅监听 `127.0.0.1:13327`。主测试库 `pandora_test_notification_postmerge_20261103`、迁移专用库 `pandora_test_notification_postmerge_migration_20261103`。没有在开发/生产库运行测试、迁移或清理；合并前测试库保留。测试及契约核对结束后已核验 datadir 并关闭本轮实例，保留测试数据和证据文件。
- OpenSpec strict、静态分析、格式、差异检查、覆盖率报告及实际服务契约核对。

## 本轮新增验证

| 文件 | 新增重点 |
| --- | --- |
| `NotificationApiMysqlTest.java` | 401/403/404、后来有权不补发、时间相同按 ID 稳定分页、GET 不标读、显式 PUT、多人并发标读、已处理/失权/目标不可用仍计未读、仅失处理权仍能查看 |
| `NotificationMigrationMysqlTest.java` | 从 V38 存量任务升级 V39/V40，任务业务字段不变、不回填通知；保留已有请求和个人已读时间；验证事件/收件唯一约束及目标类型约束 |
| `NotificationMysqlTest.java` | 合并后关联人/标签实际重审产生独立请求；新增关联仅通知新增者；重复添加不重审、不发内容变更事件 |
| `OrganizationAccessEndToEndMysqlTest.java` | 使用生产 UserFactsAdapter 和真实组织关系验证收件范围、同部门跨团队拒绝、直属员工范围、调队后的历史通知脱敏及新负责人不补发 |
| `home_review_entry_test.dart` | 真实生产路由中的首页→列表→详情→任务及逐级返回、已读/徽标刷新、未知目标类型、错目标深链拒绝、退出清除通知详情；仅 HTTP 为样例替身 |
| `notification_pages_test.dart` | 窄屏 2 倍字号、长文案、灰色已处理与未读红点并存；列表不标读 |

本轮没有修改生产业务代码。首轮发现并修复两处测试问题：新增返回链用例在返回动画结束前查询铃铛；既有关键词分页用例使用短拼音时匹配其他测试的全局数据。前者等待真实首页可见，后者使用独立时间窗口；没有减少原数量/权限断言，也没有跳过失败测试。

## 结果

最终完整运行已结束，以下是合并后的最新工作区结果，**不是把失败项定向复测拼成全量通过**。

| 检查 | 最终结果 | 根目录日志 |
| --- | --- | --- |
| Maven clean verify / 真实 MySQL | 1,067 项：1,066 通过、0 失败、0 错误、1 跳过；BUILD SUCCESS，重新打包成功 | `outputs/postmerge-backend-final-20261103.log` |
| Flutter 全量 + 覆盖率 | 2,890 项全部通过，退出码 0 | `outputs/postmerge-frontend-final-20261103.log` |
| 新增路由/通知界面先行复测 | 20 项全部通过 | `outputs/postmerge-new-frontend-retest-20261103.log` |
| 静态分析 | No issues found | `outputs/postmerge-analyze-final-20261103.log` |
| Dart 格式 | 616 个文件，0 变更，退出码 0 | `outputs/postmerge-format-final-20261103.log` |
| OpenSpec 全部 strict | 70 通过、0 失败 | `outputs/postmerge-specs-full-20261103.log` |
| 实际打包服务 OpenAPI | 在独立 `pandora_ci_notification_postmerge_20261103` 库启动本轮打包 JAR，从 /v3/api-docs 导出；与后端、前端两份当前契约均一致 | `outputs/postmerge-contract-check-20261103.log` |
| 客户端可再生成性 | 清理 build_runner 缓存，按仓库脚本重新生成；7 个 Dart 产物的文本哈希前后完全一致，无生成漂移 | `outputs/postmerge-client-generation-20261103.log`、`outputs/postmerge-client-reproducibility-20261103.json` |
| Git whitespace | git diff --check 通过 | `outputs/postmerge-diff-check-20261103.log` |

后端通知 API 5 项、迁移升级 1 项、通知 MySQL 集成 9 项及真实组织端到端 5 项全部通过。与首轮相比补充的所有 Java 测试都已进入最终 clean verify，不只是编译过。

首轮日志保留供追溯：`outputs/postmerge-backend-full-20261103.log` 为 1,059 项、1 个数据隔离断言失败；`outputs/postmerge-frontend-full-20261103.log` 为 2,889 项、1 个新增等待条件失败。上述问题修正后重新完整运行，最终结果以表格列出的 final 日志为准。

后端唯一跳过项为 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`，没有配置并显式启用外部真实模型人工验收。通知相关 MySQL 测试没有因此跳过。

### 覆盖率

| 范围 | 行 | 分支 |
| --- | --- | --- |
| 后端 main 类，JaCoCo | 5,546 / 6,003，92.39% | 2,389 / 3,028，78.90% |
| 前端 LCOV，按仓库脚本排除生成代码 | 26,199 / 29,498，88.82% | 本次未采集，不记为 0% 或 100% |

机器报告：`outputs/postmerge-backend-coverage-20261103.json`、`outputs/postmerge-frontend-coverage-20261103.json`。按仓库标准只记录真实覆盖率，不擅自增加合入阈值。

实际契约核对使用仓库 check_contract 的隔离环境、export 和 compare 函数，执行入口为 `outputs/postmerge_contract_check.py`。当前工作区包含未提交通知功能，未将“相对 HEAD 无差异”作为生成判断；改为记录本次重生成前后的当前产物哈希，避免把合法未提交改动误判为生成漂移。原始日志均位于根目录 outputs，不作为整目录提交内容。

## 验证边界

- 真实外部模型的人工验收由 `AI_REAL_MODEL_TEST` 和 `AI_ACCEPTANCE_*` 单独控制；未配置时按测试声明跳过，与通知链路的 MySQL 集成不同。
- Flutter 路由/组件测试使用受控 HTTP；不将它们称为生产浏览器连接真实后端的完整端到端验收。
- 覆盖率只记录执行范围，不等同于所有业务场景验收。MySQL 9.3 本地结果不等同于生产数据库版本或远程 CI 通过。
- 没有提交、推送、同步正式规格或归档；不替用户作截图审核通过结论。原用户删除、未跟踪资料、缓存与合并前 stash 备份均保留。
