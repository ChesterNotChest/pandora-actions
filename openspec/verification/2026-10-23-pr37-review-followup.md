# PR #37 最新审阅意见修正

日期：2026-10-23（Asia/Shanghai）。对应 [最新评论](https://github.com/ChesterNotChest/pandora-actions/pull/37#issuecomment-6364701221)，基于已合并 dev `9d65249` 的本地 `03384b6` 后续工作区。下述为本地验证，不代表远程 CI 或部署结果。

## 修正范围

1. 保留用户确认的 36dp/h。正时长块的绘制和命中矩形在下一正时长块起点或日终处截止；最小高度不再覆盖下一块，不修改真实时间，不引入横向并排或虚假 `+n`。半小时块压缩垂直内边距以容纳一行名称，完整信息保留在语义与详情。零时长标记保留既有可聚焦语义。
2. `JournalScopeView.tags` 在授权、筛选与分页后由 `TagProjection.journals` 整页批量装配。前端直接使用摘要标签，一页只发一次列表请求；空标签为空数组，真实批量查询失败保留错误，不伪装成空标签。两份 OpenAPI 从运行中的服务导出，并经生成脚本更新客户端。
3. CI backend 的 MySQL 服务已有独立 `pandora_test` 数据库；现显式设置 `PANDORA_MYSQL_TEST=true`、连接及迁移测试库变量。远程执行效果需推送后的 CI 另行验证。
4. 更新日志标签窗口措辞、日历 36dp 活动 delta、07:00 精确定位与夹取用例、两份测试台账及当前 spec 哈希。历史运行记录仅代表相应历史版本。

## 本地最终验证

- Flutter 最终全量：2,493 项全部通过、零失败。
- 前端行覆盖率：89.67%。

- 后端：`mvn -Dspring.config.import= clean verify` 成功。821 项，0 失败、0 错误、1 跳过；唯一跳过项为 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`。
- MySQL：99 项全部通过、零跳过。其中 `AnnotationMysqlTest` 19 项、`JournalMysqlTest` 19 项、`LiteralKeywordMysqlTest` 4 项全部执行。
- 本地运行标识：`pr37-review`。使用 MySQL 9.3、`127.0.0.1:13317`、`pandora_test_pr37_review` 及独立迁移库，显式启用 `PANDORA_MYSQL_TEST=true`。未连接远程 dev 数据库；测试后已关闭实例。
- 后端行覆盖率 92.29%，分支覆盖率 78.26%。
- 日历全目录与日志 API 定向回归：263 项通过。
- Flutter 最终静态分析通过；Dart 格式检查 505 个文件，0 changed。
- OpenSpec 1.14.1 严格校验：59 项全部通过。
- CI 脚本测试：96 项，无失败，4 项平台条件跳过。

## 关键回归断言

- `adjacentHalfHourBlocks_doNotOverlapVisualOrHitRegions`：09:00–09:30 与 09:30–10:00 绘制边界不相交，无虚假聚合。
- `weekGrid_adjacentHalfHours_areVisibleAndIndependentlyClickable`：390×844 下两个块不覆盖，名称可见，分别点击打开对应任务。
- `weekGrid_initialScroll_defaultsTo0700_whenRangeIsSufficient` 与 `weekGrid_initialScroll_clampsWhenRangeIsInsufficient`：先分别确认可滚动范围足够/不足，再校验精确目标/最大合法偏移。
- `subordinateJournalTagsAreBatchedAndFailuresRemainVisible`：三条摘要只批量查询一次且只传该页 id；有/无标签正确；空页零查询；真实数据库错误仍抛出。
- `journal_api_test.dart` 下级列表回归：同页有/无标签，只发一次 HTTP 请求；真实列表失败继续沿用统一错误处理。

## 证据与边界

原始日志保存在本机 `outputs/pr37-review-backend-final.log`、`pr37-review-frontend-final.log`、`pr37-review-calendar-final.log`、`pr37-review-analyze-final.log`、`pr37-review-format-final.log`、`pr37-review-specs-final.log`、`pr37-review-infrastructure.log`、`pr37-review-contract-export.log` 与 `pr37-review-generate.log`。Surefire XML 在 `pandora_server/target/surefire-reports/`，覆盖率在 `target/site/jacoco/`。

首轮运行中，新建人员搜索夹具缺少真实用户记录，已补齐；旧测试对最小矩形覆盖和至少 28dp 的断言已改为真实时间边界与不覆盖断言，再执行最终回归。无权限规则变更、数据库迁移或部署；未验证顾言实际任务数据、移动端安装或真实外部模型调用。

本轮代码及 CI 补丁 SHA256（基于 `03384b6`，不含 OpenSpec 文档）：`6d71bca2eba9464e6b05c7adcd7d5bbcaf34447f949981f8a8b76555c0d0c036`。
