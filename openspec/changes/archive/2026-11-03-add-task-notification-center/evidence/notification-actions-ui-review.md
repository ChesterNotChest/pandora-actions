# 通知左滑操作与紧凑布局审阅

实际 Flutter 页面，390×844 逻辑像素；样例 HTTP 数据用于展示，不是数据库验证。个人软删除、权限隔离及并发结果在后续正式测试中记录。

## 紧凑列表

| 浅色 | 深色 |
| --- | --- |
| [紧凑列表浅色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/light/actions-01-compact.png`） | [紧凑列表深色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/dark/actions-01-compact.png`） |

## 打开详情返回后已读

| 浅色 | 深色 |
| --- | --- |
| [打开详情返回后已读浅色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/light/actions-02-read.png`） | [打开详情返回后已读深色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/dark/actions-02-read.png`） |

## 向左滑动展开操作

| 浅色 | 深色 |
| --- | --- |
| [向左滑动展开操作浅色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/light/actions-03-left-swipe.png`） | [向左滑动展开操作深色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/dark/actions-03-left-swipe.png`） |

## 设为未读后红点恢复

| 浅色 | 深色 |
| --- | --- |
| [设为未读后红点恢复浅色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/light/actions-04-marked-unread.png`） | [设为未读后红点恢复深色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/dark/actions-04-marked-unread.png`） |

## 删除后本人列表隐藏

| 浅色 | 深色 |
| --- | --- |
| [删除后本人列表隐藏浅色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/light/actions-05-deleted.png`） | [删除后本人列表隐藏深色](notification-screenshots-20261103.tar)（包内：`review/notification-actions-20261103/dark/actions-05-deleted.png`） |

本轮按用户纠正：左滑在右侧展开按钮，底色与页面一致，按钮区和通知之间用细竖线分隔。以下截图已重新从实际页面获取，替换旧右滑样式。

追加样式已截图确认：设为未读和删除之间也有细竖线，与通知边界的线宽、颜色一致。

最新截图已移除通知条目第一行的事件分类文字，保留右侧时间、图标、红点、标题、摘要与状态。顶部通知类型筛选保留。

最新布局已收掉原分类文字空位：标题与时间同排，摘要与状态紧接下方；全部10张截图已更新。
