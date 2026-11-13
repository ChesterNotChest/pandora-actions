# standard--backend-containerized-deployment Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` means the named existing test/check was read and its declared assertions
match the mapping; `[ ]` means the test, mapping, or assertions are pending or unconfirmed.
Checkboxes do not record execution, pass/fail, or recency.

## Current Mapping

### Requirement: 头像存储 root 可配置且跨发布持久化

#### Scenario: 发布不丢头像

- Test/check:
  - [ ] rg -n 'AVATAR_STORAGE_ROOT|/srv/pandora/avatars|avatar_dir' Dockerfile Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置声明容器内 `/var/lib/pandora/avatars`、宿主持久目录和 bind mount；未验证实际容器重启后文件仍在。
- Coverage note: 无自动化容器/卷持久化测试；本场景不能仅凭静态文件宣称通过。

#### Scenario: dev/master 隔离

- Test/check:
  - [ ] rg -n 'avatars/(dev|master)|avatar_dir' Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置把 dev/master 映射到 `/srv/pandora/avatars/dev` 和 `/srv/pandora/avatars/master`；未执行双环境运行验证。
- Coverage note: 无运行时隔离测试。

#### Scenario: 目录不可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::storageWriteFailureKeepsOldAvatar
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::unwritableRootFailsWithoutTempFallback（planned, 未创建）
- Assertion scope: 存储写入异常时旧头像和旧路径保持不变；服务层不会把异常当成成功。
- Coverage note: 只覆盖写入阶段异常，没有覆盖 root 不存在/不可创建、运行用户无权限或“禁止回退临时目录”的配置层行为。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

#### Scenario: 首次部署创建目录

- Test/check:
  - [ ] rg -n 'mkdir -p|chown 100:101|chmod 700' deploy/init-ecs.sh
- Assertion scope: 脚本静态包含创建 dev/master 目录并设置属主/权限；未在目标宿主执行。
- Coverage note: 无脚本执行或目录权限验收测试。

#### Scenario: 重复部署

- Test/check:
  - [ ] rg -n 'mkdir -p|chown|chmod|rm -rf' deploy/init-ecs.sh Jenkinsfile
- Assertion scope: 脚本只创建/校正目录，不含递归删除；未在已有头像文件上执行验证。
- Coverage note: 无“已有文件内容不变”的执行证据。

#### Scenario: 备份与恢复

- Test/check:
  - [ ] rg -n '备份|恢复|avatars-backup|chown -R' deploy/avatar-storage.md deploy/init-ecs.sh
- Assertion scope: 文档要求数据库与头像目录成对备份、恢复目录权限后再启动；未执行备份/恢复演练。
- Coverage note: 仅文档级证据；没有恢复流程或一致性校验测试。

### Requirement: 单一容器承载服务端与管理端产物

#### Scenario: 全系统只有一个应用容器

- Test/check:
  - [ ] `rg -n 'services:|container_name' deploy/docker-compose.yml`（静态检查，未执行）
- Assertion scope: 编排只声明一个应用容器；未在真实宿主验证。
- Coverage note: 部署编排属静态证据，无容器运行时测试。

#### Scenario: 不存在独立的前端静态资源服务

- Test/check:
  - [ ] `rg -n 'nginx|frontend|static' deploy/docker-compose.yml Dockerfile`（静态检查，未执行）
- Assertion scope: 没有独立前端静态资源服务；管理端产物由应用容器托管。

#### Scenario: 管理端与接口同源

- Test/check:
  - [ ] `rg -n '/admins|admin_web|static' Dockerfile deploy`（静态检查，未执行）
- Assertion scope: 管理端页面与 API 由同一应用进程提供，同源访问。

### Requirement: 镜像不包含构建工具链

#### Scenario: 镜像中不含构建工具

- Test/check:
  - [ ] `rg -n 'maven|gradle|flutter|jdk' Dockerfile`（静态检查，未执行）
- Assertion scope: 运行镜像只含 JRE 与产物，不含编译工具链。

#### Scenario: 镜像中不含客户端源码

- Test/check:
  - [ ] `rg -n 'COPY' Dockerfile`（静态检查，未执行）
- Assertion scope: 只复制构建产物，不复制客户端源码。

#### Scenario: 构建上下文经过收敛

- Test/check:
  - [ ] `.dockerignore` 内容核对（静态检查，未执行）
- Assertion scope: 构建上下文排除源码、测试与本地缓存。

### Requirement: 运行时配置经环境变量注入

#### Scenario: 镜像中不含凭据

- Test/check:
  - [ ] `rg -n 'PASSWORD|SECRET|TOKEN' Dockerfile deploy`（静态检查，未执行）
- Assertion scope: 镜像与编排不含明文凭据，凭据由运行环境注入。

#### Scenario: 缺少必需配置时启动失败

- Test/check:
  - [ ] 无自动化检查
- Assertion scope: 暂无。
- Coverage note: 缺少必需环境变量时的启动失败由框架行为决定，仓库没有对应用例。

#### Scenario: 同一镜像可用于不同环境

- Test/check:
  - [ ] `rg -n 'DB_HOST|DB_PORT|DB_NAME' deploy Jenkinsfile`（静态检查，未执行）
- Assertion scope: 环境差异只通过环境变量注入，镜像本身不区分环境。

### Requirement: 资源受限运行

#### Scenario: 容器设置了内存上限

- Test/check:
  - [ ] `rg -n 'mem_limit|memory' deploy/docker-compose.yml`（静态检查，未执行）
- Assertion scope: 应用容器声明内存上限。

#### Scenario: 部署目标补充交换空间

- Test/check:
  - [ ] `rg -n 'swap' deploy/init-ecs.sh`（静态检查，未执行）
- Assertion scope: 部署脚本为内存受限目标补充交换空间。

### Requirement: 数据库不对公网暴露

#### Scenario: 数据库端口未映射到宿主机

- Test/check:
  - [ ] `rg -n '3306|ports' deploy/docker-compose.yml`（静态检查，未执行）
- Assertion scope: MySQL 端口不映射到宿主机。

#### Scenario: 从公网无法访问数据库

- Test/check:
  - [ ] 部署验收，无自动化检查
- Assertion scope: 暂无。

#### Scenario: 应用经容器网络访问数据库

- Test/check:
  - [ ] `rg -n 'DB_HOST|mysql' deploy/docker-compose.yml`（静态检查，未执行）
- Assertion scope: 应用通过容器网络内的服务名访问数据库。

### Requirement: 数据持久化

#### Scenario: 重建容器后数据仍在

- Test/check:
  - [ ] `rg -n 'volumes|/var/lib/mysql' deploy/docker-compose.yml`（静态检查，未执行）
- Assertion scope: 数据库与应用数据目录使用命名卷或宿主目录，重建容器不丢数据。
- Coverage note: 未执行重建容器的持久化演练。

### Requirement: 容器健康检查

#### Scenario: 镜像声明了健康检查

- Test/check:
  - [X] scripts/ci/tests/test_deployment_init.py::test_application_container_reaps_healthcheck_children
- Assertion scope: 应用容器以 init 进程运行并正确回收健康检查子进程，证明镜像声明的健康检查真实执行。
- Coverage note: 只证明健康检查进程被回收，未断言探测端点与就绪判据。

#### Scenario: 应用未就绪时容器标记为不健康

- Test/check:
  - [ ] `rg -n 'healthcheck|HEALTHCHECK' Dockerfile deploy`（静态检查，未执行）
- Assertion scope: 健康检查以应用就绪为判据，未就绪时不返回健康。

#### Scenario: 启动宽限期覆盖实际启动耗时

- Test/check:
  - [ ] `rg -n 'start_period|start-period' Dockerfile deploy`（静态检查，未执行）
- Assertion scope: 宽限期大于实际启动耗时。
