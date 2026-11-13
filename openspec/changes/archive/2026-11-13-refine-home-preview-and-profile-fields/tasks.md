# 任务

## 1. 后端派生字段与本人形状收敛

- [X] 1.1 `UserDtos.Detail` 增加 `employmentDays` 派生组件，`UserService.toDetail` 按 `created_at` 东八区自然日差实时计算（同日 0，不为负）。
- [X] 1.2 `SelfUpdateRequest` 移除生日字段，`UserService.updateSelf` 不再处理生日；管理端更新形状不变。
- [X] 1.3 更新/新增后端测试：派生值口径（同日 0、跨日差）、本人更新不改写生日、管理端生日仍可改。

## 2. 契约与客户端再生成

- [X] 2.1 本地隔离库（`pandora_ci`）运行 `check_contract.py --refresh`：重新导出 `pandora_server/openapi.json` 与客户端输入快照。
- [X] 2.2 重新生成 `pandora_actions/lib/core/api/generated`（本机以 ASCII 联接路径绕过非 ASCII 用户目录的 build_runner AOT 限制）。

## 3. 员工端「我的」页

- [X] 3.1 `ProfileUser` 消费 `employmentDays`；陈列区改为「职位」「在职天数」两行，身份卡保留头像与姓名。
- [X] 3.2 编辑表单移除生日控件与校验；`ProfileDraft`/`ProfileField` 收敛为电话、邮箱、MBTI；提交不再携带生日。
- [X] 3.3 更新「我的」页与资料编辑测试（陈列行、表单字段、提交形状）。

## 4. 首页摘要与事件纪展开页

- [X] 4.1 顶部两栏预览改为最多 3 条压缩行高（126 高不变），`+n` 改为准确未展示条数（总数-3），位置不与预览行重叠。
- [X] 4.2 事件纪展开页：目标条目标序号（1. 2. 3. …），超两行默认折叠并可「展开全文」/「收起」；任务条目不加序号。
- [X] 4.3 更新首页摘要几何、溢出计数与展开页编号/折叠测试。

## 5. 渲染验证与回归

- [X] 5.1 用 Flutter 渲染器对首页摘要、事件纪展开页、「我的」页截图（`outputs/review/`）。
- [X] 5.2 `dart format` + `dart analyze` + 全量 `flutter test`（3084 通过）；后端测试由 CI 复核。

## 6. 集成交付

- [X] 6.1 严格校验 OpenSpec 变更：CI `specs` 作业通过（增量改为 RENAMED+MODIFIED 并保留既有场景名）。
- [X] 6.2 按 `Llw222` 提交并创建 PR #67，全部 CI 作业通过。
