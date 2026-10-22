# frontend--field-journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录 PR #35 新增的下级日志入口/列表以及因此受影响的页眉场景；未列出的既有场景未在本轮重审。覆盖状态表示断言是否证明了场景，运行结果另见「最近验证」。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 上级查看下级日志列表 | 进入并查看下级日志 | 已覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::日志页页眉出现「查看下级日志」，点击进入下级列表<br>[journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::进入后才读取，按日期倒序显示姓名、职位与摘要<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要 | 页眉入口、列表渲染、真实 API 路径三层；未做真实后端 + 页面端到端。 |
| 上级查看下级日志列表 | 打开下级日志全文 | 部分覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::点条目进入只读全文 | 只断言导航目标；只读页无修改/保存由既有 `journal_read_page.dart` 约束与测试覆盖，但没有从下级列表实际入栈再返回的断言。 |
| 上级查看下级日志列表 | 没有下级或下级无日志 | 已覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::没有可查看的下级日志时是空态，不是错误 | 空集合显示空态而非失败；替身不补本人日志。 |
| 上级查看下级日志列表 | 返回保留草稿 | 未覆盖 | — | 没有从 `/journal/subordinates` 真实返回日志主页面并断言草稿、引用与滚动位置的用例。 |
| 上级查看下级日志列表 | 读取失败 | 已覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::读取失败可重试，重试后显示列表 | 首次失败呈现可重试失败态，重试后成功；空集合不被当作失败。 |
| 当天编辑与历史阅读分区 | 日期位于真实页眉且与切换并置 | 部分覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::日期只出现一次且实际位于页眉，正文只有一个输入区<br>[field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::日志面页眉增加「查看下级日志」，十大任务面不出现 | 断言入口存在、动作顺序与十大任务面隐藏；未断言入口命中区尺寸。 |
| 当天编辑与历史阅读分区 | 窄屏或字号放大 | 部分覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::360/420 宽、1.3 字号：页眉日期与切换不溢出且都在页眉内 | 页面现在同时渲染新入口，测试会捕获溢出异常；但没有单独断言新入口的 48 逻辑像素命中区与可见性。 |
| 当天编辑与历史阅读分区 | 日志面只显示日志 | 部分覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::页眉仍是共享 PageHeader，日期与固定切换动作并置，不放刷新入口<br>[field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::日志面页眉增加「查看下级日志」，十大任务面不出现 | 覆盖新入口与无刷新入口；未逐项断言正文不混入任务列表/历史摘要。 |
| 当天编辑与历史阅读分区 | 不新增底部顶层入口 | 未覆盖 | — | 没有对新增 `/journal/subordinates` 后底部导航仍为五个入口的直接断言。 |

## 最近验证

- 时间：2026-10-23 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`D6C4CB2B7E3D168B33102B3657797C65CC7A3CFC728EE1850F3D297CFFE0965D`。
- 命令与环境：`flutter test --no-pub test/field/journal/journal_subordinate_page_test.dart test/field/journal/field_journal_page_test.dart test/field/navigation/field_journal_face_header_test.dart test/api_field/journal_api_test.dart`；Windows，Dart/Flutter 测试 VM。
- 结果：本轮定向 7 个文件合计 114 通过、0 失败、0 跳过（见 `reports/view-frontend-baseline.log`）；其中上述用例均包含在运行内。
- 限制：未运行全量 Flutter；未启动真实后端做端到端；`返回保留草稿`与底部入口数量仍是缺口。
