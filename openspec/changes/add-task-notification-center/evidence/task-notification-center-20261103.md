# 任务通知中心：实现与截图待审记录

日期：2026-11-03。OpenSpec：`add-task-notification-center`，默认 `spec-driven`。当前为实施与截图审阅阶段；没有用户截图通过结论，不提交、不推送、不归档。

## 已编写内容

- V39 新增 `notification` / `notification_user`，唯一事件键和唯一收件关系，以及任务 `notification_revision` / `active_request_notification_id` 技术列。存量任务默认 revision=0、指针为空，不生成历史通知或改变业务状态。
- `TaskNotificationService` 的公共发布、请求开启/替代、共享结案、个人读态和脱敏读取。发布与任务写入在同一事务；所有请求写入沿用任务行锁，条件状态更新后重新取 managed task，避免批量更新清理持久化上下文后用旧实体覆盖新状态。
- 六种事件仅由创建/合法重提/实际重审/关闭申请及 review 的成功路径产生。请求按当前在职、可查看且有审核资格者投递；结果向当前有效可查看的创建者/关联人去重投递。
- `GET /api/notifications?page=0&size=20`、`GET /api/notifications/unread-count`、`GET /api/notifications/{id}`、`PUT /api/notifications/{id}/read`。本人关系决定列表及通知读写权限；GET 不标读。未读统计不排除已处理、失效和脱敏记录。标读条件更新仅写第一次时间。
- `POST /api/tasks/{taskId}/review` 可选正整数 `requestNotificationId`；通知来源先复核查看/处理权限，再检查当前开放轮次；普通入口保持兼容并共同结案。处理人 ID/显示名快照、时间、结果保存在请求事件，结果通知引用原请求。
- 首页所有主题顶部右侧 56×56 铃铛，零未读仍可打开；红色徽标大于 99 显示 99+，语义保留实际计数。去掉旧待审核探针的首页调用与日志格右下预留空间。
- `/notifications` → `/notifications/:notificationId` → `/task/:taskId?notificationId=:notificationId` 根覆盖层；保留原五个底部入口。列表多页返回时重新读取已加载页并恢复滚动位置，详情显式标读；会话更换拒收旧响应并禁止旧仓库发起新账号写入。
- 通知来源任务使用原请求上下文；旧轮次和结果通知不显示新一轮审核动作。冲突重读原通知处理人；失权清理通知来源的旧任务内容。无周期轮询。

## 已执行的检查及边界

| 检查 | 当前结论 |
| --- | --- |
| Maven 主源码编译 | 通过 |
| Maven `test-compile -DskipTests` | 通过；只编译测试源码，没有执行测试 |
| 实际 Spring Boot + Springdoc 契约导出 | 隔离内存 SQLite、关闭迁移、无业务数据，成功启动并导出；只验证应用装配和契约，不证明迁移/SQL 业务正确 |
| `scripts/generate-clients.sh` | 通过，使用仓库生成脚本和生成 DTO，没有手改客户端 |
| Flutter analyze | 无问题 |
| Flutter 截图渲染脚本 | 浅色/深色页面可渲染，真实页面/适配器/路由，传输层为 HTTP 样例；不是正式业务测试通过结论 |
| OpenSpec strict | 见 `outputs/notification-openspec-validation.log` 的最终结果 |
| Git diff whitespace | 无错误 |

截图入口：仓库根 `outputs/notification-center-preview/index.html`，`light/`、`dark/` 各 7 张。脚本位于同目录 `capture_test.dart`，仅供本地截图，不进入生产应用。

## 测试阶段待执行

已新增但未执行：`TaskNotificationServiceTest`（投递/去重/重放/脱敏/关系授权/旧轮次）、`NotificationMysqlTest`（多人独立读态、共享处理、并发相反决定唯一胜出、收件写失败整体回滚）、前端通知 API 与 0/1/99/100/128 铃铛组件用例。已为五组原 SQLite 任务夹具补齐技术列，保留原行为覆盖。

截图审阅后仍须补齐/调整旧首页铃铛入口断言、通知列表/详情与导航/会话回归，执行全部获准的前后端检查。真实 MySQL 的迁移、索引计划、并发、回滚和真实组织撤权链路尚未运行；SQLite 启动或样例截图不能替代它们。所有包含业务验证条件的 OpenSpec 任务继续未勾选。

用户原有 `today-spec-verification-20261022.md` 删除、`WORK_HANDOFF.md`、`openspec/schemas/`、`outputs/` 和前端缓存均保留；未修改远端分支或 PR。


## 本轮四类查看型扩展

用户已确认评论相关人员、新增关联者及内容变更相关人员的接收规则，且明确先补规格再实施、不执行测试。新增 V40、四类枚举、commentId 及评论/关联/内容差异发布入口；前端扩展 TASK/JOURNAL 当前权限门、只读日志来源、评论定位与查看通知状态。根目录 `NOTIFICATION_UI_REVIEW.md` 为本轮完整界面审阅入口，包含首版与扩展的浅深色浏览器截图；本轮没有使用 Flutter test 渲染，也没有执行任何测试。

客户端生成曾跳过新契约，清理 build_runner 生成缓存后按原仓库脚本重新生成，实际产物含四类新枚举和 commentId。真实 MySQL 迁移、投递、权限、并发与回滚结论仍待后续测试，不因截图可渲染而勾选原含验证条件的任务。


## 后续已授权测试

用户已授权测试，当前结果与修复见 [notification-tests-20261103.md](notification-tests-20261103.md)。本文件此前的“不测试/尚未运行”描述为实施与截图阶段的历史记录，以后续测试报告为准；仍未提交或推送。
