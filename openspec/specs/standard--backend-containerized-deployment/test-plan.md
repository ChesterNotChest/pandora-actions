# standard--backend-containerized-deployment Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` means the named existing test/check was read and its declared assertions
match the mapping; `[ ]` means the test, mapping, or assertions are pending or unconfirmed.
Checkboxes do not record execution, pass/fail, or recency.

## Current Mapping

### Requirement: 单一容器承载服务端与管理端产物

#### Scenario: 全系统只有一个应用容器

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_single_application_container_and_no_frontend_server
- Assertion scope: `Jenkinsfile` 只有一条 `docker run -d --init --name pandora`，`deploy/init-ecs.sh` 只有一条数据库容器启动命令；没有 nginx/frontend/static 容器启动行。
- Coverage note: 静态编排检查，未在部署宿主枚举实际运行中的容器。

#### Scenario: 不存在独立的前端静态资源服务

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_single_application_container_and_no_frontend_server
- Assertion scope: 仓库部署文件与服务端 Dockerfile 均不启动 nginx 或独立前端静态资源容器；管理端产物只经应用 jar 托管。
- Coverage note: 只核对仓库内配置文件；远端独立任务配置是否漂移不在仓库可证明范围。

#### Scenario: 管理端与接口同源

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_single_application_container_and_no_frontend_server
- Assertion scope: `Jenkinsfile` 只为同一个应用容器发布一条 `-p $APP_PORT:8080`，Dockerfile 只复制 `app.jar`；没有第二个页面端口或前端容器。
- Coverage note: 静态配置证明同端口托管，未在浏览器中验证无跨域预检。

### Requirement: 镜像不包含构建工具链

#### Scenario: 镜像中不含构建工具

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_runtime_image_contains_only_the_application_jar
- Assertion scope: Dockerfile 基于 `eclipse-temurin:21-jre-alpine`，只复制 server jar；不出现 Maven/Gradle/Flutter/Dart/JDK/javac 工具名或包安装命令。
- Coverage note: 静态 Dockerfile 检查；未构建镜像后枚举文件系统。

#### Scenario: 镜像中不含客户端源码

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_runtime_image_contains_only_the_application_jar
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_single_application_container_and_no_frontend_server
- Assertion scope: Dockerfile 只 `COPY` `pandora_server/target/server-*.jar`，不复制 `pandora_actions`；管理端产物以 jar 内资源形式存在。
- Coverage note: 静态 Dockerfile 检查；未检查最终镜像层内容。

#### Scenario: 构建上下文经过收敛

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_runtime_image_contains_only_the_application_jar
- Assertion scope: `.dockerignore` 排除 `pandora_actions`、`pandora_server/src`、编译产物目录、`openspec`、`.cache`、`certs` 与 `.env*`。
- Coverage note: 静态忽略规则检查；未测量实际构建上下文大小。

### Requirement: 运行时配置经环境变量注入

#### Scenario: 镜像中不含凭据

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_runtime_configuration_and_secrets_are_injected
- Assertion scope: Dockerfile 没有 DB/SSL/AI 口令类 `ENV` 字面量；`.dockerignore` 排除 `.env*`、`.db-password`、`certs`；Jenkins 用 `--env-file` 与 `-e` 注入，`init-ecs.sh` 生成 root-only `.db-password`。
- Coverage note: 只核对仓库内镜像定义与部署文件；未扫描最终镜像层或运行中环境变量。

#### Scenario: 缺少必需配置时启动失败

- Test/check:
  - [ ] `planned runtime check: start the production image without DB_PASSWORD/DB_HOST and assert startup fails with a locating message`
- Assertion scope: 计划在缺少必需环境变量时启动最终镜像，断言启动失败并给出可定位原因，而不是空值静默连接。
- Coverage note: 当前没有容器启动失败路径的自动化检查；`application-prod.yml` 的无默认值配置不等于运行验证。

#### Scenario: 同一镜像可用于不同环境

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_runtime_configuration_and_secrets_are_injected
- Assertion scope: Jenkins 以 `-e DB_HOST/DB_USER/DB_NAME/DB_PASSWORD` 与 `--env-file` 注入环境差异，镜像定义不含环境值。
- Coverage note: 静态证明同一镜像的配置入口是环境变量；未用同一镜像实际启动两个环境。

### Requirement: 资源受限运行

#### Scenario: 容器设置了内存上限

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_resource_limits_swap_and_healthcheck
- Assertion scope: Jenkins 为应用容器传 `-m $APP_MEMORY`（768m），Dockerfile JVM 使用 `-XX:MaxRAMPercentage=70`；数据库容器也有独立 `-m "${DB_MEMORY}"`。
- Coverage note: 静态启动参数检查；未在 1.7GB 部署目标上测量 OOM 行为。

#### Scenario: 部署目标补充交换空间

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_resource_limits_swap_and_healthcheck
- Assertion scope: `init-ecs.sh` 在无 swap 时 `fallocate -l 2G /swapfile`、`mkswap`、`swapon` 并写入 fstab。
- Coverage note: 静态脚本检查；未在目标宿主执行。

### Requirement: 数据库不对公网暴露

#### Scenario: 数据库端口未映射到宿主机

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_database_is_not_published_and_uses_container_network
- Assertion scope: 数据库 `docker run` 命令没有 `-p 3306`；`init-ecs.sh` 还执行 `docker port` 并在发现端口时报告错误。
- Coverage note: 静态配置与脚本检查；未从公网实际扫描部署目标。

#### Scenario: 从公网无法访问数据库

- Test/check:
  - [ ] `deployment acceptance: attempt to connect to the database port from outside the deployment host`
- Assertion scope: 计划从系统外部尝试连接部署目标的数据库端口，断言连接失败。
- Coverage note: 需要真实部署目标与网络位置，仓库内静态配置不能证明公网不可达。

#### Scenario: 应用经容器网络访问数据库

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_database_is_not_published_and_uses_container_network
- Assertion scope: Jenkins 以 `--network $DOCKER_NET` 启动应用并设置 `DB_HOST=$DB_CONTAINER`，数据库容器使用同一 `pandora-net`，主机名是容器名而非地址或回环。
- Coverage note: 静态编排检查；未在运行容器内解析 DNS 或验证连接。

### Requirement: 数据持久化

#### Scenario: 重建容器后数据仍在

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_avatar_mounts
  - [ ] `runtime drill: remove and recreate the database container, then read existing rows`
- Assertion scope: 数据库容器使用命名卷 `pandora-mysql-data:/var/lib/mysql`，应用头像目录使用宿主 bind mount；计划执行删除/重建后的数据读取。
- Coverage note: 静态卷声明不能证明重建后数据仍在；删除并重建容器的持久化演练未执行。

### Requirement: 容器健康检查

#### Scenario: 镜像声明了健康检查

- Test/check:
  - [X] scripts/ci/tests/test_deployment_init.py::test_application_container_reaps_healthcheck_children
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_resource_limits_swap_and_healthcheck
- Assertion scope: 应用容器以 init 进程运行并回收健康检查子进程；Dockerfile 声明 `HEALTHCHECK`，目标为 `/actuator/health`，先试 HTTPS 再回退 HTTP。
- Coverage note: 只证明健康检查进程与定义存在；未在应用未就绪时观察容器状态转换。

#### Scenario: 应用未就绪时容器标记为不健康

- Test/check:
  - [ ] `runtime check: start the image with an unavailable dependency and observe unhealthy container state`
- Assertion scope: 计划在应用尚未完成启动或依赖不可用时轮询容器健康状态，断言其为不健康。
- Coverage note: 当前没有容器运行时健康状态测试；Dockerfile 的探测命令存在不等于未就绪时必然失败。

#### Scenario: 启动宽限期覆盖实际启动耗时

- Test/check:
  - [ ] `runtime measurement: measure startup through migration and compare it with --start-period=40s`
- Assertion scope: 计划测量含数据库迁移的实际启动耗时，并确认小于 `--start-period=40s`，启动期间不会误判。
- Coverage note: `--start-period=40s` 已配置，但没有测量真实启动耗时，不能宣称覆盖。



### Requirement: OSS 存储配置与环境隔离

#### Scenario: 外部配置决定 OSS 位置与角色凭证

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_oss_configuration_is_external_and_environment_isolated
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::bindsExternalTargetsAndRejectsInvalidConfiguration
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::refreshesCredentialsWithoutFallbackOrSecretLogs
- Assertion scope: 应用配置只从环境变量读取 Bucket、Region、前缀、Endpoint 和凭证模式；Jenkins 以非 root 用户及无代理变量启动应用，源码与 Jenkins 不写实际 Bucket 或角色名；配置缺失、非法 Endpoint 或凭证不可用时初始化失败，临时凭证可刷新且日志不记录密钥或签名。
- Coverage note: 未检查文件系统写入；部署契约覆盖静态文件和环境变量形状；真实 ECS RAM 角色获取与私有 OSS 内网访问未在本轮执行，由部署验收覆盖。

### Requirement: OSS 容器接入、清退与恢复说明可执行

#### Scenario: 旧列与挂载完全退役

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::freshAndLegacySchemasUseOnlyObjectKey
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_local_avatar_storage_is_retired
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_no_avatar_mounts
- Assertion scope: 空库和存量头像库升级后新列 null、旧列消失、其他用户字段与业务表保留；Docker、Jenkins、init、env 无旧头像配置、旧挂载或备份目录；HealthEndpointDatabaseDownTest 等不再设置 pandora.avatar.storage-root。
- Coverage note: 迁移由真实 MySQL 测试验证；Docker、Jenkins、init、env 由静态部署契约验证，未实际启动容器或执行云端恢复。
