## 1. 规格对齐

- [x] 1.1 「本人资料表单仅四个可写字段」改为邮箱、生日、电话、MBTI；姓名与身份证号转只读
- [x] 1.2 「本人资料字段边界」删姓名与年龄，补邮箱（128 / 地址形状）与生日（不晚于今天、不早于 1900-01-01）
- [x] 1.3 「可选资料字段以留空表达清除」把年龄换成生日（无清除通道），补邮箱的空串清除
- [x] 1.4 「陈列个人信息」写明字段集合与「未登记显示未填写」，去掉年龄
- [x] 1.5 `openspec validate align-profile-self-fields --strict` 通过

## 2. 代码核对（只核对，不改代码）

- [x] 2.1 `profile_models.dart` / `profile_edit_section.dart` / `profile_overview.dart` 与上述四条一致（提交 `f3cbf2e`）
- [x] 2.2 `flutter test test/field/profile test/api_field/profile_api_test.dart` 122 项通过
- [x] 2.3 `dart analyze` 无问题

## 3. 归档

- [x] 3.1 归档到 `openspec/changes/archive/2026-10-22-align-profile-self-fields/`
