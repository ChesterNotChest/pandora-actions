# Tasks

## 1. 共享 OSS 能力

- [ ] 1.1 按 design D1/D3 在 `services/shared/oss/` 新增两份实现文件，锁定官方 OSS/凭证依赖，绑定外部配置、明确凭证模式和客户端生命周期；新增并运行 `OssStorageConfigurationTest`。对齐 `standard--backend-object-storage / 存储位置和凭证由环境提供 / 外部配置决定目标、临时凭证刷新及失败`，验证无实际部署值硬编码、无身份及本地回退。
- [ ] 1.2 实现新 Key PUT、可关闭 GET、幂等 DELETE、受管 Key 校验与内部错误分类；新增并运行 `OssStorageTest` 的往返、边界、碰撞和故障测试。对齐 `standard--backend-object-storage / 对象命名空间按环境隔离 / 跨环境及非法 Key 被拒、Key 冲突不覆盖不误删`，以及 `存储错误保留可判别语义 / 缺失与故障分离、幂等删除与上传结果不明`，禁止把 AccessDenied/超时当 NoSuchKey。
- [ ] 1.3 补齐连接复用、响应流释放、总预算内重试及有限分页元信息枚举，运行对应 `OssStorageTest`。对齐 `standard--backend-object-storage / 客户端与请求资源有明确生命周期 / 连续请求释放流并复用连接、存储不可用时有界失败` 和 `清理枚举仅返回受限对象元信息 / 分页清理不扫描其他用途`，不增加文件浏览接口。
- [ ] 1.4 增加 Bucket 版本状态部署预检与隔离真实 OSS 往返测试；运行 `OssStorageConfigurationTest::rejectsEnabledSuspendedOrUnknownVersioning`、`OssStorageLiveTest::roleCredentialsRoundTripPrivateObjects`。对齐 `standard--backend-object-storage / 对象命名空间按环境隔离 / 版本控制前提不满足` 与 `standard--backend-containerized-deployment / OSS 容器接入、清退与恢复说明可执行 / 容器临时凭证与对象往返`，只使用测试前缀并清理测试对象，不自动修改云策略。

## 2. 用户头像改用对象引用

- [ ] 2.1 同步实施时最新迁移序列后，追加 DROP `avatar_path`、ADD nullable `avatar_object_key` 的迁移；更新 `User`、用户列表投影、`UserListRow`、装配及所有相关 fixture。新增并运行真实 MySQL 的 `AvatarObjectKeyMigrationMysqlTest`，对齐 `backend--user / 用户头像路径由服务端生成并持久化 / 未设置头像` 与部署的 `旧列与挂载完全退役`；空库和旧头像库均验证，不复制旧引用、不重置其他业务数据、不改历史迁移。
- [ ] 2.2 用 `AvatarObjectKeys` 替换 `AvatarPaths`，统一对象 Key、归属及版本 URL；改写并运行 `AvatarObjectKeysTest`、相关 `UserControllerTest`。对齐 `backend--user / 用户头像路径由服务端生成并持久化 / 本人首次上传生成受控路径、客户端不能提交路径`，保证外部 API 与 avatarUrl 形状不变，不留旧 Path/root 方法。
- [ ] 2.3 将 `AvatarService` 接到共享存储，保持入口真实图片准入、权限及受控读取；改写并运行 `AvatarServiceTest`、`AvatarHttpTest`，覆盖 `backend--user / 本人头像上传与图片校验 / PNG/JPEG 合法上传、超过 2 MiB、伪 MIME、GIF 与不可解码文件、尺寸过小或过大、上传不存在审核态`，以及 `头像读取服从用户可见权限` 下全部场景。格式规则仍在 Service/领域辅助类，公共层用第二种合法内容测试确认不绑定头像。
- [ ] 2.4 实现持用户锁的替换和明确回滚/提交成功/提交未知三类处理，新增并运行 `AvatarOssMysqlTest` 的保存、flush、实际提交失败、PUT 丢响应、Key 冲突、删旧失败和双连接竞争用例。对齐 `backend--user / 头像替换失败保留旧值并补偿文件` 下全部场景，以及 `本人头像上传与图片校验 / PNG/JPEG 合法上传` 的提交后立即可读断言；移除无事务调用的测试专用生产分支，不靠模拟回调替代真实事务验证。
- [ ] 2.5 实现 `AvatarCleanupService` 与 `UserModule/AvatarObjectCleanup` 的有界扫描、宽限期和逐对象独立持锁核实，新增并运行真实 MySQL 清理/竞争/故障测试。对齐 `backend--user / 头像无引用对象可在退出后恢复清理 / 崩溃与补偿失败后回收、清理不干扰在途替换、未知命名与其他业务对象保留`，以及 `standard--backend-object-storage / 清理枚举仅返回受限对象元信息 / 枚举失败不执行猜测删除`；不建立文件表、不用内存队列或日志充当持久恢复依据。

## 3. 部署、文档与本地能力清退

- [ ] 3.1 删除 `UserModule/AvatarStorage` 与仅服务旧磁盘语义的测试/装配；清理应用配置、根 `.env.example`、根 Dockerfile、Jenkinsfile、`deploy/init-ecs.sh`、测试属性和专属 gitignore 条目，逐项覆盖 design D7 的目录、挂载、旧备份提示与旧文档引用。更新并运行既有 `scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_local_avatar_storage_is_retired`，对齐 `standard--backend-containerized-deployment / OSS 容器接入、清退与恢复说明可执行 / 旧列与挂载完全退役`；不得新增本地驱动、兼容字段或对 SPEC 的检查器。
- [ ] 3.2 接通环境外置 OSS 配置、dev/master 命名空间重叠拒绝及容器角色/无代理访问；更新并运行既有部署测试及 `OssStorageConfigurationTest::rejectsOverlappingEnvironmentTargets`。对齐 `standard--backend-containerized-deployment / OSS 存储配置与环境隔离 / dev 与 master 隔离`，保证 Endpoint、Bucket、Role 等无真实值入库，独立迁移仍在应用开放前执行。
- [ ] 3.3 用 `deploy/oss-storage.md` 替换现行本地存储说明，并同步根环境样例和初始化提示；写明角色、权限、未启用版本控制、容器配置、数据库/对象配对备份恢复与新 schema 二进制约束。通过 `AvatarOssContainerTest::restoredDatabaseAndObjectsResolveSameAvatar` 执行文档中的隔离恢复流程，对齐 `standard--backend-containerized-deployment / OSS 容器接入、清退与恢复说明可执行 / 数据与对象共同恢复`，不保留旧部署入口或自动删宿主目录。
- [ ] 3.4 新增并运行 `tests/integration/AvatarOssContainerTest`：同应用 UID/网络/角色的候选容器往返、重建后读取，以及 PUT 后/提交后终止容器并重启清理。对齐 `standard--backend-containerized-deployment / OSS 存储配置与环境隔离 / 发布不丢对象头像`、`OSS 容器接入、清退与恢复说明可执行 / 容器临时凭证与对象往返` 和 `backend--user / 头像无引用对象可在退出后恢复清理 / 崩溃与补偿失败后回收`；测试仅操作隔离库和专用前缀，失败不降级认证或跳过验证。

## 4. 整体验证

- [ ] 4.1 按 test-plan 的全部 39 个场景确认 54 条映射所需断言，运行相关公共/用户单元、HTTP、真实 MySQL、真实 OSS 与容器测试及既有 `python scripts/ci/run_checks.py backend`、受影响的部署测试；核对用户详情/列表、头像上传读取及 OpenAPI 响应无 Key 或签名泄露。覆盖 `backend--user / 头像读取服从用户可见权限 / 有查看权限的同事读取` 和 `standard--backend-object-storage / 对象存取与业务文件准入分责 / 不同业务使用同一存储能力` 等完整矩阵。结果保留在既有日志/CI，缺环境明确留待执行，不以跳过当通过，不新增 SPEC 检查脚本或改变无关验证能力。

## Workflow follow-up

- 实施完成后使用官方 verify 流程审查实现，再同步主规格和相应 Anvil test-plan sidecar，完成后归档；本轮仅交付计划，不同步主规格、不归档未实现内容。
- 若实施需要改变需求、设计决策或场景/测试定位及断言，先更新本计划并重新独立审查，不为匹配实现而削弱测试。
