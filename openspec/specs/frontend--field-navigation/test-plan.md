# frontend--field-navigation 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮新增：只映射入口迁移、两面关系与草稿保活涉及的 Scenario；底部导航等既有要求只列当前实际断言。覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 员工端底部导航 | 导航入口构成 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::顶层页面可达性（生产路由） 五个栏根逐个可达，且都是真实页面 | 五个栏根由底部导航逐个到达，均渲染真实页面。 |
| 日志入口的两个面与入口方向 | 从视图页眉进入十大任务面 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::从视图页眉进入另一面：切栏改面，不换路由销毁宿主<br>[field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::入口在视图页眉：从视图进入落在十大任务面，且不换路由 | 切到日志栏并改面；路由保持日志栏面根，日志宿主不被替换。 |
| 日志入口的两个面与入口方向 | 日志页眉不含该入口 | 已覆盖 | [field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::日志面根没有切换入口，十大任务面根只有一条回到日志的动作 | 日志页眉没有「切换到个人十大任务」，只有「查看下级日志」。 |
| 日志入口的两个面与入口方向 | 从十大任务面回到日志 | 已覆盖 | [field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::从十大任务面回到日志：只改面不换路由，两面宿主都保活<br>[field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::返回日志只改面，另一面在进入前不构建、进入后保活 | 回落只改面，路由不换；十大任务面仍 mounted，草稿不销毁。 |
| 日志入口的两个面与入口方向 | 动作有文字说明 | 已覆盖 | [field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::翻转控件有文字说明，指出切换后到达的面，且两面文案不同 | tooltip/语义说明切换后到达的面。 |
| 日志双面入口保持既有业务范围 | 两个面不出现全任务浏览、过滤或创建 | 已覆盖 | [field_journal_flip_test.dart](../../../pandora_actions/test/field/navigation/field_journal_flip_test.dart)::日志入口的两个面不出现全任务列表、全任务过滤或创建入口 | 两面仍只有各自页面内容；顶层入口仍五个。 |
| 未选中项不产生常驻加载态与无效请求 | 未选中项不加载、切回保活 | 部分覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::未访问过的栏不构建页面<br>::切走再切回，栏内页面仍是同一个 State（真保活）<br>[field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::返回日志只改面，另一面在进入前不构建、进入后保活 | 未访问栏/面不构建、切回 State 保留；未逐一断言所有页面不发请求。 |
| 日志入口的两个面与入口方向 | 编辑草稿跨切换、跨栏与详情返回 | 已覆盖 | [field_shell_integration_test.dart](../../../pandora_actions/test/field/navigation/field_shell_integration_test.dart)::十大任务编辑名单与顺序后切日志、跨栏、进详情返回，草稿都还在<br>::切到另一面再切回：未保存草稿仍在 | 真实生产路由：编辑名单/顺序 -> 日志 -> 返回、跨底部栏、详情 push/pop 后草稿仍在；未做设备实测。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`A4CFADA35473A0A70C1D1A61CACBF3F6A4FB3C964C3CDE496D16E7B5912FD677`。
- 命令与环境：`flutter test --no-pub test/field/navigation/field_journal_flip_test.dart`（10 通过）与 `... test/field/navigation/field_shell_integration_test.dart`（14 通过）；随后定向批次 `... test/field/navigation ...` 合计 744 通过。Windows 10，Flutter 3.47.5。
- 结果：0 失败、0 跳过；本能力相关断言均在上述运行内。
- 限制：未运行真实后端端到端，未做设备/浏览器实测。
