## 1. 名称来源与字段校验

- [x] 1.1 将 `pandora_actions/lib/field/features/customer/customer_import.dart` 的必需名称源列改为「会员备注」，更新现有工作簿 fixture；通过 `customer_import_test.dart::六必需列忽略无关列` 与 `缺少必需列不生成草稿` 验证。对应 test-plan 的 `frontend--field-customer-list / 创始人客户 Excel 导入入口与必需列` 两个场景。
- [x] 1.2 保持名称 trim 后 1–128 码点，缺失/空白/超限不取用户名称或会员名称回退；补充 `非法必需值阻断行`、`会员备注映射名称而非备注`。对应 `frontend--field-customer-list / 精确解析与客户固定映射 / 非法必需值阻断了行、会员备注映射名称而非备注`，运行映射中的解析及 widget 用例。

## 2. 分组、草稿与匹配

- [x] 2.1 按会员备注映射的客户名称分组，保留到期日、下单时间的判新顺序及同键冲突规则；补 `会员备注相同会员名称不同合组` 与 `会员名称相同会员备注不同分开`，运行 `同名到期日优先`、`同键冲突与完全相同折叠`、`默认included与X排除`。对应 `frontend--field-customer-list / 同名判新与行级冲突` 的全部场景。
- [x] 2.2 保持草稿名称与客户备注分离、新客户默认值、既有类型/备注回填和 X 行色；通过 `会员备注不落入客户备注列`、`草稿字段默认与单元格编辑`、`X图标与客户匹配行色` 验证。对应 `frontend--field-customer-list / 紧凑草稿与客户匹配状态` 的全部场景。
- [x] 2.3 增补 `重选非法表头保留原草稿与可恢复错误` widget 用例，并运行 `独立导入入口与本地草稿`，核对缺列错误、重选失败保留、创始人入口与失权移除。对应 `frontend--field-customer-list / 创始人客户 Excel 导入入口与必需列 / 选择含六必需列的合法文件、缺少必需业务列`。

## 3. 交付对接

- [x] 3.1 运行 `flutter test test/field/customers/customer_import_test.dart test/api_field/customer_api_repository_test.dart`，核对精确金额/墙钟、排除最新行不回退、预览失效、创建更新跳过与原子错误反馈保持；核实服务端接口、客户主键生成及名称匹配准则无变更。按 test-plan 的 `精确解析与客户固定映射 / 精确金额、空日期与墙钟` 与其余所列场景校对真实测试映射。

## Workflow follow-up

- 使用官方 verify、sync、archive 流程；主规格同步后维护受影响 test-plan sidecar。
- 将本 change 完成后的解析实现与测试作为 `move-customer-excel-import-to-web` 的搬迁输入，迁移时保留本计划的名称来源、去重和字段校验断言。
