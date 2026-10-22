# frontend--field-journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的日志评论区与共享标签场景；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 已保存日志提供独立评论区 | 历史正文只读但可以评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖评论列表、发表与本人删除入口；**未**建立历史/首页来源 `JournalReadPage` 的页面集成断言，也未验证评论不重触发报告。 |
| 已保存日志提供独立评论区 | 当天日志尚未保存 | 未覆盖 | — | 代码仅在 `existingEntry.id` 存在时挂载评论区，没有“本地草稿无 id 时评论区不请求/不提交”的定向测试。 |
| 日志支持共享多标签且不写入原文 | 日志标记与引用不同 | 部分覆盖 | [annotation_api_test.dart](../../../pandora_actions/test/api_field/annotation_api_test.dart)::标签资格与顺序来自服务端，标记不调用日志或任务保存<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | API 测试覆盖 TASK 标记路径与“不调用日志/任务保存”；组件测试覆盖 JOURNAL 只读顺序。**未**在真实 `FieldJournalPage` 中验证日志标签写入不增加引用、不改正文、不触发报告。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`8baeda261f9adc4465a7886d45427ed2962c713d8aa745c7498717f9cca63635`。
- 本地定向命令包含 `test/field/journal/field_journal_page_test.dart`；同一命令共 296 项通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。该文件验证既有日记编辑/历史/返回行为，不包含上述新增评论区/标签区的页面断言。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：未运行全量 Flutter，未做真机键盘/读屏器/历史日志真实网络回放。
