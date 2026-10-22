# frontend--field-profile 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的创始人标签管理入口；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 创始人的标签管理入口 | 创始人管理标签 | 未覆盖 | — | `ProfileOverviewSection` 仅在 `isTagFounder(positionName)` 时渲染“标签管理”，但本轮未新增/运行 profile 入口测试；`tag_management_test.dart` 只验证进入管理页后的权限，不验证“我的”页入口可见性与返回上下文。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`8813e5da4bec321c57ec1aecb9654d430edcc95a0f0c95e261b3c50c396b4e20`。
- 本地未运行 `test/field/profile/field_profile_page_test.dart`；本轮定向的 296 项 Flutter 测试不包含本规格新增入口。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；不能据此把上述未覆盖场景改成已覆盖。
- 限制：入口可见性依赖会话职位名，未在真实登录/职位变更场景下验证。
