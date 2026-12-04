# Tasks

## 1. 入口、依赖与文件选择

- [ ] 1.1 按 design D2/D5 增加 `file_selector`、`excel` 依赖，并实现 `PickedCustomerImportFile`、`CustomerImportFilePicker`、`SystemCustomerImportFilePicker`：只选 `.xlsx`、扩展名 + MIME 双过滤、5 MiB 上限、取消返回 `null`。验证：在 `pandora_actions` 执行 `flutter pub get` 成功；新增 picker 单测断言 `.xls`/取消/超限不读字节。覆盖 `frontend--field-customer-list / 创始人客户 Excel 导入入口与文件选择 / 非 xlsx` 与 `frontend--field-customer-list / 文件解码与读取失败反馈 / 超限、失败与重新选择`。
- [ ] 1.2 按 design D1 在创始人客户列表增加「导入」页眉动作，并只在该动作打开导入路由时组合 `SessionBoundRoute` + `SessionGate`；非创始人和无会话 controller 不打开。验证：客户列表 widget test 断言创始人可见、管理员不可见、点击进入选择器；覆盖 `frontend--field-customer-list / 创始人客户 Excel 导入入口与文件选择 / 创始人选择有效文件`。
- [ ] 1.3 按 design D1/D3 实现导入页状态机：首次取消 `maybePop` 回客户列表，重选取消保留原预览，重选失败保留预览并显示附加错误；关闭/替换丢弃旧字节。验证：widget test 连续控制 picker 返回 null/非法文件，断言三种分支的页面与预览状态；覆盖 `frontend--field-customer-list / 创始人客户 Excel 导入入口与文件选择 / 首次取消返回客户列表`、`... / 重新选择取消保留原预览`、`frontend--field-customer-list / 文件解码与读取失败反馈 / 超限、失败与重新选择`。

## 2. 本地解码与原始结构预览

- [ ] 2.1 按 design D3 实现 `CustomerExcelParser`/`ExcelCustomerImportParser`、预览模型和单元格格式化：只读第一个工作表，不假定首行是表头，空工作表为 0 行，公式不求值，50 行/64 列仅截断展示。验证：parser 单测覆盖任意首行、空工作表、51 行/65 列截断和无业务字段映射；覆盖 `frontend--field-customer-list / 有效 xlsx 的原始结构预览与映射 TODO / 任意首行都只做原始预览`、`... / 空工作表与预览上限`。
- [ ] 2.2 按 design D4 实现预览页：工作表名、原始行号、A/B/C 列、文件名/总行数/截断提示和「字段映射待确认，本轮不导入」；不提供提交/导入/下一步，不显示成功。验证：widget test 断言没有「导入」「下一步」「完成」动作、没有仓储/写接口调用；覆盖 `frontend--field-customer-list / 有效 xlsx 的原始结构预览与映射 TODO / 任意首行都只做原始预览`、`... / 空工作表与预览上限`。
- [ ] 2.3 按 design D3/D4 接入 `CustomerImportFailureKind` 的可恢复错误展示，覆盖空文件、损坏/非工作簿 ZIP、无工作表、超过 5 MiB；重新选择时替换旧预览/错误。验证：widget/parser 测试断言各错误文案、无预览/成功、重新选择后可显示新结构；覆盖 `frontend--field-customer-list / 文件解码与读取失败反馈 / 空文件、损坏文件与无工作表`、`... / 超限、失败与重新选择`。

## 3. 会话边界与异步竞态

- [ ] 3.1 按 design D1/D3 增加页面 generation、会话 owner 和 `mounted` 检查：picker/isolate 未完成时退出或换账号，迟到结果不得 setState、不得显示旧文件；由 `SessionBoundRoute` 关闭路由、`SessionGate` 遮断旧工作区。验证：gated picker + gated parser + 可控会话 controller，分别断言选择中退出和解码中换账号；覆盖 `frontend--field-customer-list / 导入页会话边界与迟到结果 / 选择中退出`、`... / 解码中换账号`，并复用 `frontend--field-customer-list / 创始人客户 Excel 导入入口与文件选择 / 首次取消返回客户列表`、`... / 重新选择取消保留原预览` 的取消分支。

## 4. 回归与交付验证

- [ ] 4.1 按 design D5 的运行边界执行 `flutter analyze`、`flutter test test/field/customers/customer_import_test.dart`，并在仓库根执行 `openspec validate "add-customer-excel-import" --type change --strict --no-interactive`；确认无网络/OSS/数据库写入、无客户/会员写接口调用、未新增导入任务表。验证命令全部通过且 test-plan 全部场景（当前 10 个）的 locator 未被削弱；若需改 test-plan 的 locator/断言，停止并请求新 review。
