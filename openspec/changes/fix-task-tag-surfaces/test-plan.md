# 场景映射

| Scenario | Test/check | Assertion scope |
|---|---|---|
| 保留真实名称、效果图沿用真实任务集合 | `calendar_visual_fixture_contract_test.dart`；`calendar_visual_test.dart` 的日视图完整层级测试 | 日历视觉数据仅含进行中、待关闭、已关闭；状态标签与名称分离，不展示待审核、已驳回 |
| 关闭审核期间仍可见 | `calendar_api_test.dart` 的本人/人员详情 1/7/31 天六项待关闭用例 | 请求包含三个允许状态与相应有效关联筛选；待关闭响应保留真实状态 |
| 带标签日卡整卡着色、无标签日卡保持中性回退、紧凑日卡整卡着色 | `task_tag_surfaces_test.dart` | 完整与紧凑日卡最外层 `PaperCard.color` 等于共享 `tagTint`，含无标签回退 |
| 溢出列表行整行着色、溢出列表行无标签回退 | `task_tag_surfaces_test.dart` | 人员详情月 `+n` 列表最外层 `ListTile.tileColor`，含无标签回退 |
| 个人十大候选整行着色 | `task_tag_surfaces_test.dart`；`personal_top_tasks_visual_test.dart` | 候选最外层 `PaperCard.color`，含无标签回退；不靠窄条或 chip 满足断言 |

周重叠浮窗的全量名单与整行着色映射见 `refine-week-three-lane-overlap/test-plan.md`。
