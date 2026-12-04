# Tasks

## 1. 数据与契约基础

- [ ] 1.1 新增迁移 `V62__customer_user_revoke_at.sql`（customer_user 加 `revoke_at DATETIME(3) NULL`），`CustomerUser` 实体加字段与 `scheduleRevokeAt()`；验证 backend--customer-user / 收回时间与到期自动销毁 / 收回时间下界与过去时刻，运行 CustomerUserMysqlTest 既有回归确认迁移无损。
- [ ] 1.2 `CustomerDtos` 的 `CustomerUserWrite` 加可空 `revokeAt`，`CustomerUserService.set` 在既有校验区加下界校验（早于 created_at 拒绝、允许过去时刻、null 清空），视图透传 `revokeAt`；验证 backend--customer-user / 收回时间与到期自动销毁 / 收回时间下界与过去时刻，运行 CustomerUserMysqlTest 新增用例。

## 2. 到期自动销毁

- [ ] 2.1 新增 `CustomerUserExpiryCleanupService`（仿 EmployeeContractCleanupService：`@Scheduled(fixedDelayString = "${pandora.customer-user.cleanup-interval-ms:3600000}")`、游标分批、每批独立事务、条件删除原子复查、逐行审计 `CUSTOMER_USER_EXPIRE`），登记审计目标；验证 backend--customer-user / 收回时间与到期自动销毁 / 到期自动销毁与已撤销行豁免，运行 CustomerUserExpiryCleanupMysqlTest。
- [ ] 2.2 实现重复分配编辑语义的回归与并发验证：已授权用户再次提交复用同一行按新值生效；双连接并发提交均成功且后到者按编辑复用；验证 backend--customer-user / 收回时间与到期自动销毁 / 重复分配只能编辑，运行 CustomerUserMysqlTest 与 CustomerUserConcurrencyMysqlTest 新增用例。

## 3. 契约导出与前端接入

- [ ] 3.1 重新导出 `pandora_actions/openapi/openapi.json` 并再生成 Dart 客户端（`CustomerUserWrite/View` 获新字段），`customer_api_repository` 授权读写封装透传 `revokeAt`，`customer_models.dart` 的 CustomerUser 扩展 `createdAt/revokeAt`；对应 backend--customer-user 契约一致性，运行 field customers 既有回归。
- [ ] 3.2 `_AccessDialog` 增加收回时间行（新增可选填、编辑回显可改可清空），复用 `showPaperDateTimePicker` 的 `firstDate` 下界并补不可选提示文案，弹窗静态校验失败不发请求；验证 frontend--field-customer-detail / 授权收回时间输入与不可选提示 / 不可选区域提示与合法选择，运行 customer_user_access_test 新增用例。
- [ ] 3.3 已分配条目无新增入口且回显编辑、静态校验拦截与编辑清空闭环断言；验证 frontend--field-customer-detail / 授权收回时间输入与不可选提示 / 静态校验与编辑闭环、已分配用户只能编辑，运行 customer_user_access_test 新增用例。

## 4. 验收与归档准备

- [ ] 4.1 运行人员与客户域 Flutter/后端回归并核对 test-plan 全部映射，汇总失败；窄屏与时间选择器截图供审核，APP 不新增其它合同无关字段/入口。
- [ ] 4.2 按归档流程同步主规格与 sidecar test-plan，清退 review 发现项。
