# Test Plan

## frontend--admin-organization

### Requirement: 组织架构以树形结构呈现

#### Scenario: 部门下展示团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言部门包含其团队且子节点向右缩进；负责人槽、普通成员栈分别可见；右侧用户池与创始人/管理员独立只读区可见。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 嵌套组织槽栈与标题投放

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言组织标题投放产生普通成员归属命令；负责人槽投放产生任命命令；固定空槽与普通成员栈分开且子团队嵌套于部门。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 目录树展开与层级

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::组织目录树局部搜索与密集布局
- Assertion scope: 断言所有部门目录行可浏览、左侧展开箭头状态与内容可见性一致；默认展开首部门及首团队、深链展开对应部门和团队；团队行在父部门分支内，团队内容再缩进且各分支有竖线与短横连接；分别收起部门和团队不写入；跨部门标题拖放只产生普通成员命令，刷新后新归属可读；已展开部门删除后展开有效部门。
- Coverage note: 服务端命令权限与副作用保留真实联调缺口。

#### Scenario: 分层搜索与密集人员显示

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_dense_tabs_test.dart::组织目录树局部搜索与密集布局
- Assertion scope: 以 207 人 fixture 断言部门、团队、池按姓名和账号局部筛选、互不干扰；收起再展开节点后查询保留；无结果提示及清除恢复；非匹配的真实负责人仍可见，显示总人数和筛选命中数；实际人员卡片密集换行，在桌面、窄屏及大字体下无布局异常；搜索不发写命令。
- Coverage note: 截图为测试数据和真实 Widget 渲染，未证明浏览器端拖动与真实服务端副作用。

### Requirement: 用户池拖拽分配

#### Scenario: 拖入部门与团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 同一候选人先投放部门再投放团队，每次恰好一个命令；重读服务端快照后部门保持一致，团队归属及真实负责人槽展示与新快照一致。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖回用户池

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 将已分配人员拖回右侧池，断言单一回池命令、刷新后部门及团队为空、源负责人槽为空并出现在用户池。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖拽失败回滚

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 模拟写入被拒，断言原人员位置、原组织人数和负责人槽不变、错误可见，未发布成功快照。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 拖拽不扩大权限

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 断言无维护资格时没有可投放目标；创始人、管理员不可拖动；实际拖动无资格成员或负责人到受限目标不发命令。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 直接拖放与回池

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 实际拖放部门标题、团队标题、负责人槽和回池，每次有效投放立即产生且只产生一个命令，不出现确认对话框；刷新后按真实快照显示归属与负责人。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

#### Scenario: 无目标取消与移出团队

- Test/check:
  - [x] pandora_actions/test/admin/organization/organization_direct_drag_test.dart::直接拖动组织树
- Assertion scope: 拖到无落点空白处不发命令且原位置不变；团队长将普通成员拖到所属部门栈产生移出团队命令，刷新后部门保留且团队为空；无任免资格将源团队负责人拖出不发命令且槽位不变。
- Coverage note: 前端 Widget 断言已实现；服务端角色派生、事务和权限副作用保留真实联调缺口。

