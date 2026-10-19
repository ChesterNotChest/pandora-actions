# standard--backend-api-contract Specification

## Purpose

接口定义如何只有一份且不漂移：契约由服务端实现派生并随版本库提交，两端据此生成客户端而不手写，导出与生成的链路本身由持续集成把关。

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
员工端与管理端 SHALL 基于契约使用同一份生成的 API 客户端代码，SHALL NOT 手工编写接口调用与数据传输对象，也 SHALL NOT 为同一服务端契约复制两套等价生成物。

#### Scenario: 生成客户端
- **WHEN** 基于最新契约执行客户端生成
- **THEN** 产出一份与契约一致的 API 客户端代码，员工端与管理端共同引用

#### Scenario: 契约更新后未重新生成
- **WHEN** 契约已更新但共享客户端未重新生成
- **THEN** 两端的构建或契约校验失败，而非静默使用过期客户端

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

## 接口工程约定

接口路径与 DTO 形状以服务端派生并提交的 OpenAPI 为准，不另维护一份手写契约。资源路径使用 `/api` 前缀与复数资源名；既有路径保持兼容，关系可按两端资源分别提供入口。

分页统一使用从 0 开始的 `page`、1..100 的 `size`，返回共享 `PageResult` 的 `items/page/size/total/last`；`last` 是结束判据，空集合是成功结果。状态筛选使用资源的状态枚举，任务既有可重复 `status` 参数与 `month=YYYY-MM` 保持兼容。

任务关联人与团队成员的关系读取返回两端标识，姓名、团队名称等展示事实由用户与团队读取接口提供。面向页面的任务摘要、详情仍按场景选取字段，不能用这一关系形状约定删去页面识别对象必需的摘要。

这些是 Q-108、Q-112 的工程收敛结论，不新增业务权限或查询范围。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Feature | [71163410 接口契约链路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163410) | 契约导出、两端由契约生成 API 客户端、契约链路纳入持续集成 |
| 公共能力 | Story | [71163411 服务端派生并提交契约](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163411) | 契约导出 |
| 公共能力 | Story | [71163412 两端共用一份契约生成客户端](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163412) | 两端由契约生成 API 客户端 |
| 公共能力 | Story | [71163413 契约链路纳入持续集成](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163413) | 契约链路纳入持续集成 |
