# 通知中心实现界面审阅

最新改版：[通知收件箱排布、相对时间、筛选栏与红点审阅（18 张新截图）](NOTIFICATION_INBOX_UI_REVIEW.md)。以下保留首版与扩展交付时的历史截图。

更新：2026-11-03。本文覆盖首版六类任务事件及本轮新增四类查看型事件，供页面审阅。

**所有图片均为实际 Flutter Web 页面截图**：使用现有生产组件、导航与生成 API 客户端，在本地预览中注入样例 HTTP 数据；人物、任务、日志和通知数量为样例，不是生产记录。画布为 390×844 逻辑像素，截图为 780×1688；浅色、深色均重新截图。

本轮先补充 OpenSpec，再实现；**没有执行 Maven/Flutter 测试，也没有用测试脚本截图**。编译、构建、静态分析、规格校验与截图审阅不等于业务测试通过。数据库迁移、真实投递、组织撤权、并发处理和事务回滚仍待后续授权验证。未提交、推送或归档。

后续阶段：用户已于 2026-11-03 授权测试。上述“未测试”为截图交付时的历史状态；最新执行结果、修复及验证边界见 [通知测试报告](openspec/changes/add-task-notification-center/evidence/notification-tests-20261103.md)。截图仍为样例 HTTP 数据，不据此认定后端验证通过。

## 已实现事件与交互

| 事件 | 通知类别 | 接收规则 | 详情入口 |
| --- | --- | --- | --- |
| 任务发起审核请求 | 需处理 | 当前在职、可查看且有审核资格的全部人员 | 前往处理 |
| 任务发起关闭请求 | 需处理 | 当前在职、可查看且有关闭审核资格的全部人员 | 前往处理 |
| 任务审核通过 | 结果告知 | 当前有效可查看的创建者与关联人 | 查看任务 |
| 任务审核被驳回 | 结果告知 | 同上 | 查看任务 |
| 任务成功关闭 | 结果告知 | 同上 | 查看任务 |
| 关闭申请被驳回 | 结果告知 | 同上 | 查看任务 |
| 任务有新评论 | 查看型 | 创建者 + 有效关联人 + 本任务有效评论作者，去重并排除操作者 | 查看评论 |
| 日志有新评论 | 查看型 | 日志创建者 + 本日志有效评论作者，去重并排除操作者 | 查看评论 |
| 你被加入了任务 | 查看型 | 本次新增的有效关联人，包含初始关联，排除操作者 | 查看任务 |
| 任务内容已更新 | 查看型 | 创建者 + 保存后有效关联人，排除操作者 | 查看任务 |

新增四类收件人均须在职并具有目标当前查看权。新增关联按名单差异、内容变更按关键字段实际差异触发；重复名单、无变化保存和仅移除关联不产生对应新通知。

阅读只清除本人红点。查看型不变成“已处理”，不显示虚假处理记录；其他人完成审核也不替本人标读。评论跳转限定为对应 TASK/JOURNAL 目标，并定位原评论；失权后保留脱敏历史。评论不在当前页时，可通过“继续定位通知评论”继续读取下一页。

页面路径：`首页 → 通知列表 → 通知详情 → 任务详情或日志全文/评论区`。目标页返回原通知，再回列表原位置和首页；不增加第六个底部导航入口。

## 截图目录

1. [入口与通知列表](#screens-1)
2. [首版六类事件详情](#screens-2)
3. [新增四类查看型事件详情](#screens-3)
4. [任务与日志的实际目标页面](#screens-4)
5. [历史请求与失权占位](#screens-5)
6. [空态与失败反馈](#screens-6)

共 27 组界面，浅深主题各一张，共 54 张；点击图片可查看原图。

<a id="screens-1"></a>

## 1. 入口与通知列表

### 首页右上铃铛

右上固定显示未读徽标，超过 99 显示 99+；保留五个底部入口，今天日志区域不再为旧铃铛留空。

| 浅色 | 深色 |
| --- | --- |
| ![首页右上铃铛（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/01-home.png) | ![首页右上铃铛（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/01-home.png) |

### 首版请求与结果列表

大标题、下一行摘要和发生时间；第三条演示灰色已处理但仍有红点，已读结果通知不显示红点。

| 浅色 | 深色 |
| --- | --- |
| ![首版请求与结果列表（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/02-original-list.png) | ![首版请求与结果列表（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/02-original-list.png) |

### 新增查看型事件列表

任务评论、日志评论、新增关联和内容变更按时间混排，状态为查看通知；未读红点独立。

| 浅色 | 深色 |
| --- | --- |
| ![新增查看型事件列表（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/17-extended-list.png) | ![新增查看型事件列表（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/17-extended-list.png) |

<a id="screens-2"></a>

## 2. 首版六类事件详情

### 任务发起审核请求

当前开放且本人可处理时使用前往处理，进入原任务审核区。

| 浅色 | 深色 |
| --- | --- |
| ![任务发起审核请求（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/03-review-request.png) | ![任务发起审核请求（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/03-review-request.png) |

### 任务发起关闭请求

仍需进入任务详情完成关闭审批，不在通知详情直接审核。

| 浅色 | 深色 |
| --- | --- |
| ![任务发起关闭请求（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/04-close-request.png) | ![任务发起关闭请求（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/04-close-request.png) |

### 任务审核通过

展示处理记录与查看任务入口，无再次审核动作。

| 浅色 | 深色 |
| --- | --- |
| ![任务审核通过（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/05-review-approved.png) | ![任务审核通过（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/05-review-approved.png) |

### 任务审核被驳回

结果显示驳回及实际处理记录，阅读不改变任务状态。

| 浅色 | 深色 |
| --- | --- |
| ![任务审核被驳回（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/06-review-rejected.png) | ![任务审核被驳回（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/06-review-rejected.png) |

### 任务成功关闭

关闭结果告知，不是新的待处理申请。

| 浅色 | 深色 |
| --- | --- |
| ![任务成功关闭（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/07-task-closed.png) | ![任务成功关闭（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/07-task-closed.png) |

### 关闭申请被驳回

说明任务继续进行；原关闭请求统一结案。

| 浅色 | 深色 |
| --- | --- |
| ![关闭申请被驳回（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/08-close-rejected.png) | ![关闭申请被驳回（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/08-close-rejected.png) |

<a id="screens-3"></a>

## 3. 新增四类查看型事件详情

### 任务有新评论

只展示阅读状态与评论摘要，按钮是查看评论，不显示处理人或同意/驳回。

| 浅色 | 深色 |
| --- | --- |
| ![任务有新评论（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/09-task-comment.png) | ![任务有新评论（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/09-task-comment.png) |

### 日志有新评论

展示相关日志和评论摘要，进入日志全文的对应评论。

| 浅色 | 深色 |
| --- | --- |
| ![日志有新评论（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/10-journal-comment.png) | ![日志有新评论（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/10-journal-comment.png) |

### 你被加入了任务

仅本次新增关联者接收，使用查看任务入口，不要求确认或同意。

| 浅色 | 深色 |
| --- | --- |
| ![你被加入了任务（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/11-task-assigned.png) | ![你被加入了任务（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/11-task-assigned.png) |

### 任务内容已更新

告知最新安排；即使修改同时触发重审，此通知仍只是查看，审核依赖独立请求。

| 浅色 | 深色 |
| --- | --- |
| ![任务内容已更新（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/12-content-updated.png) | ![任务内容已更新（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/12-content-updated.png) |

<a id="screens-4"></a>

## 4. 任务与日志的实际目标页面

### 任务审核详情顶部

展示原通知上下文和当前任务；任务内容仍由既有详情实现呈现。

| 浅色 | 深色 |
| --- | --- |
| ![任务审核详情顶部（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/18-task-review.png) | ![任务审核详情顶部（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/18-task-review.png) |

### 审核任务的操作区

首版审核申请复用现有接受/驳回按钮，提交绑定原申请轮次。

| 浅色 | 深色 |
| --- | --- |
| ![审核任务的操作区（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/19-review-actions.png) | ![审核任务的操作区（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/19-review-actions.png) |

### 关闭申请的操作区

待关闭状态的现有审核操作区；不通过阅读通知自动关闭。

| 浅色 | 深色 |
| --- | --- |
| ![关闭申请的操作区（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/20-close-actions.png) | ![关闭申请的操作区（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/20-close-actions.png) |

### 任务评论定位

进入实际任务评论区，原评论标注通知对应评论；查看型来源不显示审核操作。原评论不在当前页时可继续定位。

| 浅色 | 深色 |
| --- | --- |
| ![任务评论定位（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/21-task-comment-target.png) | ![任务评论定位（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/21-task-comment-target.png) |

### 日志评论定位与只读正文

沿用已有正文、标签、评论区并突出原评论；通知来源不显示修改原文入口。仍有查看权时可按原规则发表评论。

| 浅色 | 深色 |
| --- | --- |
| ![日志评论定位与只读正文（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/22-journal-comment-target.png) | ![日志评论定位与只读正文（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/22-journal-comment-target.png) |

### 新增关联后的任务查看页

从新增关联通知进入当前任务，保留通知上下文和返回链。

| 浅色 | 深色 |
| --- | --- |
| ![新增关联后的任务查看页（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/23-assigned-task-target.png) | ![新增关联后的任务查看页（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/23-assigned-task-target.png) |

### 关键内容变更后的任务查看页

从内容变更通知查看最新任务，不把该通知用作审核令牌。

| 浅色 | 深色 |
| --- | --- |
| ![关键内容变更后的任务查看页（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/24-updated-task-target.png) | ![关键内容变更后的任务查看页（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/24-updated-task-target.png) |

<a id="screens-5"></a>

## 5. 历史请求与失权占位

### 已处理请求与实际处理人

请求统一结案，显示处理人、时间、结果；其他收件人的读态保持独立。

| 浅色 | 深色 |
| --- | --- |
| ![已处理请求与实际处理人（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/13-processed-request.png) | ![已处理请求与实际处理人（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/13-processed-request.png) |

### 任务失权后的历史通知

保留本人的通知与读态，以中性说明替换目标内容，禁用目标访问。

| 浅色 | 深色 |
| --- | --- |
| ![任务失权后的历史通知（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/14-masked-task.png) | ![任务失权后的历史通知（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/14-masked-task.png) |

### 日志失权后的历史通知

日志评论通知沿用当前日志权限，隐藏日志、评论摘要及目标标识。

| 浅色 | 深色 |
| --- | --- |
| ![日志失权后的历史通知（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/15-masked-journal.png) | ![日志失权后的历史通知（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/15-masked-journal.png) |

### 被替代的历史请求

展示已失效与原因，不用旧通知处理新的申请。

| 浅色 | 深色 |
| --- | --- |
| ![被替代的历史请求（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/16-expired-request.png) | ![被替代的历史请求（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/16-expired-request.png) |

<a id="screens-6"></a>

## 6. 空态与失败反馈

### 暂无通知

真实空集合使用暂无通知，不与读取失败混淆。

| 浅色 | 深色 |
| --- | --- |
| ![暂无通知（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/25-empty.png) | ![暂无通知（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/25-empty.png) |

### 通知列表读取失败

显示失败和重试，不伪装成没有通知或清零未读。

| 浅色 | 深色 |
| --- | --- |
| ![通知列表读取失败（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/26-list-error.png) | ![通知列表读取失败（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/26-list-error.png) |

### 详情成功但标读失败

内容仍可阅读，显示未读及重试标记已读，不假装标读成功。

| 浅色 | 深色 |
| --- | --- |
| ![详情成功但标读失败（浅色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/light/27-read-error.png) | ![详情成功但标读失败（深色）](openspec/changes/add-task-notification-center/evidence/review/notification-center/dark/27-read-error.png) |

## 规格与本轮检查

- [变更提案](openspec/changes/add-task-notification-center/proposal.md)、[设计与收件规则](openspec/changes/add-task-notification-center/design.md)、[通知规格](openspec/changes/add-task-notification-center/specs/backend--notification/spec.md)、[前端通知规格](openspec/changes/add-task-notification-center/specs/frontend--field-notification/spec.md)。
- 后端主源码编译通过；实际应用以隔离空库配置启动并导出 OpenAPI，未执行 Flyway 或业务数据验证。
- 客户端按仓库脚本重新生成，清理了导致旧枚举残留的生成缓存；生成产物已包含新增四类事件及 commentId。
- Flutter analyze 无问题；本地实际页面预览与员工端入口 Web 构建完成。没有运行测试。
- OpenSpec strict：70 passed，0 failed；差异检查无空白错误。上述结果不代表 MySQL 或远程 CI 通过。
- 本轮未新增额外业务事件；未改变评论不可删除、目标原文编辑权限、任务审核状态机和原六类事件的收件规则。

本地截图与预览源码位于 `docs/review/notification-center/`，不进入生产入口。页面审阅结果待用户反馈；正式测试和提交仍未进行。


## 合并 dev 后的完整测试

最新测试记录见 [notification-postmerge-full-20261103.md](openspec/changes/add-task-notification-center/evidence/notification-postmerge-full-20261103.md)。前端 2,890 项全部通过；后端完整 clean verify 1,067 项、0 失败/错误、1 项外部模型人工验收跳过。本文截图仍为样例 HTTP 数据，不能代替真实数据库测试证据。

提交阶段更新（2026-11-03）：用户已明确要求创建分支并提交 PR。最新全量测试见 [合并后验证报告](openspec/changes/add-task-notification-center/evidence/notification-postmerge-full-20261103.md)。上文未测试/未提交描述保留为截图交付阶段记录；未完组合验收仍保留于 OpenSpec，不据提交指令自动勾选。
