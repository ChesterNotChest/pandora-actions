# Tasks

- [x] 视图读取：`GET /api/tasks` 增加 `associatedOnly`，仓储谓词排除创建者并与权限/状态/关键词/日期 AND。
- [x] 视图前端：读取任务时固定给出 `status=IN_PROGRESS&status=CLOSED&associatedOnly=true`，更新仓储注释与契约测试。
- [x] 日志后端：新增 `GET /api/journals/subordinates` 与 `JournalScopeView`，按 `jrnl` 查看准则取下级、排除本人、默认最近十个业务日。
- [x] 日志前端：页眉增加「查看下级日志」动作与 `/journal/subordinates` 子视图（列表、空态、失败态、只读全文）。
- [x] 契约刷新：导出 `openapi.json` 两份快照并重新生成 Dart 客户端。
- [x] 月视图测试：补跨月、跨年、闰年 2 月、4 周月、跨天条与每日三条上限、相邻月份日期格点击用例，并登记 `test-plan.md`。
- [x] 验证：后端编译与相关测试、`flutter analyze` 与定向测试、`openspec validate --all --strict`。
- [x] 记录：`QUESTIONS.md` 登记仍未确认的口径，PR 描述按 NEW/FIX 条目撰写。
