# Verification — align-home-dashboard-content

日期：2026-10-18

## 主代理增量验收

### dev 发布验收

代码版 `ccf48fe18cd243cca330a5787aa94930b8ace740` 已由 Jenkins 第 8 次成功构建并部署。前端 2016 项、后端 456 项测试全部通过，后端零跳过；契约重新导出及生成漂移、严格规格、基础设施、管理端 release 和资源预算门禁均通过。主代理核对线上提交、TLS、JS/引导/WASM/字体哈希、gzip、缓存重新验证、304、业务深链及健康 UP。

真实认证请求验证新 `upcoming-home`、旧 `/assigned/home` 和今天日志查询均返回当前管理员的正常空结果；无凭据的新接口返回 401。部门及部门成员真实读取成功。非空任务顺序、全部状态及日期边界由真实数据库 SQL 与回归验证，本轮未借用其他账号凭据或把夹具称作生产非空端到端验收。

v5 APK 已发布至 `https://10.126.59.25:20008/downloads/pandora-field-ui-layout-v5-20261018.apk`，67048569 字节，SHA-256 `aff073bc32df14259434ed5c7f571ba75885d857adad836e9a20794227909dd8`。上传与实际 HTTPS 下载哈希一致，273 个生产 Dart 文件构建前后无变化；旧 APK 保留。没有重启 Jenkins，没有变更 master 或部署拓扑。

本地证据：`dev-delivery/jenkins-8.log`、`deployment-verification.json`、`home-membership-live-verification.json`、`apk-v5-publication.json`。下文 owner 的待验收表述均为发布前阶段记录。

后端及契约已单独提交 `2f28b80`。主代理复核了控制器身份来源、东八区日期边界、权限集合和仓储查询：过滤及截止时间/id 排序先于数据库十条上限，旧 `/assigned/home` 不变。后端专项实际 57 项通过、零失败/错误/跳过，其中 SQLite 两项执行真实 SQL；全量 MySQL 验证仍由后续隔离 CI 门禁完成。

首次 HTTP 导出存在中文解码污染，已改为原始响应字节严格 UTF-8 解码后重新导出。主代理做结构核对，原有契约完全一致，只新增 `GET /api/tasks/assigned/upcoming-home`；随后清理生成缓存并实际执行 `scripts/generate-clients.sh`，两份快照一致，生成物只新增对应请求方法。生成客户端未手工修改。当前生成物下主代理再次执行首页真实适配器测试，2 项通过；证据为本地 `dev-delivery/home-client-generation-corrected.log` 与 `home-api-parent.log`。

首页最终实现已验收：107 项首页、27 项框架、2 项当前生成客户端适配测试通过；主代理复核了自然换行、全部状态无可见文字、紧凑顶部与圆形入口，以及「个人十大任务」标题和右上时间升序样例截图。全量规格 56 项严格验证通过。完整前端门禁、APK 和 dev 发布仍在进行；下方各 owner 的阶段记录保留为历史证据。

变更目录：`openspec/changes/align-home-dashboard-content`
状态：规划工件完成；管理端配置清退、相关 coverage 记录与 UI audit 已实现并验证；首页与后端实现由并行 owner 继续，未在本记录中冒充通过。
基线：`git HEAD 604e118`（主规格由其他 owner 直接写入，本 change 只读 main）。

## 1. OpenSpec 工件

| 工件 | 状态 | 说明 |
|---|---|---|
| `proposal.md` | 完成 | 说明原始截图是用户自己的首页展示逻辑、管理员手选公司任务是后续误引；列出六项变更与五个 modified capability |
| `specs/frontend--field-home/spec.md` | 完成 | 固定标题、四区密度、紧凑顶部、右上自动任务、右下今天日志、左下标题、状态/换行；旧管理端读取 Requirement 以 REMOVED + Reason/Migration 退场 |
| `specs/frontend--admin-task/spec.md` | 完成 | MODIFIED 任务 CRUD 与“不再提供配置”；REMOVED 管理端设置公司十大任务（Reason/Migration） |
| `specs/backend--task-user/spec.md` | 完成 | 新增 upcoming-home 过滤/排序/上限/排除规则；在完整有效可见候选集上先过滤，再排序取 10，不足 10 返回实际条数且不补位；今天含已过去时刻；旧 `/assigned/home` 保持 |
| `specs/frontend--design-language/spec.md` | 完成 | 首页紧凑顶部与自然换行局部例外；原页眉 Requirement 增加首页例外 |
| `specs/standard--frontend-visual-style/spec.md` | 完成 | 首页内容面/细十字、紧凑圆形新建、body 区标题、任务状态无可见文字；原页眉/字体/任务着色 Requirement 增加首页例外 |
| `design.md` | 完成 | 服务端过滤/排序/limit、权限复用、首页版式、日志今天查询、管理端清退、兼容/风险/迁移 |
| `tasks.md` | 完成 | 仅勾选本代理实际完成项；首页/后端/联调/APK/dev 未勾选 |
| `verification.md` | 本文件 | 记录工件、测试、证据边界 |

`backend--journal` 不产生 delta：右下今天日志复用现有按创建人 + 日期区间查询，不新增后端能力。

## 2. Strict validate

命令：

```text
openspec validate align-home-dashboard-content --strict
```

结果：**valid；0 ERROR / 0 WARNING**。两条 INFO 来自并行写入的主规格：

- `frontend--design-language` 的 ADDED「首页紧凑顶部局部例外」已存在于当前 main；
- `frontend--field-home` 的 RENAMED 源「本人日志展示近十个自然日」已不存在：首页 owner 已把当前 main 的右下 Requirement 改为「右下展示今天的单条日志」这一近似但不同的标题。

原因：本 change 以 HEAD 为基线，首页/后端 owner 同时把部分新要求直接写入了 main，命名与 delta 不完全一致。当前 main 已出现等价但不同名的要求，例如 `frontend--field-home` 的「右上自动展示本人即将到期任务」「右下展示今天的单条日志」、`backend--task-user` 的「首页公司十大任务按东八区业务日与截止时间读取」；它们与 delta 的 ADDED/RENAMED 设计一致，但标题不同。本轮暂不归档；归档由主代理在 sync/archive 前按 main 现状调和（合并等价要求、统一命名并保留 HEAD 基线设计），不能为消除 INFO 回退设计。

## 3. 管理端公司十大任务配置清退

实现与证据详见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`。

摘要：

- 删除 3 个生产文件（配置模型、控制器、面板）与 1 个配置模型测试。
- `AdminTaskPage` 移除分区枚举/chip/配置控制器/`initialSection`；任务 CRUD/筛选/状态/权限/审核/终止/删除保留。
- Repository/适配器移除候选、配置读取、配置保存；移除 `TaskCandidateQuery` 与配置权限方法。
- 导航说明、删除确认、详情提示移除配置文案。
- 新增负向回归：任务页没有配置入口，任务管理仍可用。

| 命令 | 结果 |
|---|---|
| `flutter test test/admin/task test/api_admin/task test/admin/shell/admin_nav_test.dart` | **109 passed** |
| `flutter test test/admin/task/admin_task_page_test.dart` | **14 passed**（含新增负向回归） |
| `flutter analyze`（task/shell/相关 test/api_admin/UI audit 文件） | **No issues found** |
| `dart format --output=none --set-exit-if-changed`（15 个改动文件） | **0 changed** |
| `flutter test test/admin/ui_audit/web_final_audit_render_test.dart` | **36 passed**（含任务页/深色任务页、工具栏边距与 1024/1366 两档字号渲染） |

没有为通过测试删除普通 CRUD 测试。未改公司十大目标编辑、个人十大任务编辑、任务 CRUD、后端配置/数据表或 generated 客户端。

## 4. 首页与后端（并行 owner，未在本记录中验收）

- 首页实现由其 owner 继续；测试数量以最终实际运行日志为准，本代理未重复运行、不把某个中间数字当作本 change 全部验证。
- 后端工作区已出现 `GET /api/tasks/assigned/upcoming-home`、`TaskUserService.upcomingHome`、按截止时间/id 排序的两条仓储查询，与本 change 的 `backend--task-user` delta 口径一致；后端测试/真实 MySQL/联调由后端 owner 执行，本记录不勾选。
- 首页右上/右下接线、生成客户端与真实 API 联调尚未由本代理验收；对应 tasks 2.x、3.x、4.x 保持未勾选。
- 本轮代理边界：未执行 APK、dev/生产部署、Jenkins、DB 写入、git commit/push。真实联调、APK 与 dev 验收属于整体交付目标，由主代理/对应 owner 在授权流程中回填。

## 5. 剩余风险与边界

1. **并行主规格**：ADDED 与当前 main 同名 / RENAMED 源已被 main 改名，且 main 已写入若干等价但不同名的要求；archive 会拒绝或重复。本轮暂不归档，待主代理合并等价要求并统一命名，归档由主代理决定。
2. **UI audit**：组织测试替身补齐接口后已跑通本范围渲染测试；任务页状态筛选在 1366 宽屏属于工具栏内部，断言已按“新建任务为第一个控件、筛选不越工作区左右缘”校正，未放宽布局要求。
3. **生成客户端**：新端点需要契约重生成与适配器接线；本轮代理未手写 generated 文件，真实联调后置。
4. **今天边界**：后端需以 `BusinessDate`（Asia/Shanghai）的今天 00:00 为下界；今天已经过去的时刻仍保留，昨天 23:59 排除。测试应由后端 owner 覆盖今天 00:00 / 今天 23:59 / 昨天 23:59。
5. **正常未写与失败**：首页右下必须保持 `empty`（友善提醒 + 写日志入口、无重试）与 `failed`（失败 + 重试）分离；真实 UI 测试由首页 owner 补证。
