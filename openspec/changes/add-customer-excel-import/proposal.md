# Proposal

## Why

创始人已在 APP 客户页维护客户与会员，但批量客户资料仍只能逐条录入。本轮先交付真实的 `.xlsx` 文件选择、本地解码与原始结构预览，让文件读取错误可见，为后续确认列映射与事务写入提供可审入口。客户业务列尚未确认，因此不得猜测表头或映射、不得写业务表，也不得展示导入成功。

## What Changes

- 在创始人的客户列表页眉增加「导入」动作；非创始人不显示，复用现有客户页的创始人判断，不新增底部栏目或路由入口。
- 使用 Flutter 官方 `file_selector` 选择单个 `.xlsx` 文件；使用纯 Dart `excel` 解析库解码，校验扩展名、文件大小与工作簿可读性后，按原始行/列展示工作表名、前若干行、总行数与截断提示。
- 不假定首行是表头：任意首行、空工作表都只作为原始结构预览；列以 A/B/C 或第 N 列呈现，不按文字猜测客户字段。只有扩展名/大小/解码/读取失败显示错误，不把空表或缺少表头当作业务格式错误。
- 明确 TODO：Excel 列顺序、单元格类型与 `customer` / `customer_membership` / `membership` 业务字段映射均未确认；页面只显示「字段映射待确认」说明，不提供提交/导入按钮，不显示导入成功或任何写入结果。
- 仅保留文件解码与内存安全所需限制：文件不超过 5 MiB；预览最多 50 行、64 列，超出时只截断展示并明确提示，不据此拒绝文件。首次取消返回原客户列表；已有预览后重选取消保留原预览；重选失败保留旧预览并附加错误；非 `.xlsx`、空文件、损坏/非工作簿 ZIP、读取失败给出可恢复反馈。
- 导入页路由 SHALL 由 `SessionBoundRoute` 与 `SessionGate` 共同包住；退出/换账号关闭页面，选择器或解码未完成的迟到结果不得显示给新账号或更新已销毁页面。
- 本轮不发起网络、OSS 或数据库写入，不新增导入任务表；解析只在本机内存完成，关闭页面即丢弃文件字节与预览。映射保持 TODO；后续若确认写入，仅允许 `customer`、`customer_membership`、`membership` 三表，不读写 liaison 或客户授权表，不强制新增工作流。
- 依赖新增 `file_selector`（Android SDK 21+，系统文件选择器，无需存储权限）与 `excel`（纯 Dart，`Excel.decodeBytes`）；本轮规划不修改 `pubspec.lock`。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-customer-list`: 增加创始人客户 Excel 导入入口、`.xlsx` 选择、原始结构预览与解码错误反馈；明确不猜表头/映射、无业务写入、无导入成功态，以及未来仅限三张客户/会员表的边界。

## Impact

- APP：`field_customer_list_page.dart`、`customer_route_pages.dart`，新增 `lib/field/features/customer/customer_import.dart`（文件选择端口、解析器、预览模型）与 `customer_import_page.dart`；测试集中在 `test/field/customers/customer_import_test.dart`。
- 依赖：`file_selector`、`excel`；Android 使用系统 SAF 文件选择器，不申请存储权限，不引入 OSS 上传或导入任务表。
- 后端/OpenAPI/数据库/权限：无变更；不调用客户写接口、会员写接口或任何 liaison/授权接口。
