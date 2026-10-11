# frontend--client-entrypoints Specification

## Purpose

Flutter 工程里两个入口如何并存：两个入口文件与各自产物彼此独立，共享目录只放与业务领域无关的通用能力，两端共用的界面元素只实现一份。

## Requirements

### Requirement: 双入口结构
Flutter 工程 SHALL 提供两个彼此独立的入口文件，并 SHALL 将可复用代码集中在共享目录中。

#### Scenario: 入口与共享目录存在
- **WHEN** 检查 `pandora_actions/lib/`
- **THEN** 存在员工端入口、管理端入口两个入口文件，以及一个共享代码目录

#### Scenario: 两个入口均可独立启动
- **WHEN** 分别以两个入口启动应用
- **THEN** 两者均能正常启动并渲染各自的初始界面

### Requirement: 两套产物独立构建
每个入口 SHALL 能独立构建出产物，且每套产物 SHALL 只包含该端所需的代码。

#### Scenario: 员工端构建
- **WHEN** 以员工端入口构建移动端产物
- **THEN** 构建成功，且产物中不包含管理端功能代码

#### Scenario: 管理端构建
- **WHEN** 以管理端入口构建 Web 产物并指定 `/admins` 作为基础路径
- **THEN** 构建成功，产物中所有资源引用均以 `/admins/` 为前缀

### Requirement: 共享代码的边界
共享目录 SHALL 只包含两端共同使用的通用能力，SHALL NOT 包含员工端或管理端特有的页面、状态或业务流程。由同一份 OpenAPI 契约自动生成、由两端共同使用的客户端与数据传输对象属于允许的共享产物；其内容 SHALL 可完全重新生成，SHALL NOT 混入手写业务规则。

#### Scenario: 共享目录不含业务代码
- **WHEN** 审查共享目录下的全部文件
- **THEN** 不存在端特有的页面、状态或业务流程；如存在契约生成物，它由 OpenAPI 完整派生且无手写业务规则

### Requirement: 共用界面元素的单一实现
当两个入口需要同一界面元素时，其实现 SHALL 只存在一处，两个入口 SHALL 共同引用该实现。

#### Scenario: 登录界面复用
- **WHEN** 员工端与管理端都需要登录界面
- **THEN** 登录界面的实现只存在一份，两个入口共同引用，不存在复制出的第二份

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Feature | [71163431 双入口与共用呈现约定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163431) | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
| 公共能力 | Story | [71163433 双入口、独立产物与共享边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163433) | 双入口结构、两套产物独立构建、共享代码的边界、共用界面元素的单一实现 |
