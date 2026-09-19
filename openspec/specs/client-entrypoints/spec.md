# client-entrypoints Specification

## Purpose
TBD - created by archiving change bootstrap-scaffold. Update Purpose after archive.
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
共享目录 SHALL 只包含与业务领域无关的通用能力，SHALL NOT 包含员工端或管理端特有的业务逻辑。

#### Scenario: 共享目录不含业务代码
- **WHEN** 审查共享目录下的全部文件
- **THEN** 不存在与具体业务流程相关的页面、状态或数据模型

### Requirement: 共用界面元素的单一实现
当两个入口需要同一界面元素时，其实现 SHALL 只存在一处，两个入口 SHALL 共同引用该实现。

#### Scenario: 登录界面复用
- **WHEN** 员工端与管理端都需要登录界面
- **THEN** 登录界面的实现只存在一份，两个入口共同引用，不存在复制出的第二份

