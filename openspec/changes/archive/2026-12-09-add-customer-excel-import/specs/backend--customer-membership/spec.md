# Spec Delta

## REMOVED Requirements

### Requirement: 客户当前会员关系四字段与唯一组合

**Reason**: customer_membership 表整体退役，客户只保留一份会员到期日与权益已返金额，不再保存多会员关系。

**Migration**: V65 直接删除 customer_membership 和 membership，旧关系数据可弃；不迁入关系历史、不备份、不提供兼容读取。历史审计只读保留。

### Requirement: 当前会员关系直接增删

**Reason**: 会员关系新增/移除接口、权限、页面与审计写入口随关系表退役。

**Migration**: 删除关系 API/DTO/实体/仓储/服务、`memb` 权限和客户端会员目录/关系列表；不提供替代关系写入入口。

### Requirement: 当前会员关系读取与稳定分页

**Reason**: 客户不再保存多会员关系列表，读取单份客户会员字段替代关系分页和 `membershipBenefits`。

**Migration**: 删除关系分页接口及客户端；客户详情的会员到期日与权益已返金额按 `can_view_membership` 投影。历史审计只读。
