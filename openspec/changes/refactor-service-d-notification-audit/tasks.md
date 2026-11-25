# Tasks

## 1. 通知和修正目录归位

- [ ] 1.1 逐行执行design.md第1表18个文件去向；通知和审计现有文件分别整体归NotificationModule/、AuditLogModule/，同步机械引用，不再拆规则或事件处理器。
- [ ] 1.2 将TaskNotificationService复杂实现整体移NotificationOperations，原Service保留全部公开方法和事务；向C交付原同名实现方法，D改CommentService调用，同批test-compile。
- [ ] 1.3 两个修正Service保留原实现，接口进入NotificationModule；保留MANDATORY、真实actor及原顺延/审核/开放请求关系顺序。运行通知修正与规则回归。

## 2. 审计阶段及整体验证

- [ ] 2.1 AuditFailureWriter仅整文件改名AuditFailureService；JpaAdminAuditRecorder/AuditAppender整体归AuditLogModule并按设计接线，成功原事务与回滚后失败独立提交均保持。
- [ ] 2.2 AuditActorFactsAdapter进仓储只读取原快照，不增加权限和状态过滤；Comment/AuditLogService原位不拆。适配既有审计构造器与测试，test-compile。
- [ ] 2.3 执行全部通知/审计业务回归和Agent完成检查；确认历史关系不扩大、个人删除幂等及审计故障不替换原错误后分批提交。
