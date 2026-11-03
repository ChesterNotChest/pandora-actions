# 今晚通知界面完整截图（2026-11-03）

实际 Flutter 页面，390×844 逻辑像素、2倍截图。使用本地样例 HTTP 响应；当前预览用户为林悦（id=7），另一处理人为陈晨（id=9）。这不是线上数据，也不替代真实 MySQL 持久化验证。

## 已读和已处理的含义

| 状态 | 红点 | 内容颜色 |
| --- | --- | --- |
| 待处理，当前用户未读 | 有 | 正常 |
| 待处理，当前用户已读 | 无 | 正常 |
| 已处理，当前用户未读 | 有 | 灰色 |
| 已处理，当前用户已读 | 无 | 灰色 |

“已处理·同意”表示该请求已由某位合法处理人同意，不表示当前用户一定是处理人。实际处理人查看详情。“自己处理”不自动改 read_at；从通知打开后处理通常已经标读，直接从任务入口处理或之后设为未读则仍可有红点。

实现核对：TaskNotificationService.resolve 写共享结果/实际处理人，不改 NotificationUser.readAt；read/markUnread 单独更新本人收件关系。前端 unread 只看 readAt，settled 只看请求处理状态。业务代码本轮未修改。

## 通知主页

标题与右侧时间同排，无分类文字空位，紧凑摘要与状态。

| 浅色 | 深色 |
| --- | --- |
| [通知主页浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-01-home.png`） | [通知主页深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-01-home.png`） |

## 打开通知后已读

第一条评论通知打开后无红点，其余未读状态独立。

| 浅色 | 深色 |
| --- | --- |
| [打开通知后已读浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-02-read.png`） | [打开通知后已读深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-02-read.png`） |

## 左滑操作区

同色底，通知与操作区、设未读与删除之间均有细竖线；滑动不直接删除。

| 浅色 | 深色 |
| --- | --- |
| [左滑操作区浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-03-left-swipe.png`） | [左滑操作区深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-03-left-swipe.png`） |

## 设为未读

第一条评论通知恢复红点。

| 浅色 | 深色 |
| --- | --- |
| [设为未读浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-04-set-unread.png`） | [设为未读深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-04-set-unread.png`） |

## 删除后本人列表

第一条任务评论通知消失，其他记录仍在。截图不是数据库持久化证明。

| 浅色 | 深色 |
| --- | --- |
| [删除后本人列表浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-05-deleted.png`） | [删除后本人列表深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-05-deleted.png`） |

## 未读筛选

只显示当前筛选的未读通知。

| 浅色 | 深色 |
| --- | --- |
| [未读筛选浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-06-unread-filter.png`） | [未读筛选深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-06-unread-filter.png`） |

## 待处理筛选

只显示仍可处理的请求；已读和未读仍独立。

| 浅色 | 深色 |
| --- | --- |
| [待处理筛选浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-07-pending-filter.png`） | [待处理筛选深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-07-pending-filter.png`） |

## 类型下拉

类型筛选保留，通知行不再重复分类文字。

| 浅色 | 深色 |
| --- | --- |
| [类型下拉浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-08-type-filter.png`） | [类型下拉深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-08-type-filter.png`） |

## 四种阅读与处理状态对照

依次含未读评论、待处理未读、待处理已读、已处理未读、已处理已读、已读日志评论。已读查看型通知不因已读而置灰。

| 浅色 | 深色 |
| --- | --- |
| [四种阅读与处理状态对照浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-09-status-comparison.png`） | [四种阅读与处理状态对照深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-09-status-comparison.png`） |

## 他人处理详情

陈晨处理，当前预览用户为林悦；打开后当前用户标已读。

| 浅色 | 深色 |
| --- | --- |
| [他人处理详情浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-10-other-processor.png`） | [他人处理详情深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-10-other-processor.png`） |

## 已处理请求打开后再返回

陈晨已处理的请求去掉红点，保持灰色与已处理·同意。

| 浅色 | 深色 |
| --- | --- |
| [已处理请求打开后再返回浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-11-processed-read.png`） | [已处理请求打开后再返回深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-11-processed-read.png`） |

## 本人处理详情

处理人为当前预览用户林悦，读态与处理人身份分别记录。

| 浅色 | 深色 |
| --- | --- |
| [本人处理详情浅色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/light/evening-12-self-processor.png`） | [本人处理详情深色](notification-screenshots-20261103.tar)（包内：`review/notification-evening-20261103/dark/evening-12-self-processor.png`） |

## 验证边界

本轮只核对实现并补全截图，预览 Web release 构建通过。之前正式测试与各次样式纠正结果见 [验证报告](notification-actions-validation-20261103.md)，不据截图宣称新一轮全量测试通过。没有提交、推送或修改生产业务代码。
