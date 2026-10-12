## ADDED Requirements

### Requirement: 日志条资源停用但保留历史数据
活动权限 SHALL NOT 恢复 jrpc 日志条资源或矩阵列；历史日志条数据和旧配置只停用保留，不物理删除。历史日志修改仍须满足 backend--journal 的东八区日期限制，管理员也不能绕过。

#### Scenario: 历史资源不能恢复业务入口
- **WHEN** 读取历史配置或旧日志条记录
- **THEN** 不将其重新暴露为活动增改资源，也不删除历史记录
