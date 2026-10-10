# procedure--ci-pipeline Specification

## Purpose
流水线怎么跑：编译在流水线完成而部署目标不承担编译、客户端产物先于服务端打包、镜像在部署目标构建、凭据不落版本库，以及任一阶段失败即阻断后续。

## Requirements
### Requirement: 构建在流水线环境完成

所有编译 SHALL 在流水线环境中完成，部署目标 SHALL NOT 承担任何编译工作。

部署目标仅 2 核 1.7 GB，而客户端 Web 构建峰值需求为 2–4 GB。在部署目标上构建会使其不可用。

#### Scenario: 部署目标上无编译工具链
- **WHEN** 检查部署目标上安装的软件
- **THEN** 不存在 Flutter、Dart、JDK 编译工具链或构建工具，仅存在容器运行时

#### Scenario: 部署目标上不执行编译
- **WHEN** 观察一次完整部署过程
- **THEN** 部署目标上执行的操作仅限于镜像构建与容器启停，不含源码编译

### Requirement: 构建顺序

客户端产物 SHALL 在服务端打包之前完成，使管理端静态资源被包含进 jar。

管理端产物需先拷贝至服务端资源目录，才能被服务端打包步骤纳入。顺序颠倒会导致产物中缺少管理端页面 —— 而应用仍能正常启动，只在访问管理端时才表现为失败，属于难以排查的失败模式。

#### Scenario: 客户端构建先于服务端打包
- **WHEN** 检查流水线的阶段顺序
- **THEN** 客户端构建阶段排在服务端打包阶段之前

#### Scenario: 产物中包含管理端资源
- **WHEN** 检查服务端打包产物的内容
- **THEN** 其中包含管理端的入口页与脚本资源

### Requirement: 镜像在部署目标构建

镜像 SHALL 在部署目标上构建。Jenkins 部署流水线环境 SHALL NOT 要求容器构建能力。

Jenkins 环境未开放嵌套容器能力，因此由流水线传输构建产物，在部署目标上完成镜像构建。镜像就在运行它的机器上构建，不引入镜像仓库。Actions 的独立测试服务可以使用 runner 的容器运行时，该能力不成为 Jenkins 部署前提。

#### Scenario: 流水线不依赖容器构建能力
- **WHEN** 检查 Jenkins 部署流水线对容器运行时的依赖
- **THEN** Jenkins 环境中不需要容器守护进程或构建镜像的能力

#### Scenario: 部署目标执行镜像构建
- **WHEN** 观察一次部署过程
- **THEN** 镜像由部署目标从流水线传输来的产物构建

#### Scenario: 镜像带有可回溯的版本标识
- **WHEN** 检查构建出的镜像标签
- **THEN** 标签可唯一对应到一次流水线运行，使旧版本可被重新启动以回滚

#### Scenario: 回归环境运行独立测试数据库
- **WHEN** Actions 契约检查准备临时 MySQL 服务
- **THEN** 使用 runner 的容器运行时，不要求 Jenkins 提供该能力，也不向部署目标运行测试

### Requirement: 凭据不落版本库

流水线定义文件 SHALL NOT 包含任何凭据。凭据 SHALL 由平台的凭据管理机制提供，并在输出中脱敏。

#### Scenario: 流水线文件中无凭据
- **WHEN** 检查提交至版本库的流水线定义
- **THEN** 不存在私钥、口令或令牌，仅有对平台凭据标识符的引用

#### Scenario: 凭据在输出中脱敏
- **WHEN** 流水线使用凭据执行并在日志中输出相关命令
- **THEN** 凭据的值在日志中被遮蔽

#### Scenario: 非凭据的环境相关值可外部调整
- **WHEN** 需要变更部署目标地址、端口或资源上限
- **THEN** 无需修改流水线定义的流程部分即可完成调整

### Requirement: 流水线失败即阻断

任一阶段失败 SHALL 终止后续阶段。SHALL NOT 在构建或测试失败的情况下继续部署。

#### Scenario: 测试失败时停止
- **WHEN** 单元测试在流水线中失败
- **THEN** 后续的部署阶段不执行

#### Scenario: 构建失败时停止
- **WHEN** 客户端或服务端构建失败
- **THEN** 后续阶段不执行

#### Scenario: 部署失败可被察觉
- **WHEN** 部署阶段中任一命令失败
- **THEN** 流水线以失败状态结束，而非静默成功

### Requirement: Actions 提供合入前回归反馈
GitHub Actions SHALL 对 PR 提交更新、主分支提交及手动运行提供规格校验、基础设施校验器测试、后端测试、前端分析与测试、前端构建和契约链路检查。各项失败 SHALL 可见，不将未运行伪装为通过。PR 正文编辑 SHALL 只需重跑格式检查。

#### Scenario: 后端测试失败
- **WHEN** PR 的后端测试失败
- **THEN** 后端检查失败，不能由其他任务成功掩盖

#### Scenario: 正文编辑
- **WHEN** 只修改 PR 描述
- **THEN** 格式检查重验，不要求因此重跑全部构建

### Requirement: 平台复用检查且部署责任明确
本地、Actions 与 Jenkins SHALL 复用入库的检查入口。Jenkins SHALL 保留客户端构建先于服务端打包及部署后验证；Actions 的 PR 回归 SHALL NOT 执行生产部署。测试与部署结果 SHALL 对应运行时检出的源码版本。

#### Scenario: 相同服务端检查
- **WHEN** 本地、Actions 或 Jenkins 执行服务端验证
- **THEN** 使用同一入库入口执行测试和覆盖率采集

### Requirement: 契约链路检查阻断漂移
CI SHALL 在独立测试环境导出服务端契约并生成客户端，验证导出结果与版本化契约、客户端输入一致；导出、生成、比较或生成代码验证失败 SHALL 阻断后续放行。测试数据库 SHALL NOT 复用开发或生产数据库。

#### Scenario: 只修改接口实现
- **WHEN** 接口实现改变而提交的契约没有同步
- **THEN** 契约检查失败并指出契约漂移

#### Scenario: 生成链路失败
- **WHEN** 契约可导出但客户端生成失败
- **THEN** 契约检查失败，不把仅导出成功当成完整链路通过

### Requirement: 检查报告与必需检查分离
CI SHALL 保存测试与覆盖率报告，失败时保留已有诊断产物。定义工作流 SHALL NOT 被解释为已配置分支保护；启用必需检查时 SHALL 选择稳定检查名称并允许 PR 修正后重验。

#### Scenario: 工作流首次落库
- **WHEN** 仓库新增工作流且尚无远端运行
- **THEN** 验收记录区分本地验证、静态检查和远端结果，不宣称已在 GitHub 成功运行

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Feature | [71163427 流水线、回归反馈与覆盖率](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163427) | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、Actions 提供合入前回归反馈、平台复用检查且部署责任明确、契约链路检查阻断漂移、检查报告与必需检查分离 |
| 公共能力 | Story | [71163428 流水线编译、顺序、镜像与凭据](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163428) | 构建在流水线环境完成、构建顺序、镜像在部署目标构建、凭据不落版本库、流水线失败即阻断、平台复用检查且部署责任明确 |
| 公共能力 | Story | [71163429 Actions 回归反馈与契约漂移阻断](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163429) | Actions 提供合入前回归反馈、契约链路检查阻断漂移、检查报告与必需检查分离 |
