# procedure--spec-naming Specification

## Purpose
规格库自身的取名规矩：**新增**的 capability 带四类门类前缀、门类按落点判定而页面规格一律进 `frontend--`，以及这条规矩由入库的钩子执行而不是靠记性。

## Requirements
### Requirement: 新增 capability 以门类前缀命名

**新增**的 capability SHALL 以其门类前缀开头，形如 `<前缀>--<名称>`：前缀取自 `standard--`、`frontend--`、`backend--`、`procedure--` 四者之一，后接**两个**连字符，再接名称。

一个 capability SHALL 只属于一个门类，SHALL NOT 叠加两个前缀。

本要求只约束**新增**：既有 capability SHALL NOT 因此被强制改名，它们保留原名直到另行迁移。

> 为什么写在名字里而不是多分一层目录：OpenSpec 的 capability 标识就是目录名，多一层会让标识、工具链与全部既有互相引用同时错位；而名字是每个读者 —— 人与 Agent —— 必然经过的地方。代价是名字变长，显式且不牵连结构。

#### Scenario: 新增 capability 带前缀
- **WHEN** 新增一个 capability
- **THEN** 其目录名为 `<前缀>--<名称>`，前缀取自 `standard--`、`frontend--`、`backend--`、`procedure--` 之一

#### Scenario: 同一变更提议多个 capability
- **WHEN** 一个变更提议新增多个 capability
- **THEN** 每一个各自带前缀，不因同属一个变更而省略，也不因彼此相关而合并命名

#### Scenario: 不叠加前缀
- **WHEN** 一个 capability 同时像两类
- **THEN** 按「门类按落点判定」择其一，不写成 `frontend--backend--xxx`

#### Scenario: 存量 capability 不受约束
- **WHEN** 修改一个既有 capability 的正文
- **THEN** 不要求其改名，本要求只作用于新增

#### Scenario: 名称部分仍可自由取
- **WHEN** 前缀之后的名称部分
- **THEN** 仍按既有习惯取（小写、连字符分词），本要求不限定其用词

### Requirement: 门类按落点判定

四个门类各自的管辖 SHALL 如下：

| 前缀 | 管辖 |
|---|---|
| `standard--` | 跨两端、或不属于任何一端：提交信息、仓库布局、忽略规则、脚本与钩子的书写机制 |
| `frontend--` | 客户端一侧：页面规格、跨页面共用的呈现与交互约定、入口结构与前端构建边界 |
| `backend--` | 服务端一侧：分层、数据访问、数据模型、接口契约、部署形态、传输安全 |
| `procedure--` | 人怎么做事：原型流程、流水线、规格自身的撰写与命名 |

**页面规格一律归入 `frontend--`**，无论其中是否夹带业务口径。

判定看它**落在哪一端**，不看内容是否纯粹。页面规格里夹带业务规则是常态 —— 「每人每天一条」「统计以日志条为口径」「四个板块由两个维度穷尽」都是业务规则而非呈现约定。按内容纯度判，会因一次措辞改动就让同一个 capability 换门类，于是名字与内容对不上，规则也就守不住。

`standard--` 兼作兜底：跨两端或不属于任何一端者归此类，四者穷尽，不留无处可归的名字。

#### Scenario: 页面规格
- **WHEN** 一个 capability 描述某个页面或若干页面的形态与行为
- **THEN** 它归入 `frontend--`，即使其中含业务规则

#### Scenario: 服务端规则
- **WHEN** 一个 capability 描述服务端的分层、数据、接口或部署
- **THEN** 它归入 `backend--`

#### Scenario: 跨两端
- **WHEN** 一个 capability 同时约束两端，或与端无关
- **THEN** 它归入 `standard--`

#### Scenario: 做事的方式
- **WHEN** 一个 capability 描述人或工具怎么做事，而非系统是什么样
- **THEN** 它归入 `procedure--`

### Requirement: 命名由入库的钩子执行

本要求 SHALL 由一个**入版本控制**的 git 钩子执行，SHALL NOT 只靠约定。

钩子 SHALL 只校验**新增**的 capability。存量尚未迁移，若一并校验，钩子会从启用当日起拒绝一切提交 —— 一个把正常提交也拦下的钩子，其实际后果是所有人都加 `--no-verify`。

钩子 SHALL NOT 校验 `openspec/changes/archive/` 下的内容：存档是历史记录，历史不追改。

拒绝时 SHALL 输出四个门类各自的管辖与一个合规范例，使提议者无需另查文档即可改名重试。这是「引导」而非「惩罚」—— 读到拒绝信息的人，应当已经知道怎么改。

> 钩子的换行与执行位遵循 `standard--code-style` 的「脚本以 LF 检出并带执行位」：Windows 上 `core.filemode` 为 false，本地 `chmod +x` 有效而入库仍是 `100644`，Linux 上报 exit 126。

#### Scenario: 新增的无前缀 capability 被拒
- **WHEN** 提交中新增了一个不带四类前缀的 capability
- **THEN** 提交被拒绝，且不产生提交

#### Scenario: 带前缀的新增放行
- **WHEN** 提交中新增的 capability 带有四类前缀之一
- **THEN** 放行

#### Scenario: 存量不触发拒绝
- **WHEN** 提交只修改既有 capability 的正文，未新增 capability
- **THEN** 钩子放行

#### Scenario: 存档不受校验
- **WHEN** 提交涉及 `openspec/changes/archive/` 下的内容
- **THEN** 钩子不校验

#### Scenario: 拒绝信息自带改法
- **WHEN** 钩子拒绝一次提交
- **THEN** 输出中包含四个门类各自的管辖，以及一个合规范例

#### Scenario: 钩子在仓库内且可执行
- **WHEN** 检查仓库内容
- **THEN** 钩子位于 `githooks/` 且被版本控制，执行位为 `100755`

