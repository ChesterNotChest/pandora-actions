# Spec Delta

## REMOVED Requirements

### Requirement: 会员定义由创始人维护

**Reason**: 会员定义实体、目录、关系表和 `memb` 权限全部退役；本轮不再维护独立会员目录。

**Migration**: 删除 membership 表、会员 API/DTO/实体/仓储/页面和 `memb` 权限；客户使用 `membershipExpiresOn` 与 `benefitsReturnedAmount` 字段。历史审计只读保留。
