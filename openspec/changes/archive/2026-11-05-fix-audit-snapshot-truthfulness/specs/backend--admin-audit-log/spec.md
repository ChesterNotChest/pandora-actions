## ADDED Requirements

### Requirement: 前后快照必须反映真实业务状态
系统 SHALL 仅在授权并读取真实旧状态后记录失败操作的 before 快照，不得将请求中的尝试值作为旧状态；未知或无权读取时 SHALL 使用空对象，不得为审计额外读取无权数据。幂等成员加入 SHALL 在现有用户和组织锁内读取有效关系并记录真实 selected。历史审计升级 SHALL 保留记录级与条目级截断事实。

#### Scenario: 标签改名冲突
- **WHEN** 将已有标签 old 改为已占用名称 other 而失败
- **THEN** 业务回滚且 before.name 为 old，不是 other；未获授权的编辑 before 为空

#### Scenario: 首次加入、重复加入与停用恢复
- **WHEN** 同一成员首次加入、重复提交或恢复停用关系
- **THEN** 分别记录 false→true、true→true、false→true；并发重试在既有锁下串行读取实际旧状态

#### Scenario: 历史截断详情升级
- **WHEN** 旧审计的 details_truncated 为真或任一条目 truncated 为真
- **THEN** V44 转换后的 after_truncated 为真；完整记录保持假且原 key/value 保留
