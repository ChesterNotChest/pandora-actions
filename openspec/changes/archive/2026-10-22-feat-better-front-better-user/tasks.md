## 1. 月视图 `+n`

- [x] 1.1 `MonthWeekBands` 由 `hiddenHintDays` 改为 `hiddenCounts`，按天累加未画出的条数
- [x] 1.2 `MonthDayCell` 在第 4 行渲染 `+n`，语义标注带条数
- [x] 1.3 更新 `hiddenHint` 相关键与三处测试断言（页面测试、视觉测试、密度测试）
- [x] 1.4 `flutter test test/field/calendar` 通过

## 2. 首页撤销新建入口

- [x] 2.1 删除 `_HomeCreateButton` 与 `createTaskVisualKey`；顶部动作尺寸常量保留给铃铛复用
- [x] 2.2 保留 24px `topAction` 留白，四区起点不变
- [x] 2.3 更新首页测试、页眉审计、跟进视觉测试
- [x] 2.4 `flutter test test/field/home test/core/ui` 通过

## 3. 个人十大任务入口迁移

- [x] 3.1 视图页眉新增「个人十大任务」入口：切到日志栏并改面，不换路由
- [x] 3.2 日志页眉移除「个人十大任务」切换，只保留当天日期与「查看下级日志」
- [x] 3.3 十大任务面根保留「切换到日志」回落动作；回落只改面、不换路由
- [x] 3.4 补真实路由回归：编辑名单/顺序 -> 日志 -> 返回，以及跨底部栏、详情返回草稿仍在
- [x] 3.5 回归 `test/field/followup/field_header_followup_visual_test.dart` 与导航集成测试

## 4. 用户表字段（后端）

- [x] 4.1 新增 `V30__user_profile_fields.sql`：加 `id_card`/`email`/`birthday`，删 `age`
- [x] 4.2 `User`、`UserDtos`（创建/管理端/自助/摘要/详情）、`UserListRow`、两条 JPQL 投影同步
- [x] 4.3 身份证 18 位、邮箱形状、生日区间校验
- [x] 4.4 姓名与身份证号仅管理员可改：自助形状移除两字段，`update` 加显式拦截
- [x] 4.5 画像上下文年龄改为按生日推算，删除 `StrictAgeDeserializer` 与年龄专用测试
- [x] 4.6 `mvnw test -Dtest=UserServiceTest,UserControllerTest,InsightServiceTest` 109 项通过
- [x] 4.9 身份证号一号一人：`V31` 唯一索引 + 服务层查重（`STATE_CONFLICT`）
- [x] 4.7 重新导出 `pandora_server/openapi.json` 并提交
- [x] 4.8 用新契约重跑 `build_runner` 生成 `openapi.swagger.dart`

## 5. 人员管理界面（前端）

- [x] 5.1 `personnel_models.dart`：`Personnel.age`/`PersonnelDraft.age` 换成 `idCard`/`email`/`birthday`，`PersonnelField` 同步
- [x] 5.2 `personnel_validation.dart`：身份证 18 位（末位 X）、邮箱形状、生日不晚于今天
- [x] 5.3 `personnel_form_dialog.dart`：三字段输入控件，生日用日期选择（新增 `PaperOptionalDateField`）
- [x] 5.4 `personnel_form_controller.dart`：提交体改发 `idCard`/`email`/`birthday`
- [x] 5.5 `personnel_list_view.dart`、`personnel_detail_dialog.dart`：去掉年龄展示，详情加三个新字段
- [x] 5.6 非管理员：姓名与身份证号只读呈现，不提供编辑控件（`canEditIdentity` 由职位派生，非「能否进页」）
- [x] 5.7 `backend_personnel_repository.dart`：JSON 映射改新字段（摘要不含身份证号/邮箱/生日）
- [x] 5.8 补测试并通过 `flutter test test/admin/personnel test/api_admin/personnel`（161 项）
- [x] 5.9 「我的」编辑页同步：邮箱/生日可写，姓名与身份证号只读（自助形状已无这两个字段）

## 6. 台账与归档

- [x] 6.1 在 `QUESTIONS.md` 按 `feat-better-front-better-user-<序号>` 登记歧义（本轮无新增歧义：只读呈现与生日不可清除已按 `-4`/`-5` 的答复落地，取舍写进 `design.md` 决策七至九）
- [x] 6.2 `openspec validate` 通过
- [x] 6.3 归档到 `openspec/changes/archive/2026-10-22-feat-better-front-better-user/`
