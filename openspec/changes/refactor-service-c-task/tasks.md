# Tasks

## 1. 任务领域目录和门面

- [ ] 1.1 逐行执行design.md第1表22个源文件去向，把规则/事实/版本/标签helper整文件归入四个指定目录；同步原Java引用，核对每个源文件只留一个实现。
- [ ] 1.2 Task/TaskUser/TaskHistory原复杂实现整体移到对应Operations，原Service保留公开方法、嵌套类型及事务；恢复调用真实实现，Tag/Pin/日历/顺延Service不另拆。test-compile。
- [ ] 1.3 将任务写入和TaskReviewReopener的通知调用改为D的NotificationOperations；将原TaskTopOrderCleaner整文件改名TaskTopOrderService，B归档调用同批适配；运行任务生命周期与权限回归。

## 2. 取数归位与业务保持

- [ ] 2.1 在既有TaskVersionRepository承接设计指定的四个快照查询和有效历史人员查询；TaskVersionRecorder的快照/编码/摘要/版本决定仍留TaskHistoryModule；验证TaskVersionCodecTest和历史恢复。
- [ ] 2.2 两次关联端点读取复用TaskUserRepository原全关系方法，clear/flush复用B仓储并保留顺序；TargetAccess原日志锁读整体进JournalRepository.findForTargetAccess，权限仍留TagModule；test-compile。
- [ ] 2.3 将任务组织JDBC事实按表进仓储，适配A/B/D/E的包与实际实现调用；执行test-plan.md全部业务回归和Agent检查后按可编译批次提交。
