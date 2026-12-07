# Tasks

## 1. 后端关系和接口

- [X] 1.1 迁移去掉customer_user.disabled_at并增加revoke_at及到期索引；实体/DTO/审计快照移除旧撤销和active状态，清理disable/regrant旧方法；迁移版本检查dev，不保留旧库兼容或回退。
- [X] 1.2 按design D-C1更新客户目录、详情、任务候选/绑定/创建、会员和授权名单的有效谓词；集合count/page/姓名投影共用一次now，查询无写入。
- [X] 1.3 保留POST创建、PUT编辑、DELETE收回、GET有效名单；移除regrant与includeInactive。DELETE组合窄删除并审计回滚；PUT缺失/到期404；POST遇到到期旧行在同一锁定事务清旧建新，有效重复409。
- [X] 1.4 清理仍按keyset、有界批次、逐行REQUIRES_NEW及到期条件删除；人工删除与清理/再次创建并发不误删新行。对应后台清理、并发、失败隔离和单次采时场景。

## 2. 生成契约和APP名单

- [X] 2.1 从真实后端导出OpenAPI并再生成客户端；删除disabledAt/active、重授和includeInactive。CustomerUserWritePatch继续表达省略/NULL/UTC非空三态，不新增HTTP旁路。
- [X] 2.2 customer_models/repository/codec及customer_user_access_section去掉三态分组、重授、旧状态字段；名单只展示有效关系，人工按钮“收回”；收回成功刷新消失，再次授权调用创建。
- [X] 2.3 404关闭失效编辑并刷新提示重新添加，409刷新提示编辑已有授权，400保留草稿；本人失权沿用handleFailure清草稿。

## 3. APP共用时间选择器

- [X] 3.1 收回时刻用紧凑只读框完整显示yyyy.MM.dd HH:mm并调用showPaperDateTimePicker；清空icon放在字段标题右侧，删除独立showDatePicker和两只时分Dropdown；已有日期时分完整初始化、取消不写回、确认一次写回、清空显式NULL。
- [X] 3.2 共用组件增加可选minimumDateTime，下界向上取整分钟；最早日的非法小时/分钟禁用，日期/小时变动纠正草稿使确认合法，不整体禁用同日；其他调用方不传参数行为不变。
- [X] 3.3 按本轮渲染确认紧凑授权表单、日历时分弹窗和明暗主题；截图未批准前不提交。

## 4. 场景验证与文档

- [X] 4.1 更新后端CustomerUserMysqlTest、RevokeAt/HTTP/Concurrency/Cleanup/QueryCount及Task/Customer/Membership回归：人工删除幂等、到期立即隐藏、后台删除、再次新建、三态、锁并发、事务回滚。
- [X] 4.2 更新customer_api_repository_test与customer_user_access_test，补已有未来日期只改小时保持日期、取消不改变、最早分钟跨小时/跨日、清空NULL、仅有效名单、手工收回消失/重新添加、错误分流；共用选择器原有测试回归。
- [X] 4.3 逐Scenario核对test-plan映射，取得新计划review；执行OpenSpec strict、后端及前端实际测试后再勾选任务，不用旧三态/重授用例证明新合同。
