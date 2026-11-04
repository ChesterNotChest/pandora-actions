# Test Plan

## frontend--field-daily-plans

### Requirement: 同一事项的写入互斥

#### Scenario: 在途移动期间再次写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::同一事项改期在途时拒绝后续移动编辑删除，完成后允许重试 false
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::同一事项改期在途时拒绝后续移动编辑删除，完成后允许重试 true
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::同一事项正在改期时编辑显示冲突提示且不重复提交
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::改期在途时再次拖动提示等待且不重复请求
- Assertion scope: 首次写入在途期间重复移动、编辑、删除均失败且不发请求，缓存保持首次乐观结果；编辑表单和拖动显示冲突提示；首次成功或失败后可重新移动，失败恢复原位置。
- Coverage note: Widget 手势在 Flutter 测试环境模拟，未测试真实设备或服务端收到请求后网络断开的最终顺序。

#### Scenario: 不同事项可独立写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::不同事项写入互不阻塞
- Assertion scope: 第一项请求尚在途中时，第二项成功发出独立更新请求。

#### Scenario: 编辑或删除期间再次移动

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::编辑和删除在途时阻止同一事项被拖动
- Assertion scope: 编辑或删除在途时移动被拒绝，不产生额外更新；已有写入完成。
- Coverage note: 冲突文案由移动在途时的 Widget 手势用例覆盖，未分别对编辑和删除在途重做手势测试。

#### Scenario: 会话切换后的同标识写入

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_write_exclusion_test.dart::旧会话写入完成不释放新会话同标识写入的锁
- Assertion scope: 新会话同 id 写入可以发出；旧请求完成不恢复旧日期，且新请求的锁仍阻止删除；最终显示新响应日期与内容。

#### Scenario: 旧读取失败晚于写入成功

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_controller_test.dart::刷新、坏数据与在途写入 旧读取失败迟于写入成功时重读且不保留过期错误
- Assertion scope: 旧读取晚于成功移动失败后，重新读取目标月份，不保留旧错误，缓存保留成功移动。

### Requirement: 表单长度与隐藏事项实时一致

#### Scenario: 表单内容超限

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::超出内容长度时本地提示且不发送请求
  - [X] pandora_actions/test/field/daily_plans/daily_plans_editor_test.dart::表情按UTF-16长度校验200边界
- Assertion scope: 输入 201 个英文字符或 101 个表情不发创建请求；输入修正后可继续编辑，100 个表情可提交。
- Coverage note: 未单独测试已有事项编辑超限；创建和编辑复用相同表单校验。

#### Scenario: 浮窗中事项被刷新删除

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::浮窗打开时刷新删除隐藏事项后不再显示旧条目
  - [X] pandora_actions/test/field/daily_plans/daily_plans_calendar_test.dart::刷新使隐藏项直接可见时关闭旧浮窗
- Assertion scope: 打开浮窗后，刷新删除隐藏事项或使其变为直接可见，旧浮窗关闭，不再显示过期条目。

#### Scenario: 浮窗拖动保持源组件

- Test/check:
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖出仅视觉隐藏源Draggable保持挂载且边缘连续更新
  - [X] pandora_actions/test/field/daily_plans/daily_plans_drag_test.dart::浮窗拖动期间刷新移除事项仍保留源至手势结束
- Assertion scope: 浮窗长按拖动后源浮窗保持挂载，边缘滚动跨月，释放按最终日期发送更新并关闭浮窗；拖动期间刷新移除原事项，源仍挂载，取消后关闭且无写请求。

## frontend--field-home

### Requirement: 中断的首页摘要读取可恢复

#### Scenario: 首次读取中切换页面

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::过期与超时 切走再切回：旧响应被丢弃，新响应生效
- Assertion scope: 首次目标请求在途时离开、返回后自动开始新的读取；新响应生效，旧响应迟到不覆盖。
- Coverage note: 两个摘要复用同一控制器槽位逻辑，具名测试以公司目标为例。

#### Scenario: 读取失败后切回首页

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 失败后切回仅重读失败槽位，空结果同日复用
- Assertion scope: 任务首次失败、目标为空后切走再返回，任务自动重读并为空，目标不重复读取。

#### Scenario: 已有完整结果同日复用

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 跨天后重新可见会重读公司重要事项并按新业务日过滤
  - [X] pandora_actions/test/field/home/home_controller_test.dart::跨天重新可见 失败后切回仅重读失败槽位，空结果同日复用
- Assertion scope: 同日返回时公司任务已有结果及目标为空时不重复读取，跨日公司任务重新读取；公司目标不随跨日重复读取。
