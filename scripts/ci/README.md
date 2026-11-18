# CI 检查

Actions 提供合入前回归；Jenkins 负责构建与部署，并复用相同检查入口。共享脚本要求 Python 3.10 以上、Node 22、OpenSpec 1.14.1、JDK 17 以上和 Flutter 3.47.5；Actions 固定 Python 3.12 / JDK 17。Windows 调用现有 Bash 脚本时使用 Git Bash。

Windows 推荐使用下列共享入口：Web 构建自动传入当前 Python 与所选 Flutter 附带 Dart，避免 `python3` 系统占位程序或不同 SDK 混用。直接调用 `scripts/build-admin-web.sh` 时，请显式设置可用的 `PYTHON_BIN`；`PYTHON_BIN`／`DART_BIN` 的显式配置会被保留。

```sh
npm install --global @fission-ai/openspec@1.14.1
python scripts/ci/run_checks.py specs
python scripts/ci/run_checks.py infrastructure
python scripts/ci/run_checks.py backend
python scripts/ci/run_checks.py frontend
python scripts/ci/run_checks.py frontend-build
python scripts/ci/run_checks.py frontend-android-plugin
```

员工端 APK 使用 `python scripts/build-field-apk.py` 构建；它先执行官方 `flutter pub get` 生成注册表，再校验注册表与构建后的实际 APK，两步任一失败都会阻止交付。`frontend-android-plugin` 是 CI 中的注册表门禁（Linux runner 无 Windows symlink 限制）。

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

接口变更后，使用同样的测试数据库执行 `python scripts/ci/check_contract.py --refresh`，评审并提交两个契约快照、生成文件及依赖锁文件。`--refresh` 是主动更新操作，自动回归门禁永远不使用；手动运行时，独立的生成作业可以使用它提供待提交产物，但不能使原门禁跳过漂移。生成的 Dart 代码不得手工修改。目录内的 `analysis_options.yaml` 由入库模板 `pandora_actions/tool/templates/generated_analysis_options.yaml` 原样复制：仅对生成物忽略生成器在空契约下留下的未使用 import，URI 与类型错误仍会失败。空契约也必须完成生成和分析，不跳过链路。

契约生成工具的实施历史见 [improve-contract-generation 归档](../../openspec/changes/archive/2026-10-20-improve-contract-generation/tasks.md)；当前合同见 [API 契约规范](../../openspec/specs/standard--backend-api-contract/spec.md)。

### 本机生成器故障时取回 CI 产物

先将最新 `dev` 合入自己的业务分支，解决源码冲突并推送。刷新从该分支的服务端实现重新导出完整契约；多个模块整合后不能拿其中一个分支的 JSON 覆盖完整契约。

```sh
git fetch origin
git merge origin/dev
git push
gh workflow run ci.yml --ref <自己的业务分支>
gh run list --workflow ci.yml --branch <自己的业务分支> --limit 5
```

当前仓库默认分支是 `master`，所以复用已存在的 Regression 手动入口，不依赖新工作流先进入默认分支。手动运行增加独立的 `refresh-client / generate-client-artifact` 作业；自动 PR 回归不运行这个刷新作业，也不改写原 `contract` 门禁。修改生成工具的 PR 另外自动验证同一刷新流程。

生成作业在 Ubuntu 24.04、Flutter 3.47.5、JDK 17 和独立 MySQL 8.4 中执行，重新生成后再生成一次比对；只在全部成功时上传 `api-client-<实际源码SHA>`。产物保留七天，包含两份契约、完整生成目录及 `.ci-artifacts/client-generation.json`，后者记录实际源码 SHA、运行链接、Flutter/Dart 版本、输入配置/锁文件及输出文件摘要。不会自动提交、合并或部署。

确认所选运行和分支 HEAD 对应后，下载到仓库外的空目录，先查看清单：

```sh
gh run download <运行ID> --name api-client-<实际源码SHA> --dir <仓库外空目录>
git rev-parse HEAD
```

清单的 `sourceCommit` 必须与本机业务分支当前 HEAD 一致；不一致就重新生成，不跳过来源检查。将产物的 `pandora_server/`、`pandora_actions/` 和 `.ci-artifacts/` 按相对路径放回本机仓库。对照清单移除旧生成目录内已不在产物中的文件，保留清单内文件；随后验证：

```sh
python scripts/ci/client_artifact.py --check
git diff -- pandora_server/openapi.json pandora_actions/openapi/openapi.json pandora_actions/lib/core/api/generated
git add pandora_server/openapi.json pandora_actions/openapi/openapi.json pandora_actions/lib/core/api/generated
git commit -m '- AMEND 同步接口契约与共享客户端生成物'
git push
```

校验只需 Python 与 Git，本机 Dart 编译器故障不影响检查文件摘要；源码提交、配置、缺失/多余/修改的生成文件不一致均失败。输入配置摘要先将 CRLF 规范化为 LF，兼容 Windows 的 Git 文本检出；生成产物仍按原始字节校验，取回后先校验再提交。PR 上的工具验证检出的是合并 SHA，不能当作业务分支 HEAD 的可直接取回产物，应按上面命令对业务分支手动运行。

手动运行中原 `contract` 仍可能因为缺少生成物提交而失败，这是预期的漂移反馈；取回提交后由普通 PR 回归重验，不能用刷新作业的绿色代替 required checks。暂缓页面 API 适配不豁免派生文件同步，生成客户端也不要求立即将其接入页面。

## PR 描述和仓库规则

模板见 [.github/pull_request_template.md](../../.github/pull_request_template.md)。NEW/FIX 至少一栏有有效条目；不适用的栏可以省略或填“无”。验证说明、通过率和 COMING 均不必填写，也不要求放在末尾。执行结果由 Actions 检查提供，正文可以按需补充验证信息。标题不受 commit hook 的条目格式约束。

```sh
python scripts/ci/check_pr.py --body-file /path/to/pr-body.md
```

PR 格式检查从 base 版本读取校验脚本，只将 PR 正文作为事件 JSON 数据解析，不把文本插入 shell。回归监听 PR 代码更新、master push 和手动运行；PR 正文编辑仅重跑格式检查。检查失败、取消、跳过都会使 `quality-gate` 失败。本轮未定义 merge queue 的 PR 元数据校验策略，启用该功能应另补对应事件，避免必需检查一直等待。

推送后应先确认首次 Actions 结果，再在 GitHub 仓库 ruleset/branch protection 中把 **quality-gate** 和 **pr-format** 配成必需检查。Workflow 文件本身不会启用分支保护；远端配置不属于本地提交。采用单个汇总门禁时，不必再将四个分任务重复列为必需检查。

Jenkins 节点必须具备上述工具链；其规格命令通过固定版本 `npm exec` 提供 OpenSpec。`ci/Dockerfile` 已补 Python、固定 Node 22.23.3（校验官方 SHA256）和 junit 插件，仍然自足，不含 COPY/ADD，也不要求容器守护进程。现有 Jenkins 镜像必须按该文件重建后再启用新 Jenkinsfile；重建前备份并保留 `/root/jenkins_home`，否则 job 和凭据会丢失。替换正在运行的 Jenkins 属于独立上线步骤，本轮没有重启服务或修改 job 配置。

Actions 没有部署密钥，不触发 Jenkins 部署。上传报告保留 7–14 天，无外部覆盖率服务账号要求。
