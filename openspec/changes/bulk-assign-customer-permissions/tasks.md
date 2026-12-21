# Tasks

## 1. 多选入口与统一配置弹窗

- [x] 1.1 在 `customer_user_access_section.dart` 将添加授权入口改为复用现有人员树 `multiple: true`、初始选择为空；选择前捕获 `customer.generation`，在返回后打开配置弹窗及刷新前校验 generation、customerId 与 `canManage`，不预选已授权人员，复用顶部可移除标签。验证：实现对应选择初始为空、叉除与代次切换行为，并补充/更新 `customer_user_access_test.dart` 中“选择初始为空并支持多选移除”“选择期间切换客户或账号”场景测试（Plan: `frontend--field-customer-detail` / `移动端多选授权人员与统一配置` / `选择初始为空并支持多选移除`、`选择期间切换客户或账号`）。
- [x] 1.2 实现批量统一配置弹窗（列出本次所选人员、一组六项开关默认全 false、单一收回时刻初始长期有效、选定下界为当前分钟向上取整、清空提交 null、`barrierDismissible: false` 与完成后关闭退出），保持既有单人编辑/收回弹窗三态不变。验证：实现统一配置交互并更新/新增“统一六项开关与同一收回时刻”等测试，同时迁移既有“六项授权与真实姓名”测试的标题与流程断言（Plan: `frontend--field-customer-detail` / `移动端多选授权人员与统一配置` / `统一六项开关与同一收回时刻`）。

## 2. 逐人员提交与部分结果

- [x] 2.1 实现逐人员提交：每人先 POST 创建，409 转 PUT 显式提交整组六开关与统一收回时刻（含显式 null）覆盖；首次产生成功结果时固定当时草稿配置，之后仅重试未成功人员并沿用该固定配置；尚无成功人员时 400 保留可改草稿；400 使用既有 `revokeWriteFailureMessage` 文案“收回时间无效”，404 不自动重建，409/404/400 与网络失败分别记录结果并继续下一人。验证：新增“无关系先创建且 409 转更新覆盖原组”“部分失败明确结果且仅重试剩余”“零成功时 400 可改配置后重试”测试并通过（Plan: `frontend--field-customer-detail` / `逐人员创建更新与部分结果重试` / `无关系先创建且 409 转更新覆盖原组`、`部分失败明确结果且仅重试剩余`、`零成功时 400 可改配置后重试`）。
- [x] 2.2 实现结果区与重试/关闭交互：列出成功人员、失败人员及原因、未提交人员；仅重试未成功人员，成功者移出待重试集合，关闭时刷新当前客户名单；提交中禁用输入与遮罩离开。验证：测试断言部分成功结果展示、固定配置重试、关闭刷新及不回滚已成功人员（Plan: `frontend--field-customer-detail` / `逐人员创建更新与部分结果重试` / `部分失败明确结果且仅重试剩余`）。
- [x] 2.3 实现 403 中止与既有失权处理：立即停止后续请求，在调用 `handleFailure` 卸载授权区前通过根 `ScaffoldMessenger` 显示一次性 SnackBar，仅列出本次成功与未提交人员名单、不含旧客户资料；迟到结果按 generation/客户隔离不改写新目标。验证：新增“失权、切换与迟到结果隔离”测试并通过（Plan: `frontend--field-customer-detail` / `逐人员创建更新与部分结果重试` / `失权、切换与迟到结果隔离`）。

## 3. 既有测试、真实界面截图与验证

- [x] 3.1 更新既有客户授权相关测试与预览测试以适配多选统一配置流程，运行 `flutter test test/field/customers/customer_user_access_test.dart test/field/customers/customer_detail_page_test.dart test/field/customers/customer_user_access_preview_test.dart` 通过；不修改共享人员选择器、后端或 OpenAPI。
- [x] 3.2 复用 `customer_user_access_preview_test.dart` 的真实 widget 渲染方式（最小 fake 数据）输出“人员树多选状态”和“统一配置弹窗”两张 PNG 到 ignored `outputs/`，确认文件生成且无临时脚本/PNG 进入 git；运行相关预览测试通过。

## 4. 批量弹窗内调整本批人员

- [x] 4.1 在批量弹窗顶部标签改为可叉除 `InputChip`，同区增加 `person_add` 继续选人入口；复用现有树形选择器并传入当前本批已选 `LookupPerson`（首次新增入口仍初始空），返回保留开关/时间并同步人数、标签与提交名单；未提交或零成功可调整名单，首次成功后锁定，移除全部时禁用保存但可继续加人；叉除仅移出本批不收回旧授权。验证：`customer_user_access_test.dart` 新增“批量弹窗叉除标签不收回旧授权且同步提交名单”“批量弹窗继续选人回显当前选择并保留配置”“批量弹窗继续选人取消无变化”“批量弹窗移除全部禁用保存且可继续加人”“批量零成功可改名单后保存”并通过（Plan: `frontend--field-customer-detail` / `批量弹窗内调整授权名单` 全部场景）。
- [x] 4.2 更新 `customer_user_access_preview_test.dart` 真实渲染并重跑相关客户授权测试，重新输出两张 PNG 到原 ignored `outputs/bulk-assign-customer-permissions/` 路径。
