# Proposal

## Why

管理员端客户导入页的下单时间仅是导入判新用的只读元数据，不参与导入之外的业务，却占用草稿列宽并在预览后回显库内下单时间；未生成草稿时的空态还展示必需列清单及会员备注/客户备注说明。需要让前端不再展示这两部分内容，并把口径写进主规格，避免后续被改回。

## What Changes

- 管理端客户导入草稿不再展示「下单时间（北京时间）」列、既有客户信息行的「库内下单时间」；解析、六必需列校验、同名判新 `(会员到期日, sourceOrderAt)`、预览/提交与后端 `sourceOrderAt` 写入保持不变。
- 导入页未生成草稿时的空态不再展示分隔线、必需列标题与六列清单，以及「会员备注将用作客户名称。客户备注可在草稿中单独编辑。」说明；文件选择、5 MiB 限制说明与选文件后的解析/校验行为不变。
- 主规格 `frontend--admin-customer-import` 同步收紧：草稿 MUST NOT 展示下单时间，空态 MUST NOT 展示必需列清单与映射提示，预览后的既有判新键展示只保留库内到期日。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--admin-customer-import`: 草稿不展示下单时间列与库内下单时间；空态不展示必需列清单与会员备注/客户备注提示；预览后只展示库内到期日。

## Impact

- 代码：`pandora_actions/lib/admin/features/customer_import/customer_import_page.dart` 删除下单时间表头/数据列与库内下单时间文案，删除空态的必需列与映射提示块。
- 测试：`pandora_actions/test/admin/customers/customer_import_test.dart`、`pandora_actions/test/admin/customers/customer_import_page_test.dart`。
- 规格：`openspec/specs/frontend--admin-customer-import/spec.md` 及其测试映射 sidecar。
- 后端、API 契约、数据库与解析器 `customer_import.dart` 不变；Excel 仍必须提供下单时间列并推导 `sourceOrderAt`。
