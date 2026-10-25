## 实现
- [x] 1. 共享模型、范围端口与只读后端适配器。
- [x] 2. 多层浏览、搜索、返回及会话边界。
- [x] 3. 视图页眉接入、规格同步及未验证记录。
- [x] 4. 修复列表项 Material 点击反馈，清理静态分析提示，补测层级返回、范围去重、搜索竞态、分页及会话边界。

## 5. 正式入口与会话回归（delivered）

> 本组勾选表示入口测试已交付；执行交 GitHub Actions，不声称 CI 已通过。

- [x] 5.1 为视图月、周、日页眉补正式入口测试：点击“人员查找”打开同一 `PeopleLookupPage`，返回保留日期与视图，期间无人员维护/选择提交；已交付 `field_calendar_page_test.dart` 入口用例，覆盖 `frontend--field-calendar` / `视图页眉提供人员查找入口` / `从视图查找人员后返回`；执行交 GitHub Actions。
- [x] 5.2 为日志月历页眉唯一 person 入口补同 repository/`SessionController` 的接线断言，并覆盖页面打开期间退出/换账号立即关闭且不显示旧数据；已交付 `journal_calendar_page_test.dart` 入口用例，覆盖 `frontend--people-lookup` / `会话切换清理人员查找` / `换账号`（与 journal 变更 7.2 共用测试，不复制页面或数据端口）；执行交 GitHub Actions。
- [x] 5.3 未改 `openPeopleLookup`/共享页面必填 public API，未新增人员选择/管理回调；5.1–5.2 对应回归用例已交付；执行交 GitHub Actions，命令/历史结果/未覆盖项见 `../implementation-result.md`。
