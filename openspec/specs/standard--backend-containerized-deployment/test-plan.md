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

### Requirement: 头像存储 root 可配置且跨发布持久化

#### Scenario: 发布不丢头像

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_avatar_mounts
  - [ ] `runtime drill: rebuild the app container and read an existing avatar through its DB path`
- Assertion scope: 宿主头像目录 `/srv/pandora/avatars` 位于发布目录 `/opt/pandora` 之外，Jenkins 以 bind mount 挂载且只 `mkdir/chown/chmod`，不递归删除；计划做一次发布替换后的头像读取。
- Coverage note: 静态挂载与脚本检查；未实际重建容器并读取既有头像。

#### Scenario: dev/master 隔离

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_avatar_storage_is_environment_isolated
- Assertion scope: Jenkins 按 `BRANCH_NAME` 选择 `dev`/`master` 子目录，`init-ecs.sh` 同时创建两个不同目录并各自 bind mount。
- Coverage note: 静态目录选择与创建检查；未在同一宿主同时启动 dev/master 验证互不读写。

#### Scenario: 目录不可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarStorageTest.java::rootCannotBeCreatedFailsWithoutFallback
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::storageWriteFailureKeepsOldAvatar
  - [ ] `planned test: existing root is not writable by the running user, and no temp fallback is used`
- Assertion scope: root 路径被普通文件占用、无法创建目录时，`AvatarStorage` 构造抛出 `IllegalStateException` 并保留该文件，不回退到工作区或临时目录；存储写入异常时旧头像和旧路径保持不变。
- Coverage note: 覆盖“root 不存在/不可创建”的 fail-fast 路径；运行用户对已存在目录无写权限（`Files.isWritable=false`）的权限场景未在跨平台测试中覆盖。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

#### Scenario: 首次部署创建目录

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_avatar_mounts
- Assertion scope: `init-ecs.sh` 为 dev/master 执行 `mkdir -p`、`chown 100:101`、`chmod 700`；Dockerfile 内路径与 Jenkins bind mount 一致。
- Coverage note: 静态脚本检查；未在目标宿主执行并验证容器挂载成功。

#### Scenario: 重复部署

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_avatar_mounts
- Assertion scope: `init-ecs.sh` 与 `Jenkinsfile` 对头像目录只做创建/校正权限，不含针对头像目录的 `rm -rf`；Jenkinsfile 的其他清理只指向 staging 目录与旧 jar。
- Coverage note: 静态脚本检查；未在已有头像文件上重复执行验证内容不变。

#### Scenario: 备份与恢复

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_avatar_mounts
- Assertion scope: `deploy/avatar-storage.md` 要求数据库与头像目录成对备份，恢复时先还原目录与属主权限，再启动应用；文档包含 `chown -R 100:101` 与 `chmod -R u=rwX,g=,o=`。
- Coverage note: 文档级检查；未执行备份/恢复演练或一致性校验。
