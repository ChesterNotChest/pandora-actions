# Tasks

## 1. 日志与报告领域归位

- [x] 1.1 逐行执行design.md第1表61个文件去向；JournalReader/Writer分别整体搬入JournalModule，不合并不重拆；模型/报告辅助进AIReportModule，公共类型进shared，配置按表归位。
- [x] 1.2 JournalService增加原Reader同签名读取入口与readOnly；controller去掉Reader直调。新增唯一JournalWriteService持原三个REQUIRES_NEW/READ_COMMITTED入口，Writer只做原实现；test-compile并运行日志门面/边界回归。
- [x] 1.3 InsightService原复杂实现整体移InsightOperations，生成事务留门面；ReportAttemptLog/CurrentJournalReader按表整文件改为对应Service；更新worker、retry、Ticket、模型和当前日志引用，执行Insight与报告上下文回归。

## 2. 公共类型和最终接线

- [x] 2.1 按表整体归位公共类型与节假日散落配置；节假日既有holiday包整体迁为HolidayCalendarModule，原实现整文件改名迁入；同步生产/测试/配置包引用并删除空旧包，根部只提取HolidayCalendarService门面，工厂/刷新与查询共用同一实现实例，不继续拆分。Goal/DailyItem保持原文件；ReportJournalContext改调TaskModule.TaskOperations，原上下文权限及CAS保持。
- [x] 2.2 在A–D完成必要接线后串行收尾全部残留import、构造器、Bean/Mock/Qualifier/Javadoc及package-info；只适配类型，不修改他人业务。确认旧ports/adapters内容全部迁出后移除空目录。
- [x] 2.3 核对现有结构检查的Module类路径误读已随权威规格改正，不新增检查器/测试/CI规则；运行现有构建与本领域业务回归。
- [x] 2.4 执行四个跨域业务集成套件及全部Agent完成检查，核对人事→负责人→审核人→开放请求关系、归档隔离、一次版本及失败回滚；按可编译批次提交。

## 3. 仓储与测试领域目录

- [x] 3.1 按design.md第4节逐文件迁移本分工7个既有仓储文件及93个测试/辅助文件，JournalRepository由C迁移及完成窄查询增量，E只适配消费者；保留类名、SQL、断言、参数化输入及原事务；仓储与测试均不提取门面。
- [x] 3.2 同步生产/测试消费者的package、import、全限定启动器/Bean/Mock/反射引用和必要辅助可见性；只更新已有配置的旧路径，不新增检查器或CI。按可编译批次test-compile。
- [x] 3.3 核对每个业务目录只对应一份backend--，公共文件按shared及integration归位；运行原业务回归，确认测试发现和原方法数量不因搬迁变化。
- [x] 3.4 A–D交接后串行更新所有受搬迁影响的主规格sidecar及既有文档Test/check文件定位，只替换实际迁移路径；维持原Scenario、方法、复选框语义和断言范围，完成原跨领域套件。
