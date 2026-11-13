# standard--backend-data-model-common Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 实体只做逻辑删除，`user_team` 关系行按窄接口物理删除

#### Scenario: 删除即标记

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/repositories/LogicalRepository.java:24-40：基类只暴露 `save/findById/existsById/findAll/count`，无删除方法
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java:238-243：`@DisplayName("逻辑删除保留物理行、刷新时间并从范围读取消失")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskClosedLifecycleSqliteTest.java:146-150：`@DisplayName("SQLite：已关闭任务仍可逻辑删除，关系表不被物理删除")`
- Assertion scope: 删除后物理行计数不变，仅状态位变化。

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/repositories/UserTeamRepository.java:28-47：显式只继承 `Repository` + `UserTeamUpsertRepository`，唯一 delete 方法为 `deleteActiveByUserIdAndTeamId`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/UserTeamRepositoryContractTest.java:21-40：`@DisplayName("数据访问层只暴露按用户与团队标识删除的窄物理删除接口")`，反射断言 delete* 仅该方法、参数为 `Long,Integer`、无 `remove*`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/DailyItemSchemaContractTest.java:111-118：`@DisplayName("仓储没有物理删除方法")`
- Assertion scope: 反射层枚举确认无按主键/批量/全表删除方法。

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/UserTeamRemovalSqliteTest.java:55-76：`@DisplayName("真实 SQL 只删除两端匹配的关系，重复删除影响行数为零，重新加入生成新行")`，用原生 SQL 断言该行已物理消失、其它行未受影响
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/UserTeamRemovalSqliteTest.java:78-88：历史 disabled 行不在删除范围
- Assertion scope: 目标关系行物理消失，用户与团队记录及邻近关系保留。

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/repositories/UserTeamRepository.java:49-75：级联路径全部是 `update ... set disabled = true`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/RelationLifecycleSqliteTest.java:157-179：`@DisplayName("真实 SQL：团队删除级联停用 user_team，行保留")` 与 `部门删除级联停用其下团队的全部 user_team`，断言 `findAll().size() == 1`
- Assertion scope: 失效后行仍在，`disabled = true`，未调用窄删除接口。

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/repositories/CommentRepository.java:8-44：仅 `save/count/page/participantIds/contains/authorNames`，`legacyDisabled=false` 只作只读过滤
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java:22-30：旧 `DELETE /api/comments/1` 返回 404 且不触达业务方法
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/CommentAppendOnlyContractTest.java:32-44：反射断言 controller/service/repository/entity 均无 delete/remove/disable/restore，实体 `@Immutable`、`legacyDisabled` 列 `updatable=false`、`CommentView` 无 `canDelete`
- Assertion scope: 四层均无删除类能力，历史标记列不可写。

### Requirement: 瞬时统一以 UTC 存储并保留毫秒精度

#### Scenario: 写入与读回同一瞬时

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:42-47：`hibernate.jdbc.time_zone: UTC`，JDBC 读写统一按 UTC 绑定
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:49-51：Jackson `time-zone: UTC`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TimeZoneProtocolTest.java:60：`@DisplayName("API 时刻必须带偏移，小数位最多 3 位")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/controller/ApiTimeJsonConfig.java:45-57：入参按 `±HH:MM` 严格解析
  - [ ] 覆盖缺口：无以 `2026-10-01T08:00:00.123+08:00` 写入再读回断言 `00:00:00.123Z` 的针对性用例
- Assertion scope: 时区基准与精度形状被固定，未逐步锁定该具体换算。

#### Scenario: 毫秒之外不留精度

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:17-86：全部时刻列改为 `DATETIME(3)`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java:213-218：`@DisplayName("请求体时间缺少偏移或超过毫秒被拒绝")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskAllDayTest.java:166：`@DisplayName("全天任务改日期保留秒和毫秒，超出毫秒精度的输入被拒绝")`
- Assertion scope: 存储精度为 3 位，超过毫秒的输入在入口被拒。

#### Scenario: 日期字段不随时区偏移

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:11-12：明确 `journal.business_date` 等 DATE 列保留日期语义、不做时刻偏移
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/InsightServiceTest.java:308：`@DisplayName("省略日期按东八区业务当天读取，不随机器 UTC 日期偏移")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskMonthBoundaryTest.java:43：`@DisplayName("不传月份取业务时区当前年月，而不是 UTC 当前月")`
- Assertion scope: 业务日/月按业务时区判定，不被 UTC 存储改写。

### Requirement: 历史东八区时刻迁移只偏移一次

#### Scenario: 旧墙钟转换为 UTC

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:18-22：`task` 等旧东八区列统一 `DATE_SUB(..., INTERVAL 8 HOUR)`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:1-12：注释记录各列旧写入语义的来源判定
- Assertion scope: 迁移语句把墙钟值左移 8 小时，瞬时不变。

#### Scenario: 重复执行不重复偏移

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:14-15：`已发布迁移不改写；本脚本只追加。重复启动由 Flyway 版本控制，不会重复偏移`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/application.yml:53-55：`spring.flyway.enabled: true`、`locations: classpath:db/migration`，同一版本脚本只执行一次
  - [ ] 覆盖缺口：无"迁移执行两次不重复偏移"的自动化用例
- Assertion scope: 幂等性由 Flyway 版本机制保证，未见测试直接验证二次执行。

#### Scenario: 日期列保持原值

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:11-12：DATE 列不参与偏移，脚本中无针对 DATE 列的 `UPDATE`
- Assertion scope: 迁移文本层面确认日期列未被触碰。

### Requirement: 服务端创建时间是共用的不可变生命周期元数据

#### Scenario: 首次持久化写入创建时间

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/services/TaskService.java:155-163：创建时以服务端时钟 `time.now()` 传入 `Task.create`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskServiceTest.java:49-58：`@DisplayName("普通员工创建任务：接受并保存为待审核，不因职位低而被拒")` 中 `assertNotNull(..., "创建时间由服务端写入")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/resources/db/migration/V25__utc_instant_millis.sql:28：列注释 `UTC 创建时刻：服务端时钟写入，此后不再改变`
- Assertion scope: 创建时间来自服务端时钟且非空。

#### Scenario: 编辑与状态变更不改写创建时间

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java:220-231：`restoresAllDayOriginalTimeOfDayAndPreservesCreator` 中多次编辑后断言 `createdTime` 与源版本相等
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java:134 与 :152：`@DisplayName("只改内容时保留原开始时间与创建时间")`、`@DisplayName("只改时间时保留原内容与创建时间")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java:181：`@DisplayName("逻辑删除保留创建时间并刷新更新时间")`
- Assertion scope: 编辑、改状态、归档/逻辑删除后创建时间值不变。

#### Scenario: 排序时间来源可追溯

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/repositories/TaskRepository.java:52-55：排序键使用实体生命周期字段 `t.createdTime DESC, t.id ASC`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/schema/Task.java:213：`getCreatedTime()` 为生命周期元数据读取口
- Assertion scope: 排序列即不可变创建时间字段，无独立可编辑等价列。

#### Scenario: 任务需要该时间

- Test/check:
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/tests/TaskServiceTest.java:571-580：`@DisplayName("排序：同为进行中时结束时间近者先，相同则创建时间新者先")`
  - [X] c:/Users/刘立伟/CodeBuddy/20261016203644/pandora-actions/pandora_server/src/com/pandora/server/requests/TaskSummaryResponse.java:60-66：`source` 由 `creatorId` 与查看者关系派生，不读创建时间
- Assertion scope: 任务排序依赖创建时间，来源判定不依赖该时间。

### Requirement: 数据模型预留多公司的余地

#### Scenario: 留有位置但不启用

- Test/check:
  - [X] pandora_server/src/resources/application.yml:136-150：认证与上下文配置只有账号/来源维度与环境值，无租户参数
  - [X] pandora_server/src/com/pandora/server/ports/CurrentActorPort.java：身份经共享端口进入，未写死单公司假设
  - [ ] 覆盖缺口：`pandora_server/src` 全量搜索无 `tenant`/`租户` 命中，也未见任何检查断言"实体表无租户列、接口无租户参数"；该场景目前无可执行证据
- Assertion scope: 现状符合"无租户列/参数"，但缺自动化守卫防止回退。
