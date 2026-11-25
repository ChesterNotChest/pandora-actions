# Tasks

## 1. 组织与权限目录归位

- [ ] 1.1 逐行执行design.md第1表25个文件去向，OrganizationModule/、PermissionModule/和CommonModule/按表建立Java包；只搬文件及更新机械引用，核对无旧包副本。
- [ ] 1.2 OrganizationPersonnelService的复杂实现整体进入OrganizationPersonnelOperations，公开事务留Service；Department/Team/Permission/归档读取Service原位保留，不增加各自Operations。用test-compile验证接线。
- [ ] 1.3 将begin/refreshLocked/organizationChanged的消费者改为实际组织实现；UserAffiliationFacts、组织事实及成员适配器按表归位，删除表中明确移交给Service的类级自动事务。运行组织/人事回归。

## 2. 取数和启动接线

- [ ] 2.1 新增唯一PersistenceContextRepository三个操作，保留原执行位置，向C提供固定签名；同批核对归档清理改用TaskTopOrderService，test-compile。
- [ ] 2.2 原JdbcSchemaFacts及四段计数SQL移SchemaFactsRepository，原SpringContractFacts移controller/RuntimeContractFacts；原校验器及窄内嵌类型移CommonModule，生产注入替换，不扩检查项目。
- [ ] 2.3 适配并运行OrganizationSchemaReadinessTest、TargetSchemaContractTest，核对原启动成功与失败输入；不增加新的规格/架构检查。
- [ ] 2.4 按设计对接A/C/D的包和类型，执行本领域回归及Agent完成检查，按可编译批次提交。
