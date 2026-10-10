# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
