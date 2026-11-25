# Tasks

## 1. 日志与报告领域归位

- [ ] 1.1 逐行执行design.md第1表61个文件去向；JournalReader/Writer分别整体搬入JournalModule，不合并不重拆；模型/报告辅助进AIReportModule，公共类型进CommonModule，配置按表归位。
- [ ] 1.2 JournalService增加原Reader同签名读取入口与readOnly；controller去掉Reader直调。新增唯一JournalWriteService持原三个REQUIRES_NEW/READ_COMMITTED入口，Writer只做原实现；test-compile并运行日志门面/边界回归。
- [ ] 1.3 InsightService原复杂实现整体移InsightOperations，生成事务留门面；ReportAttemptLog/CurrentJournalReader按表整文件改为对应Service；更新worker、retry、Ticket、模型和当前日志引用，执行Insight与报告上下文回归。

## 2. 公共类型和最终接线

- [ ] 2.1 按表整体归位公共类型与节假日散落配置；节假日原实现在holiday包内整文件改名，根部只提取HolidayCalendarService门面，工厂/刷新与查询共用同一实现实例，不继续拆分。Goal/DailyItem保持原文件；ReportJournalContext改调TaskModule.TaskOperations，原上下文权限及CAS保持。
- [ ] 2.2 在A–D完成必要接线后串行收尾全部残留import、构造器、Bean/Mock/Qualifier/Javadoc及package-info；只适配类型，不修改他人业务。确认旧ports/adapters内容全部迁出后移除空目录。
- [ ] 2.3 核对现有结构检查的Module类路径误读已随权威规格改正，不新增检查器/测试/CI规则；运行现有构建与本领域业务回归。
- [ ] 2.4 执行四个跨域业务集成套件及全部Agent完成检查，核对人事→负责人→审核人→开放请求关系、归档隔离、一次版本及失败回滚；按可编译批次提交。
