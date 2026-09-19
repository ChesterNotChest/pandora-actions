# server-foundation Specification

## Purpose
TBD - created by archiving change bootstrap-scaffold. Update Purpose after archive.
## Requirements
### Requirement: 分层目录结构
服务端工程 SHALL 采用「源码根目录 / 基础包 / 五个平级子目录」的布局，五个子目录分别为 `controller`、`services`、`repositories`、`schema`、`tests`。

#### Scenario: 目录层级符合约定
- **WHEN** 检查服务端源码目录
- **THEN** `controller`、`services`、`repositories`、`schema`、`tests` 位于同一层级之下

#### Scenario: 构建工具能定位源码
- **WHEN** 执行服务端构建
- **THEN** 主源码与测试源码均被正确编译，不出现「找不到源文件」或「测试未被发现」的错误

#### Scenario: 分层职责清晰
- **WHEN** 审查各层目录中的类
- **THEN** `controller` 只负责请求接入与响应组装，`services` 承载业务逻辑，`repositories` 只负责数据访问

### Requirement: 统一响应体
所有业务接口 SHALL 返回统一结构的响应体，包含状态标识、数据载荷与错误信息字段。

#### Scenario: 成功响应
- **WHEN** 调用任一成功返回数据的接口
- **THEN** 响应体为统一结构，数据位于约定的数据字段中

#### Scenario: 失败响应
- **WHEN** 调用任一以失败告终的接口
- **THEN** 响应体为统一结构且与成功响应同构，错误信息位于约定的错误字段中，同时 HTTP 状态码语义正确

### Requirement: 全局异常处理
服务端 SHALL 集中处理未被捕获的异常，SHALL NOT 向客户端泄露堆栈信息、异常类名或内部实现细节。

#### Scenario: 未预期异常
- **WHEN** 任一接口抛出未预期的运行时异常
- **THEN** 返回统一结构的失败响应，响应体中不含堆栈或异常类名，且服务端日志中记录了完整堆栈

#### Scenario: 请求参数校验失败
- **WHEN** 请求参数不满足校验规则
- **THEN** 返回统一结构的失败响应，并指明校验失败的具体字段

#### Scenario: 请求的资源不存在
- **WHEN** 请求一个不存在的资源
- **THEN** 返回统一结构的失败响应，HTTP 状态码为 404 语义，且不暴露内部路径或查询细节

### Requirement: 健康检查端点
服务端 SHALL 提供健康检查端点，用于探活与部署验证。

#### Scenario: 服务与依赖均正常
- **WHEN** 请求健康检查端点且全部依赖可用
- **THEN** 返回表示健康的状态

#### Scenario: 数据库不可用
- **WHEN** 请求健康检查端点但数据库连接失败
- **THEN** 返回表示不健康的状态，并指明是哪一个依赖不可用

### Requirement: 分环境配置
服务端配置 SHALL 按环境分离，并 SHALL 通过运行时的环境标识选择生效配置。

#### Scenario: 切换环境
- **WHEN** 以不同环境标识启动服务
- **THEN** 加载对应环境的配置，且未被覆盖的公共配置依然生效

#### Scenario: 敏感信息不落版本库
- **WHEN** 检索版本库中的配置文件
- **THEN** 不存在明文的数据库口令、密钥或其他凭据，此类值均来自环境变量

