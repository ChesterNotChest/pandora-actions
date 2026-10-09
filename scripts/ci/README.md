# CI 检查

Actions 提供合入前回归；Jenkins 负责构建与部署，并复用相同检查入口。共享脚本要求 Python 3.10 以上、Node 22、OpenSpec 1.14.1、JDK 17 以上和 Flutter 3.47.5；Actions 固定 Python 3.12 / JDK 17。Windows 调用现有 Bash 脚本时使用 Git Bash。

```sh
npm install --global @fission-ai/openspec@1.14.1
python scripts/ci/run_checks.py specs
python scripts/ci/run_checks.py infrastructure
python scripts/ci/run_checks.py backend
python scripts/ci/run_checks.py frontend
python scripts/ci/run_checks.py frontend-build
```

Java 使用 JUnit（Spring Boot 测试依赖已提供），Maven `verify` 执行测试并生成 JaCoCo HTML/XML；Flutter 使用 `flutter test --coverage`。覆盖率不是测试用例，也不证明需求正确。基线见 [coverage-baseline.json](coverage-baseline.json)，来自现有测试实际执行，初期只报告变化，不阻断百分比下降；缺失、损坏、没有可测行的报告仍然失败。Java 统计编译的应用类；Flutter 统计 LCOV 中实际被采集的生产文件，不宣称包含全仓未执行文件。Flutter 未开启分支采集，因此分支指标显示未采集；生成目录、`.g.dart` 和 `.freezed.dart` 排除，普通业务文件不排除。

报告位置：

- Java：`pandora_server/target/site/jacoco/index.html`、`jacoco.xml` 和 `target/surefire-reports/`。
- Flutter：`pandora_actions/coverage/lcov.info`。
- 汇总：`.ci-artifacts/backend-coverage.json`、`frontend-coverage.json`，Actions 的 job summary 同时展示相对基线变化。

更新基线应先运行两个测试入口，再运行以下命令，将真实结果连同来源版本和范围说明一起评审；不自动改基线以消除下降。

```sh
python scripts/ci/report_coverage.py --jacoco pandora_server/target/site/jacoco/jacoco.xml --lcov pandora_actions/coverage/lcov.info --output .ci-artifacts/coverage.json
```

## 契约链路

Actions 自动准备 MySQL 8.4 的独立 `pandora_ci` 数据库。数据库是临时测试服务，空口令不属于部署凭据。Jenkins 不要求嵌套 Docker，不向部署数据库运行契约测试。

本地可准备同样的临时服务（端口按环境调整）：

```sh
docker run -d --name pandora-ci-contract -e MYSQL_ALLOW_EMPTY_PASSWORD=yes -e MYSQL_DATABASE=pandora_ci -e MYSQL_ROOT_HOST=% -p 127.0.0.1:13306:3306 mysql:8.4
export CI_DB_HOST=127.0.0.1 CI_DB_PORT=13306 CI_DB_NAME=pandora_ci CI_DB_USER=root CI_DB_PASSWORD=''
python scripts/ci/run_checks.py contract
docker rm -f pandora-ci-contract
```

PowerShell 用 `$env:CI_DB_HOST='127.0.0.1'` 等形式设置；Windows 不保留空环境变量，缺失 `CI_DB_PASSWORD` 视为独立测试库空口令，不会借用 `DB_PASSWORD`。另外四项必须显式设置，库名只允许 `pandora_ci` 或 `pandora_ci_<suffix>`。

检查会打包服务端、使用 test profile 启动自己管理的 Java 进程，禁用 `.env` 导入，在健康检查通过后请求 `/v3/api-docs`，忽略随环境变化的顶层 servers，并比较服务端契约和客户端输入。随后重新生成客户端、静态分析产物并检查版本化产物漂移。成功和失败都会停止自己启动的服务；日志和实际契约保存到 `.ci-artifacts/`。

接口变更后，使用同样的测试数据库执行 `python scripts/ci/check_contract.py --refresh`，评审并提交两个契约快照、生成文件及依赖锁文件。`--refresh` 是主动更新操作，CI 永远不使用。生成的 Dart 代码不得手工修改。目录内的 `analysis_options.yaml` 是入库的分析配置：仅对生成物忽略生成器在空契约下留下的未使用 import，URI 与类型错误仍会失败。空契约也必须完成生成和分析，不跳过链路。

## PR 描述和仓库规则

模板见 [.github/pull_request_template.md](../../.github/pull_request_template.md)。NEW/FIX 至少一栏有有效条目；不适用的栏可以省略或填“无”。验证说明、通过率和 COMING 均不必填写，也不要求放在末尾。执行结果由 Actions 检查提供，正文可以按需补充验证信息。标题不受 commit hook 的条目格式约束。

```sh
python scripts/ci/check_pr.py --body-file /path/to/pr-body.md
```

PR 格式检查从 base 版本读取校验脚本，只将 PR 正文作为事件 JSON 数据解析，不把文本插入 shell。回归监听 PR 代码更新、master push 和手动运行；PR 正文编辑仅重跑格式检查。检查失败、取消、跳过都会使 `quality-gate` 失败。本轮未定义 merge queue 的 PR 元数据校验策略，启用该功能应另补对应事件，避免必需检查一直等待。

推送后应先确认首次 Actions 结果，再在 GitHub 仓库 ruleset/branch protection 中把 **quality-gate** 和 **pr-format** 配成必需检查。Workflow 文件本身不会启用分支保护；远端配置不属于本地提交。采用单个汇总门禁时，不必再将四个分任务重复列为必需检查。

Jenkins 节点必须具备上述工具链；其规格命令通过固定版本 `npm exec` 提供 OpenSpec。`ci/Dockerfile` 已补 Python、固定 Node 22.23.3（校验官方 SHA256）和 junit 插件，仍然自足，不含 COPY/ADD，也不要求容器守护进程。现有 Jenkins 镜像必须按该文件重建后再启用新 Jenkinsfile；重建前备份并保留 `/root/jenkins_home`，否则 job 和凭据会丢失。替换正在运行的 Jenkins 属于独立上线步骤，本轮没有重启服务或修改 job 配置。

Actions 没有部署密钥，不触发 Jenkins 部署。上传报告保留 7–14 天，无外部覆盖率服务账号要求。
