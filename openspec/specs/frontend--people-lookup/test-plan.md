# frontend--people-lookup 测试计划

本轮按用户要求暂不运行测试，以下均待验证，不表示已有具名断言覆盖。

| 场景 | 待验证内容 |
|---|---|
| 部门 → 团队 → 人员 | 真实部门归属，逐级返回保留关键词和位置 |
| 部门全部人员 | 未加入团队的部门成员仍可找到 |
| 其他人员 | 管理员、创始人及无有效部门人员；关系读取失败不能冒充无部门 |
| 多组织 | 同一人在不同归属中保留，同页按 id 去重 |
| 搜索与范围 | 当前层级姓名/账号字面搜索，allowedPersonIds 与来源权限交集 |
| 读取 | 按 last 分页、无接口时显式失败、失败重试、旧响应不覆盖 |
| 会话 | 退出、失效及换账号立即隐藏并关闭，缓存不跨账号复用 |
| 页眉 | 月周日均可进入；窄屏分行，返回原日期和视图 |

实现和限制见 `openspec/changes/shared-hierarchical-people-lookup/implementation.md`。

## 2026-10-25 自动化验证
层级返回、限定范围去重、只读人员、搜索竞态及错误重试：`test/shared/people_lookup_page_test.dart`；真实客户端请求/分页/缓存/无会话：`test/shared/people_lookup_api_repository_test.dart`。
