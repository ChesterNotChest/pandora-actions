# frontend--admin-home Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 旧首页地址兼容

#### Scenario: 旧根地址与返回栈

- Test/check:
  - [X] pandora_actions/integration_test/admin_legacy_root_test.dart::旧根地址与返回栈
- Assertion scope: 从已知前页访问 /admins/，恢复准入后断言地址为 /admins/goals，只出现目标管理，首页构建与四计数、绿墙调用均为零。浏览器返回回到前页，无重复跳转。
- Coverage note: 通过 tool/admin_legacy_root.py 在本地 Chrome 检查浏览器历史和请求。
