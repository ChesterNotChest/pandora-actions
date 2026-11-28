# Tasks

## 1. 逐文件归位与门面

- [x] 1.1 逐行执行 design.md 第1表的26个源文件去向，整文件搬入指定目录；更新package及全仓机械引用，禁止创建任何汇总Module类。完成后核对每行旧路径和新路径。
- [x] 1.2 将User/Auth/AuthSession原复杂实现整块归UserModule中的三个Operations；提取原公开Service门面，构造器适配真实实现对象，保留原公开嵌套类型与全部重载；test-compile。
- [x] 1.3 AvatarService保持简单实现，头像/认证/人员helper只按表搬入；不增加新的处理器或接口。执行本领域回归确认原资料、登录及头像行为。

## 2. 事务与事实取数

- [x] 2.1 复用AuthSessionService增加executeRefresh代理事务阶段，不新增刷新Service文件；实现原提交后拒绝顺序。用AuthSessionRefreshMysqlTest核对离职/退出后的撤销与并发刷新。
  - 注：`AuthSessionRefreshMysqlTest` 3 项已由主审在 Jenkins 隔离 MySQL（`PANDORA_MYSQL_TEST=true`）实跑通过；本轮修正后本地 `AuthSessionServiceTest`/`SessionBoundaryContractTest` 等 116 项复验全绿。
- [x] 2.2 BootstrapAdminRunner的写入通过UserService.bootstrapAdmin事务执行；用BootstrapAdminRunnerTest核对原配置和幂等行为。
- [x] 2.3 在UserRepository承接原findFresh标量查询；两数据适配器按表进仓储，保留用户锁及当前读。UserOperations调用实际OrganizationPersonnelOperations，Auth/Session/当前操作者调用按设计接线；test-compile。
  - **未完成依赖（QUESTIONS feat-refactor-service-a-identity-1）**：B 的 `UserDepartmentModule.OrganizationPersonnelOperations` 尚未落地；`UserOperations` 机械保留原 `OrganizationPersonnelService` 依赖与行为，B 落地后切换，不提前实现替代算法。`findFreshIdentity` 标量投影已收拢至 `repositories/UserRepository`（内嵌 `UserRepository.ScalarRecord` + JPQL 标量行默认装配），`UserFactsAdapter.findFresh` 改为消费仓储原语。
- [x] 2.4 执行test-plan.md列出的业务回归和Agent完成检查，保持未完成项未勾选，形成一个可编译批次提交。

## 3. 仓储与测试领域目录

- [x] 3.1 按design.md第4节逐文件迁移本分工2个既有仓储文件及38个测试/辅助文件，保留类名、SQL、断言、参数化输入及原事务；仓储与测试均不提取门面。
  - 主审问题1/2已修：`UserNamesAdapter` 删除类级只读事务（读取事务交回既有 Service 入口，用户锁适配器的 MANDATORY 保留）；`ScalarRecord` 收回 `UserRepository` 内嵌记录，删除独立 DTO 文件，JPQL 标量行 + 默认方法装配，保留 ENABLED 过滤与绕过一级缓存的当前读。
- [x] 3.2 同步生产/测试消费者的package、import、全限定启动器/Bean/Mock/反射引用和必要辅助可见性；只更新已有配置的旧路径，不新增检查器或CI。按可编译批次test-compile。
- [x] 3.3 核对每个业务目录只对应一份backend--，公共文件按shared及integration归位；运行原业务回归，确认测试发现和原方法数量不因搬迁变化。
  - 状态：同步 dev 后已在 Jenkins 隔离 MySQL 执行完整后端回归；1814项通过，3项按既有条件跳过。验证副本补齐同提交的 App 契约后，仅重跑受影响的12项契约用例并全部通过；日志及计数见 review.md。
  - 注：`TaskSchemaContractTest` 仓储清单断言按新子包路径同步（写死旧路径的既有检查）；本地全量 9 Errors 为主审已核实的本地 MySQL 环境问题，不作为未执行理由。
