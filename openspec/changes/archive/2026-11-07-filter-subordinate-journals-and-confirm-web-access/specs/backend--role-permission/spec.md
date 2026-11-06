## ADDED Requirements
### Requirement: Web 准入不赋予额外服务权限
全部有效职位账号 SHALL 可以登录 Web；Web 准入辅助判断 SHALL NOT 额外排除员工。所有资源读取及写入仍 SHALL 按现有权限矩阵和资源范围校验，无权调用返回权限错误，不因登录 Web 获得额外权限。
#### Scenario: 员工登录与受限服务
- **WHEN** 有效员工登录 Web 后调用其不具权限的服务
- **THEN** 登录成功，受限服务仍被拒绝
