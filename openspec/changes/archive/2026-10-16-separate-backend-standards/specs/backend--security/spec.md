## REMOVED Requirements

### Requirement: 登录失败对外只呈现统一结果
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「登录失败对外只呈现统一结果」；原场景的对应关系见 migration-map.json。

### Requirement: 失败尝试的次数与频率防护
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「登录失败按账号与来源两个维度频控且阈值由部署配置」；原场景的对应关系见 migration-map.json。

### Requirement: 防护有明确的拒绝、恢复与过期行为
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「防护的拒绝有明确有效期与恢复上限且不改变账号状态」；原场景的对应关系见 migration-map.json。

### Requirement: 认证事件与防护可观测
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「认证事件与防护可观测且日志与指标不含凭据」；原场景的对应关系见 migration-map.json。

### Requirement: 凭据只经不可逆散列校验
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「密码只以带盐不可逆散列持久化并统一经仓储入口转换」；`backend--user` 的「密码校验以存储散列不可逆比对且散列参数可升级」；原场景的对应关系见 migration-map.json。

### Requirement: 会话凭据退出后服务端失效
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「会话凭据有绝对有效期且退出后在服务端撤销」；原场景的对应关系见 migration-map.json。

### Requirement: 不泄露账号存在性的辅助行为
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「不泄露账号存在性且管理端准入只在凭据校验之后」；原场景的对应关系见 migration-map.json。

### Requirement: 凭据形式由实现选择但受本合同约束
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「凭据形式由实现选择但受本规格合同约束」；原场景的对应关系见 migration-map.json。

### Requirement: 不改变业务角色矩阵
**Reason**: 按已确认职责归并或技术规范改名，原合同未废除。
**Migration**: 迁至`backend--user` 的「防护与准入不改变职位、权限矩阵与准入名单」；原场景的对应关系见 migration-map.json。
