## REMOVED Requirements

### Requirement: 日志条是日志的原子构成，且必须关联任务
**Reason**: 用户已确认取消日志条实体及其任务关联。
**Migration**: 退休整个活动主规格及其Purpose、Scope和Related Specifications；停用已有数据和业务入口，不执行数据库物理删除，也不迁移为其他新实体。
