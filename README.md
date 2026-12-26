# Pandora Actions

Pandora Actions 是面向团队的任务与客户管理系统。员工使用 Android 应用处理任务、跟进客户、记录工作，管理员通过 Web 后台管理组织、人员和劳动合同。

[部署指南](#docker-部署) · [接口文档](pandora_server/openapi.json) · [功能规格](openspec/README.md) · [测试与构建](scripts/ci/README.md)

## 主要功能

| 模块 | 功能 |
| --- | --- |
| 任务协作 | 分派、审核、交接和验收任务，通过日历查看排期，追踪任务变更 |
| 客户管理 | 批量导入客户，按字段和期限授权，在时间轴上查看跟进记录 |
| 人员与合同 | 管理部门、团队和员工，办理入职与离职，识别合同信息并提醒到期 |
| 工作日志 | 记录每日工作、关联任务，借助 AI 生成个人工作分析和建议 |

## 项目结构

| 目录 | 说明 |
| --- | --- |
| [pandora_actions](pandora_actions/) | Flutter 客户端，包含 Android 员工端和 Web 管理端 |
| [pandora_server](pandora_server/) | Spring Boot 服务端，使用 MySQL 存储业务数据，使用 Flyway 管理数据库迁移 |
| [scripts](scripts/) · [deploy](deploy/) | 构建、检查和部署脚本 |
| [openspec](openspec/) | 功能规格、测试计划和变更记录 |

## Docker 部署

Web 管理端和业务 API 由同一个 Docker 容器提供。部署前请准备 Docker、MySQL 8.4 和阿里云 OSS 存储桶。以下命令在仓库根目录的 Linux Bash 环境中执行。

### 1. 准备构建产物

先构建管理端，再将 Web 静态资源打入服务端 JAR。[Dockerfile](Dockerfile) 直接使用 `pandora_server/target/server-*.jar`。

> **可选**　使用 Jenkins 的团队可参考 [Jenkinsfile](Jenkinsfile) 自动完成构建和测试。将生成的 JAR 放入上述目录后，直接进入第 2 步。

手动构建请准备 JDK 17、Flutter 3.47 和 Python 3.10 或更高版本。建议在 Python 虚拟环境中执行以下命令。

```bash
python -m pip install -r scripts/web-font-requirements.txt
python scripts/ci/run_checks.py frontend-build
(cd pandora_server && ./mvnw -B clean package -DskipTests)
```

### 2. 构建镜像并配置环境

```bash
docker build -t pandora-actions .
cp -n .env.example .env
```

编辑 `.env`，完整配置见[环境变量示例](.env.example)和[服务端配置](pandora_server/src/resources/application.yml)。

| 用途 | 配置 |
| --- | --- |
| 数据库 | 填写 `DB_*`，确保容器能通过 `DB_HOST` 连接 MySQL。 |
| 对象存储 | 按示例填写 `OSS_*`，选择 STS 临时凭据或 ECS 实例角色。通过公网访问时设置 `OSS_USE_INTERNAL_ENDPOINT=false`。 |
| 员工入职与合同 | 上传首份合同前配置 `EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY`，使用至少 32 字节的随机密钥。 |
| 可选服务 | 按需配置 AI 分析与合同识别、移动推送、邮件和短信。 |

### 3. 初始化数据库

首次部署时，按 `.env` 中的库名创建字符集为 `utf8mb4` 的空数据库，授予应用账号迁移权限。启动服务前，依次执行基线迁移、组织归属预检和后续迁移。

<details>
<summary>展开空库初始化命令</summary>

空库使用空的归属决策文件 `{}`。已有业务数据的数据库需要根据[预检脚本](pandora_server/scripts/legacy-affiliation-preflight.py)准备实际归属决策。

```bash
(
  set -e
  run_migration() {
    docker run --rm --env-file .env --entrypoint java pandora-actions \
      -Dloader.main=com.pandora.server.OrganizationMigrationCli -cp /app/app.jar \
      org.springframework.boot.loader.launch.PropertiesLauncher "$1"
  }
  run_migration baseline
  docker run --rm --env-file .env -v "$PWD/pandora_server/scripts:/migration:ro" \
    python:3.12-slim sh -ec '
      pip install -q -r /migration/legacy-affiliation-requirements.txt
      echo "{}" > /tmp/decisions.json
      python /migration/legacy-affiliation-preflight.py --decisions /tmp/decisions.json'
  run_migration migrate
)
```

</details>

### 4. 启动服务

```bash
docker run -d --name pandora-actions --init --memory=1g --env-file .env \
  -p 127.0.0.1:8080:8080 pandora-actions
```

首次打开[管理端](http://localhost:8080/admins/)时，使用项目维护者提供的设置码注册管理员。通过[健康检查](http://localhost:8080/actuator/health)查看服务状态，或在 [Swagger UI](http://localhost:8080/swagger-ui.html) 浏览接口。

示例将端口绑定到本机。手机访问时，请将端口映射到设备可达的地址。生产环境使用 `prod` 配置并挂载 TLS 证书，详见[容器部署说明](openspec/specs/standard--backend-containerized-deployment/spec.md)。

## Android 客户端

准备好 Flutter 和 Android SDK 后，在仓库根目录的 `local-defines.json` 中将 `PANDORA_API_BASE_URL` 设为手机可访问的服务根地址。构建完成后，在 `outputs/` 目录获取 APK。

```bash
python scripts/build-field-apk.py --dart-define-from-file="$PWD/local-defines.json"
```

## 开发与测试

- [开发环境与检查命令](scripts/ci/README.md) · [接口契约](openspec/specs/standard--backend-api-contract/spec.md)
- [安全测试](security/README.md) · [性能测试](performance/README.md) · [变更记录](openspec/changes/README.md)
