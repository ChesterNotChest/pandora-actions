# api-contract Specification

## Purpose
TBD - created by archiving change bootstrap-scaffold. Update Purpose after archive.
## Requirements
### Requirement: 契约导出
服务端 SHALL 能导出机器可读的 OpenAPI 契约文档，并 SHALL 将该文档提交至版本库。

#### Scenario: 导出契约
- **WHEN** 执行契约导出
- **THEN** 生成符合 OpenAPI 规范的契约文件，内容覆盖当前已实现的全部接口

#### Scenario: 契约变更可见
- **WHEN** 接口发生增删改后重新导出契约
- **THEN** 契约文件在版本控制中出现可见差异，接口变更可被评审

#### Scenario: 契约与服务端实现同源
- **WHEN** 契约导出完成
- **THEN** 契约内容由服务端实现直接派生，而非手工维护的第二份定义

### Requirement: 两端由契约生成 API 客户端
员工端与管理端 SHALL 基于契约生成 API 客户端代码，SHALL NOT 手工编写接口调用与数据传输对象。

#### Scenario: 生成客户端
- **WHEN** 基于最新契约执行客户端生成
- **THEN** 员工端与管理端各自产出一份与契约一致的 API 客户端代码

#### Scenario: 契约更新后未重新生成
- **WHEN** 契约已更新但某一端未重新生成客户端
- **THEN** 该端的构建或校验失败，而非静默使用过期的客户端

#### Scenario: 生成产物可重新生成
- **WHEN** 删除已生成的客户端代码并重新执行生成
- **THEN** 得到等价结果，不存在只能手工维护的部分

### Requirement: 契约链路纳入持续集成
持续集成 SHALL 校验契约导出与客户端生成的链路可用，链路失败时 SHALL 阻断构建。

#### Scenario: 链路失败阻断构建
- **WHEN** 契约格式错误或生成器配置失效
- **THEN** 持续集成任务失败，并给出可定位到具体原因的失败信息

#### Scenario: 骨架期链路完整
- **WHEN** 服务端仅有健康检查等基础端点时
- **THEN** 契约导出与客户端生成链路依然完整可用，不因端点稀少而跳过或降级

#### Scenario: 契约漂移被检出
- **WHEN** 服务端接口已变更但提交的契约文件未同步更新
- **THEN** 持续集成任务失败，指出契约与实现不一致

