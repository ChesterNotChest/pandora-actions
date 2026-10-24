# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 实现决策 | 1 |
| 合计 | 1 |

feat-better-for-eyes-1/2/3见[任务表格问题归档](openspec/questions/archive/2026-10-24-better-for-eyes.md)；-4/5见[评论删除范围确认](openspec/questions/archive/2026-10-24-comment-deletion.md)。

## feat-better-for-eyes-6：历史已经删除的评论如何保留（实现决策）
- 两难：直接移除旧 disabled 列会重新显示过去已删除内容；删除这些历史行又会破坏数据保全，均不应擅自执行。
- 当前决定：保留旧列为不可写的历史过滤标记，实体以私有 legacyDisabled 映射且 updatable=false，并标记不可变；删除所有设置、停用、删除和恢复方法，仅在读取时排除旧记录。
- 新评论不具备逻辑删除能力；不恢复或清理历史数据，不提供兼容删除回退。此决策不阻塞实现。
