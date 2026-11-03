# 通知个人操作、PR #55 修复与验证（2026-11-03）

## 范围与阶段

基于本地 ec2e94db（已合并 dev 1a0a7915），增加右滑显示设为未读/删除、个人持久软删除及紧凑列表。先提供实际 Flutter 页面浅深 10 张截图，再读取远程失败日志、修复并运行测试。未提交、未推送、未归档；既有头像图片修改、文档删除及本地临时文件保留。

截图见 [页面审阅](notification-actions-ui-review.md)。截图为样例 HTTP 数据，不作为数据库授权/持久化验证。

## 远程失败及根因

远程 PR [#55](https://github.com/ChesterNotChest/pandora-actions/pull/55) 的 head 8803ba4e；[Regression 41601272646](https://github.com/ChesterNotChest/pandora-actions/actions/runs/41601272646)：frontend 失败，backend、contract、specs 成功，quality-gate 为依赖失败。pr-format 成功，refresh-client 按条件跳过，另一个旧格式运行取消。

1. entrypoints_test 的“业务页面不直接消费生成 client”发现 notifications/notification_repository.dart 直接依赖生成 enum，违反已有分层规则。
2. notification_api_repository_test 的旧请求参数精确断言仍为 page/size，但新实现增加 filter=ALL、category=ALL。

修复：领域端口保留纯模型/接口，HTTP、JSON 映射与生成 enum 放入 notifications/api/notification_api_repository.dart，FieldDataSources 组装；保留已有架构门禁并增加通知领域端口禁止传输依赖回归。更新默认完整参数断言，保留非默认交集筛选断言，不改成忽略额外参数。

这是接口迭代中分层和契约测试同步的共性问题，不是随机网络、数据库或 runner 波动。此前本轮改版只做静态检查，未跑正式测试，静态分析无法验证架构约束及请求语义。预防：每次增加接口参数或生成类型依赖，至少一并执行 entrypoints_test 和对应 api_field 测试；截图/分析通过不视为业务测试通过，提交前按批准流程完成全量测试。此次保持原门禁强度，不通过白名单或删除有效测试规避。

## 新行为与保护

- V41 给 notification_user 增加 deleted_at 和可见未读索引；数据库保留事件和关系，原联合唯一约束保留；没有恢复入口。
- 本人全部列表/筛选/count/未读排除已删除关系；详情/标读/设未读拒绝隐藏关系，删除幂等；其他收件人与任务状态不变。
- READ_COMMITTED 与条件更新防止迟到标读恢复删除；个人设未读清空本轮 read_at，重复设未读不重复计数。
- UI 右滑只展开按钮，显式点击才写入；失败保留条目，成功重载当前筛选/分页并通知徽标刷新；会话 API 校验沿用。

## 正式验证

| 检查 | 结果 |
| --- | --- |
| 前端定向回归 | 42 项全部通过，包含两项远程失败及新增右滑操作 |
| 前端完整 CI 检查 | 格式 617 文件 0 改动，analyze 无问题，2,899 项测试全部通过；line 88.86% |
| 后端 Java 17 clean verify | 1,071 项：1,070 通过，0 failures/errors，1 跳过；BUILD SUCCESS；line 92.42%，branch 78.92% |
| MySQL 通知 API | 9 项通过，含个人设未读/删除、首次删除时间幂等、401/403/404、筛选/count 排除隐藏关系、他人独立、迟到标读不恢复删除 |
| MySQL 迁移与业务通知 | 迁移 1 项、通知事务并发 9 项全部通过；V38→39→40→41 升级保留历史任务、已读状态与唯一键 |
| OpenSpec strict | 70 项通过 |
| 基础设施 | 111 项：104 通过，7 项平台/文件链接能力相关跳过（含 POSIX Bash preflight） |
| Android 官方插件注册 | 5 个原生插件全部存在 |
| 管理端 Web release 构建与资源预算 | 通过，42 原资源与15 gzip 变体完整，预算通过 |
| 页面预览 | 实际 Flutter Web release 构建成功；浅深10图，浏览器错误为空 |

后端唯一跳过为 ReportRevisionRealModelTest.correctsAttributionThroughRealModel，未配置真实外部模型；没有把跳过算通过。日志在 outputs/notification-actions-frontend-targeted.log、notification-actions-frontend-full.log、notification-actions-backend-j17.log、notification-actions-infrastructure.log、notification-actions-frontend-build.log；临时日志不入库。

正式后端使用 Java 17.0.19、MySQL 9.3、独立 13327 端口的 pandora_test_notification_actions_j17 与独立迁移库，不使用业务数据库。前端本机 Flutter 3.47.3 / Dart 3.13.3，远程 Flutter 3.47.5；本地结果不替代远程 CI。

运行问题记录：首次 Maven clean 被本轮契约导出的 Java 子进程持有 JAR 阻挡，核验精确命令/端口后停止本轮进程；随后默认 Java 24 的检查主动终止，切至已安装 Java 17 从干净测试库重跑，这些中途运行不计作最终通过。

远程 CI 仍对应旧的 8803ba4e；本轮未推送，不能以本地通过声称远程已变绿。原有未提交头像图片已从测试前备份按字节恢复，原文档删除及未跟踪内容保持。

最终契约检查：Java 17 clean verify 产物实际启动并导出，标准化 OpenAPI 与两份版本化契约完全一致，包括个人设未读与删除接口；最终数据库按实际 datadir 核验归属后关闭，数据保留。

## 左滑样式纠正

用户纠正方向：左滑展开右侧设为未读/删除，与页面相同底色，并在通知与按钮区之间增加细竖线。已同步规格、手势回归与全部10张浅深截图。纠正后运行定向42项全部通过、analyze无问题、Dart格式通过、实际Flutter Web release构建成功，浏览器错误为空，OpenSpec变更strict与diff检查通过。上文全量结果属于此次仅样式/方向修正之前，本次未重复后端全量；未提交或推送。

追加按钮中间竖线：仅UI分隔，格式/变更strict/diff检查及实际Web release构建通过，重新审阅浅深截图；未重复业务测试，既有全量结果时间边界不变。

移除分类文字：仅去掉通知行的分类标签，保留时间与顶部筛选。Dart格式、OpenSpec变更strict、diff检查及实际Web release构建通过；浅深10截图更新，浏览器无错误；本次未重复业务测试，先前全量结果不冒充此轮结果。未提交或推送。

收掉分类空行：标题和时间改为首行同排，摘要/状态随之上移；11项通知页面测试（含窄屏大字长标题）通过，格式/变更strict/diff检查和实际Web release构建通过，浅深10截图更新，浏览器无错误。本轮未重复后端/前端全量测试。未提交或推送。
