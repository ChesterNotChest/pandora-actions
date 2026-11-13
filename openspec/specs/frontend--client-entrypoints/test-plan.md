# frontend--client-entrypoints Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 双入口结构

#### Scenario: 入口与共享目录存在

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::两个入口文件与共享目录都存在`
- Assertion scope: 两个入口文件与 lib/core 共享目录均存在。

#### Scenario: 两个入口均可独立启动

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::员工端入口 main() 可启动并渲染员工端界面`
  - [X] `pandora_actions/test/entrypoints_test.dart::管理端入口 main() 可启动并渲染管理端界面`
- Assertion scope: 两端 main 分别渲染各自应用，不渲染另一端。

### Requirement: 两套产物独立构建

#### Scenario: 员工端构建

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::员工端构建`
- Assertion scope: 计划验证构建成功，且产物中不包含管理端功能代码。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 管理端构建

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::管理端构建`
- Assertion scope: 计划验证构建成功，产物中所有资源引用均以 `/admins/` 为前缀。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 共享代码的边界

#### Scenario: 共享目录不含业务代码

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::共享目录不依赖任何一端（core 边界）`
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::共享目录不含业务代码`
- Assertion scope: 已确认：扫描 core Dart 源码中的指定端特有导入并断言无违规。 计划验证不存在端特有的页面、状态或业务流程；如存在契约生成物，它由 OpenAPI 完整派生且无手写业务规则。
- Coverage note: 其余计划位置尚未创建或确认；已确认测试不一定覆盖完整场景。

### Requirement: 共用界面元素的单一实现

#### Scenario: 登录界面复用

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::登录界面全工程只有一份实现`
- Assertion scope: 公开登录页类仅一份，位于共享目录，两个应用源文件均引用 SharedLoginPage。

### Requirement: 员工端登录表单下移并预留上方品牌区域

#### Scenario: 常规竖屏上方留白

- Test/check:
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::卡片整体下移，上方为连续留白且无占位素材或文字`
- Assertion scope: 400×800 竖屏卡片位于下半部；品牌区具有连续高度且无文本、图片或 Logo 占位文字。

#### Scenario: 键盘与小屏适配

- Test/check:
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::软键盘展开时留白收缩且表单可滚动，字段与提交始终可达`
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::小屏键盘展开时字段错误可滚动查看且不提交`
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::文字放大到 2 倍时不溢出且操作可达`
- Assertion scope: 小屏键盘展开时留白收缩，字段与提交可访问、表单可滚动；空值错误可滚动查看且无登录请求；2 倍文字时操作可达且不溢出。

### Requirement: 管理端以发布构建加载当前页面所需资源

#### Scenario: 登录页首次进入

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::登录页首次进入`
- Assertion scope: 计划验证加载 release 产物与所选引擎，不预先读取组织、人员、任务等登录后页面的业务数据，也不请求备用引擎或同一字体的重复副本。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 管理端首屏静态资源传输具有明确预算

#### Scenario: 冷加载传输预算

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::冷加载传输预算`
- Assertion scope: 计划验证从导航到页面可用统计全部静态响应的编码后正文字节，总计不超过 16 MiB，并单独列出主程序、所选引擎与字体。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 同版本暖加载

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::同版本暖加载`
- Assertion scope: 计划验证未变资源从缓存复用或返回 304，其网络响应正文为零；不能把二次全量下载判为通过。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

### Requirement: 浏览器加载验收区分冷暖缓存并记录真实可用时间

#### Scenario: 登录和业务页面分别测量

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::登录和业务页面分别测量`
- Assertion scope: 计划验证分别保存登录页和已有组织页等代表页面的冷暖结果、资源瀑布与可用状态，不仅测空壳入口；性能报告随该次构建归档。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。

#### Scenario: 调试工具禁用了缓存

- Test/check:
  - [ ] `pandora_actions/test/client_entrypoints_contract_plan_test.dart::调试工具禁用了缓存`
- Assertion scope: 计划验证将该次标为禁缓存诊断，不据此判定正常暖加载失效；另按正常缓存条件验证缓存合同。
- Coverage note: 测试位置为计划项，尚未创建或确认；尚无已核对的断言。
