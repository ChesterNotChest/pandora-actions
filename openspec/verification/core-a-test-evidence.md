# A 部分设计与执行记录

[返回核心测试用例报告](../后端核心业务测试用例报告.md)

## 用例设计与映射

访问会话有效期取自测试的 60 秒配置，锁定期取自 10 秒配置。两者以毫秒为步长，在到期点前后取邻点。每日事项按主规格的毫秒精度取值，起止相等可创建和修改，查询右端必须晚于左端。标签分页按 Paging 的每页 1～100 条取 1、2、50、99、100，越界邻值为 0 和 101。每日事项内容按 1～200 个 UTF-16 单元取 1、2、100、199、200，另以空白和 201 单元验证拒绝。口令长度同时受 PasswordPolicy 的 8 个 UTF-16 单元下限和 72 个 UTF-8 字节上限约束，ASCII 样本取 8、9、40、71、72，另测 7、73 及多字节输入。姓名 trim 后按 1～64 个 Unicode 码点取 1、2、32、63、64，另测空白与 65。标签名称按 TagService 的 1～1000000 个 UTF-16 单元取 1、2、500000、999999、1000000，另测空白与 1000001。头像宽度按 AvatarImageNormalizer 的 16～4096 像素取 16、17、64、4095、4096，另测 15 和 4097，高度固定为 16 像素。

身份、角色、会话通道、凭据状态、归属和名称冲突等离散条件采用等价类划分，不适用五点法。用户与资源标识只验证已有、缺失或无效分区。报告输入列只列方法实参。运行时凭据、生成标识、重复调用和时间或仓储前置状态由各行的“输入数据”链接定位。

Scenario 映射见 [用户](../specs/backend--user/test-plan.md)、[职位权限](../specs/backend--role-permission/test-plan.md)、[每日事项](../specs/backend--daily-item/test-plan.md)、[标签](../specs/backend--tag/test-plan.md)和[读取约定](../specs/standard--api-read-pattern/test-plan.md)。

## 执行记录

复验基线为 `dev` 的 `12479043`。在 `pandora_server` 下运行以下命令。数据库用例使用隔离的 MySQL 8.4，设置 `PANDORA_MYSQL_TEST=true`。每日事项范围用例使用测试内置的 SQLite。

~~~text
# Java 17 容器，JAVA_TOOL_OPTIONS=-XX:TieredStopAtLevel=1 -XX:-CreateCoredumpOnCrash
mvn -o -B -ntp "-Dtest=SessionBoundaryContractTest,UserServiceTest,CoreInputPartitionTest,RefreshTransactionMysqlTest,AuthServiceTest,AuthenticationPermissionAuditBoundaryTest,AuthSessionServiceTest,UserActiveCountTest,AvatarServiceTest,LoginAttemptGuardTest,DailyItemServiceTest,DailyItemRangeSqliteTest,OrganizationJournalTagBoundaryTest,TagServiceTest,AnnotationMysqlTest" test

# Windows Java 21，补跑整批中断时尚未完成的测试类
.\mvnw.cmd -B "-Dtest=RefreshTransactionMysqlTest,SessionBoundaryContractTest,TagServiceTest,UserActiveCountTest,UserServiceTest" test

# Java 17 容器，同上 JVM 选项，使用已编译的类单独补跑刷新事务
mvn -o -B -ntp "-Dtest=RefreshTransactionMysqlTest" surefire:test
~~~

| 执行 | 已确认通过 | 运行结果 |
|---|---:|---|
| Java 17 定向批次 | 165 | 10 个类完成，含口令 19 项、标签 MySQL 39 项和每日事项 SQLite 2 项。随后本地 JVM 退出，Maven 未完成整批。 |
| Windows Java 21 补跑 | 92 | 4 个类完成。刷新事务类的 3 项因查询解析器初始化报错，转用 Java 17 单独复验。 |
| Java 17 刷新事务补跑 | 3 | 刷新事务类全部通过，Maven 成功退出。 |

按测试类汇总，**15 个类的 260 项测试均取得通过结果，0 跳过**。统计只计入各类完成且失败、错误、跳过均为 0 的结果，包含所选类中的共享回归测试。

## 后续业务需求

现行用户规格继续适用于本轮用例。评审另提出姓名字符与长度规则、身份证号必填及生日推导和历史资料迁移，以及后端对齐 11 位中国大陆手机号。上述规则待单独确认并更新规格。当前创建、管理端更新和本人资料入口仍验证既有 32 字符电话约束。
