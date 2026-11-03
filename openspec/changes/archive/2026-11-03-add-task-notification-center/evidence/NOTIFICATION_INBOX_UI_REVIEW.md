# 通知收件箱改版审阅

最新完整审阅：[今晚通知主页、左滑、读态与处理状态（浅深24图）](notification-evening-overview-20261103.md)。


日期：2026-11-03。已采用用户确认的「全部 / 未读 / 待处理」与类型下拉（全部类型、审核与关闭、评论、任务变更），组合为交集。

已读机制原本已经存在：后端 notification_user.read_at 按收件人持久化，前端 readAt 为空显示红点。GET 列表/详情不写已读，详情加载成功后显式 PUT 标记；仅本人红点消失，不替他人标读。此次继续保留，红点移到类型图标右上以使标题对齐。

列表已改为分隔行、类型图标、小字类别/右侧距今时间、较大标题、下方简短摘要和状态。保留主题配色与原返回导航，没有添加重点/仓库等无业务功能。列表显示刚刚/几分钟/小时/天/月/年前；详情继续显示精确时间。

筛选由后端执行再分页，total/last 与条件同源；待处理复用当前审核/查看范围，只含当前有效且本人可处理的请求。首页全局未读数不随筛选变化。筛选切换清空旧页并隔离迟到响应，详情返回保持筛选。

以下 **18 张均为实际 Flutter Web 页面截图**，使用生产组件、路由和生成客户端。390×844 逻辑画布、780×1688 像素；HTTP 使用样例替身，人物/通知为样例，不是生产数据。样例接口按筛选参数响应，并模拟显式标读；不能据截图认定真实数据库筛选/已读测试已经通过。

## 检查阶段

- Java package（maven.test.skip=true）成功；实际打包应用启动并导出 OpenAPI，两份契约同步，客户端经清理生成缓存后按仓库脚本生成。
- Dart analyze 无问题；OpenSpec 全部 strict 70 项通过；差异检查通过；Flutter Web release 构建成功，截图浏览器无运行异常记录。
- 已补充组合分页、撤权、空交集、请求参数与相对时间边界的回归源码，**本轮未执行 Maven/Flutter 正式测试**；等待本次截图审阅后再进入正式测试，不自动提交或推送。
- 旧构建遇到 Windows 相对输出路径的 shader 写入问题，已改为绝对输出路径并构建成功；常用 CUA 通道无法连接，使用已有本地 Chrome 截图脚本，仅运行本地样例页面。

## 截图

### 全部通知：红点与已读混排

| 浅色 | 深色 |
| --- | --- |
| [全部通知：红点与已读混排浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/01-all.png`） | [全部通知：红点与已读混排深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/01-all.png`） |

### 未读

| 浅色 | 深色 |
| --- | --- |
| [未读浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/02-unread.png`） | [未读深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/02-unread.png`） |

### 待处理

| 浅色 | 深色 |
| --- | --- |
| [待处理浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/03-pending.png`） | [待处理深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/03-pending.png`） |

### 通知类型下拉

| 浅色 | 深色 |
| --- | --- |
| [通知类型下拉浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/04-types.png`） | [通知类型下拉深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/04-types.png`） |

### 全部评论

| 浅色 | 深色 |
| --- | --- |
| [全部评论浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/05-comments.png`） | [全部评论深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/05-comments.png`） |

### 未读与评论交集

| 浅色 | 深色 |
| --- | --- |
| [未读与评论交集浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/06-unread-comments.png`） | [未读与评论交集深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/06-unread-comments.png`） |

### 待处理与评论交集空态

| 浅色 | 深色 |
| --- | --- |
| [待处理与评论交集空态浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/07-no-pending-comments.png`） | [待处理与评论交集空态深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/07-no-pending-comments.png`） |

### 打开详情后已读与精确时间

| 浅色 | 深色 |
| --- | --- |
| [打开详情后已读与精确时间浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/08-read-detail.png`） | [打开详情后已读与精确时间深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/08-read-detail.png`） |

### 返回列表后仅该条红点消失

| 浅色 | 深色 |
| --- | --- |
| [返回列表后仅该条红点消失浅色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/light/09-return-read.png`） | [返回列表后仅该条红点消失深色](notification-screenshots-20261103.tar)（包内：`review/notification-inbox-20261103/dark/09-return-read.png`） |

## 提交阶段更新

用户于 2026-11-03 在收到本轮截图后明确要求直接上传原分支并更新 PR，授权提交当前界面及后端筛选。本轮仍未运行正式 Maven/Flutter 测试，上文等待审阅/不自动提交为截图交付时的阶段记录；不把此前提交的测试结果算作本次改版回归。

最新：[左滑操作与紧凑列表（10 张截图）](notification-actions-ui-review.md)。

最后一轮前端完整检查：[2026-11-03 验证报告](notification-final-frontend-checks-20261103.md)。
