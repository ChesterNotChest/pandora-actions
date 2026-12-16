# Tasks

## 1. 空态内容移除

- [x] 1.1 修改 `pandora_actions/lib/admin/features/customer_import/customer_import_page.dart`，删除未生成草稿时的 `Divider`、必需列标题、六列清单和「会员备注将用作客户名称。客户备注可在草稿中单独编辑。」说明块，保留页面标题、文件限制说明和「选择 Excel」按钮。验证：`git grep -n "必需列\\|会员备注将用作客户名称" -- pandora_actions/lib/admin/features/customer_import/customer_import_page.dart` 无结果，运行 `pandora_actions` 下的 `flutter test test/admin/customers/customer_import_test.dart test/admin/customers/customer_import_page_test.dart` 通过。
- [x] 1.2 在 `pandora_actions/test/admin/customers/customer_import_test.dart` 新增 `空态不展示必需列清单与备注映射提示`（断言标题/文件限制说明/选择按钮仍在，必需列标题、六列清单与备注说明缺席，选择缺会员备注文件仍显示错误且不生成草稿），并更新 `导入页首屏选择Excel并生成草稿` 断言不显示下单时间值和无关列名；运行上述两个测试文件。映射：`frontend--admin-customer-import` / `管理端客户 Excel 导入入口与必需列` / `空态不展示必需列清单与备注映射提示`；`frontend--admin-customer-import` / `管理端客户 Excel 导入入口与必需列` / `选择含六必需列的合法文件`。

## 2. 草稿移除下单时间展示

- [x] 2.1 修改 `pandora_actions/lib/admin/features/customer_import/customer_import_page.dart`：删除「下单时间（北京时间）」表头及其列宽、行内只渲染源字段 1..4、删除 `_orderTime` 与「库内下单时间」文案，保留 `sourceOrderAt` 解析、payload 与选新逻辑。验证：`git grep -n "下单时间（北京时间）\\|库内下单时间" -- pandora_actions/lib/admin/features/customer_import/customer_import_page.dart` 无结果。
- [x] 2.2 更新 `pandora_actions/test/admin/customers/customer_import_test.dart`：把 `精确金额空日期显示与只读下单时间` 重命名为 `精确金额空日期显示且不展示下单时间` 并新增 preview/commit payload 的 `sourceOrderAt` 断言；把 `下单时间只读且无会员名称列` 重命名为 `不展示下单时间且无会员名称列` 并断言表头与值缺席；更新 `pandora_actions/test/admin/customers/customer_import_page_test.dart::草稿只消费预览投影不读取客户` 为只显示库内到期日、不出现库内下单时间和源下单时间。运行两个测试文件，确认 test-plan 对应断言后勾选映射行。映射：`frontend--admin-customer-import` / `精确解析与客户固定映射` / `精确金额、空日期与墙钟`；`frontend--admin-customer-import` / `紧凑草稿与客户匹配状态` / `草稿不展示下单时间`、`草稿只使用预览投影`、`单元格编辑与默认值`；`frontend--admin-customer-import` / `预览提交与创建/更新/跳过恢复` / `创建、更新、跳过摘要`。

## 3. 规格与测试映射同步

- [x] 3.1 直接修改主规格 `openspec/specs/frontend--admin-customer-import/spec.md`，接入 change delta 的四项需求更新与新场景（不展示下单时间、空态不展示必需列清单与提示）。验证：`openspec validate frontend--admin-customer-import --type spec --strict --no-interactive`。
- [x] 3.2 按 sync 后的主规格更新 `openspec/specs/frontend--admin-customer-import/test-plan.md` 的定位与断言范围，使新增/重命名用例与 [ ] 行确认一致。验证：`openspec validate frontend--admin-customer-import --type spec --strict --no-interactive` 与 `git diff --check`。

## Workflow follow-up

- 在 `pandora_actions` 下以 `FLUTTER_WINDOWS=false`、`FLUTTER_LINUX=false` 运行相关 Flutter 测试并通过。
- 归档 change（主规格已直接同步，使用 `--skip-specs`）并按 anvil-test-plan 规则确认 sidecar。
- 按仓库提交信息格式提交，推送 `moyi-feat-admin-frontend-delete`，向 `dev` 创建 PR。
