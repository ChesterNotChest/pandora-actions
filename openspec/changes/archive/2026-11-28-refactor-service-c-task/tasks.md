# Tasks

## 1. 任务领域目录和门面

- [X] 1.1 逐行执行design.md第1表22个源文件去向，把规则/事实/版本/标签helper整文件归入四个指定目录；同步原Java引用，核对每个源文件只留一个实现。
- [X] 1.2 Task/TaskUser/TaskHistory原复杂实现整体移到对应Operations，原Service保留公开方法、嵌套类型及事务；恢复调用真实实现，Tag/Pin/日历/顺延Service不另拆。test-compile。
- [x] 1.3 将任务写入和TaskReviewReopener的通知调用改为D的NotificationOperations；将原TaskTopOrderCleaner整文件改名TaskTopOrderService，B归档调用同批适配；运行任务生命周期与权限回归。

## 2. 取数归位与业务保持

- [x] 2.1 在既有TaskVersionRepository承接设计指定的四个快照查询和有效历史人员查询；TaskVersionRecorder的快照/编码/摘要/版本决定仍留TaskHistoryModule；验证TaskVersionCodecTest和历史恢复。
- [x] 2.2 两次关联端点读取复用TaskUserRepository原全关系方法，clear/flush复用B仓储并保留顺序；TargetAccess原日志锁读整体进JournalRepository.findForTargetAccess，权限仍留TagModule；test-compile。
- [x] 2.3 将任务组织JDBC事实按表进仓储，适配A/B/D/E的包与实际实现调用；执行test-plan.md全部业务回归和Agent检查后按可编译批次提交。

## 3. 仓储与测试领域目录

- [X] 3.1 按design.md第4节逐文件迁移本分工9个既有仓储文件及62个测试/辅助文件，JournalRepository的迁移和窄查询增量由C同批完成；保留类名、SQL、断言、参数化输入及原事务；仓储与测试均不提取门面。
- [x] 3.2 同步生产/测试消费者的package、import、全限定启动器/Bean/Mock/反射引用和必要辅助可见性；只更新已有配置的旧路径，不新增检查器或CI。按可编译批次test-compile。
- [x] 3.3 核对每个业务目录只对应一份backend--，公共文件按shared及integration归位；运行原业务回归，确认测试发现和原方法数量不因搬迁变化。
