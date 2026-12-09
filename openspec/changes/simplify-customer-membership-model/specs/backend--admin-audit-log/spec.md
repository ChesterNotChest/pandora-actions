# Spec Delta

## REMOVED Requirements

### Requirement: 客户当前会员关系增删留痕

**Reason**: customer_membership、会员目录和对应增删接口全部退役，不再产生新的会员关系审计；历史记录仍需只读保留。

**Migration**: 删除 CUSTOMER_MEMBERSHIP_ADD/REMOVE 的新写入口与审计构造；历史 action 记录、标签和详情原样只读，不回写或删除；本变更不新增替代审计动作。
