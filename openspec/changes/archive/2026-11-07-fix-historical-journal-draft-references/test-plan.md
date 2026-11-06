# Test Plan — fix-historical-journal-draft-references

本文件只记录 delta 场景到测试的映射，不记录运行结果；本 change 没有独立的 `verification.md`，历史实施记录只在 `tasks.md` 与代码中体现。

## 归档口径

- delta 的 MODIFIED 需求「近三天已有日志修改」已被 `2026-11-05-journal-edit-within-24h` 的「建后 24 小时编辑窗口」模型取代。主规格 `frontend--field-journal` 现行标题是「补写与当天编辑的跨日规则」「补写确认与建后编辑窗口」「月历首页与按日编辑分区」等，不再保留「近三天已有日志修改」。
- 因此归档应使用 `openspec archive fix-historical-journal-draft-references --skip-specs --yes`；不得把旧三日合同整块写回主规格。
- 本 change 仍有效的意图是：已有历史日志重开时保留未保存正文，但把引用固定为服务端基线，并在保存失败/刷新/跨日重试时继续使用该基线。以下只映射这三个场景，并明确标出直接测试缺口。

## frontend--field-journal

### Requirement: 近三天已有日志修改（已被 24 小时窗口需求取代）

#### Scenario: 历史正文修改

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写草稿按日期隔离，刷新及保存失败保留输入`
  - [X] `pandora_actions/test/field/journal/journal_editor_controller_test.dart::取消变更同时恢复正文与引用到最近读取的基线`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::保存失败保留正文与引用草稿，重新打开仍可继续`
- Assertion scope: 历史日期重开后正文草稿按日期隔离，刷新与保存失败保留输入；取消变更时正文与引用一起恢复到最近读取的基线，不误清另一业务日草稿；保存失败后重建页面，未保存正文与引用草稿仍在，改动的引用不会被旧服务端值覆盖。
- Coverage note: 现行规格已改用 24 小时窗口；这些用例断言的是正文/草稿与已保存引用的基线，不证明旧「近三天」窗口本身。`field_journal_page_test` 的重开用例是当天可编辑日志，不是只读历史日志。

#### Scenario: 历史日志恢复当天未保存的引用草稿

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_editor_controller_test.dart::跨日刷新：昨日 dirty 与今日本机草稿并存时不切日覆盖`
  - [ ] 待补测试：`journal_editor_controller_test.dart::重开只读历史日志时把草稿中的额外引用校正回服务端基线`
- Assertion scope: 现有用例断言跨日刷新保留昨日正文与引用草稿，取消变更后引用恢复为服务端基线 `t1`，同时不覆盖今日本机草稿。
- Coverage note: 直接缺口是**载入时**校正：代码 `journal_editor_controller.dart::_restoreHistoricalReferences` 在载入与提交前把只读历史日志的引用改回 `_baseline.references`，但没有具名测试构造「本机草稿含有基线之外的引用，重开后必须被校正」这一输入。现有映射只证明取消/刷新路径的基线恢复，不能冒充该场景已直接覆盖；`[ ]` 为真实待补，不是已通过。

#### Scenario: 补写编辑期间跨日

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_editor_controller_test.dart::跨日取消变更恢复当前编辑业务日基线，不误清另一业务日草稿`
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿`
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::历史已有日志只读，今天页跨日后不静默降级为补写`
- Assertion scope: 跨日后取消变更恢复当前编辑业务日基线，不误清另一业务日草稿；补写页跨日仍在窗口时只提交一次，跨出窗口不发写入并保留草稿；今天页跨日后拒绝保存且不静默转成历史补写。
- Coverage note: 上述用例直接断言正文/草稿与跨日拒绝；提交路径中「引用先校正到基线再写入」没有单独的引用断言，跨日提交的引用保持仍为部分覆盖。

## 归档结论

- 不修改 `openspec/specs/frontend--field-journal/spec.md`，不重加「近三天已有日志修改」。
- 该 change 的历史 delta 保留在原目录，供追溯当时的 PR #38 修复；现行行为以主规格的 24 小时窗口与基线/草稿规则为准。
