# procedure--prototype-workflow Specification

## Purpose

原型这一整套做法本身：规格与未决问题只留在 master、代码单向流向原型分支、原型按正式内容构建并连真实后端，不审不查的豁免只到原型为止，以及它在未决问题清零后如何结束。

## Requirements

### Requirement: 规格与未决问题只存在于 master

规格文档 SHALL 只存在于 master。未决问题的清单与其答案 SHALL 记录在 master 上仓库根目录的 `QUESTIONS.md`。原型分支 SHALL NOT 承载规格文档，SHALL NOT 承载未决问题及其答案。

原型分支只承载代码。若答案记在分支上，而分支永不合并回 master，答案即随之丢失。

#### Scenario: 未决问题位于 master
- **WHEN** 查找某条未决问题
- **THEN** 它在 master 上仓库根目录的 `QUESTIONS.md` 中，而不是在任何分支上

#### Scenario: 分支不含规格
- **WHEN** 检查原型分支的内容
- **THEN** 其中只有代码，没有规格文档，也没有未决问题记录

### Requirement: 未决问题只有一份

未决问题 SHALL 只在 `QUESTIONS.md` 中保存正文。其余位置（含各变更的 `proposal.md`）SHALL NOT 重复问题正文，只 SHALL 保留指向该文件的指针。

两份必然漂移：一处改了、另一处没改，而没人能看出哪份是旧的。一份不会。

#### Scenario: proposal 中只有指针
- **WHEN** 检查任一变更的 `proposal.md`
- **THEN** 其中不含未决问题的正文，只含指向 `QUESTIONS.md` 的指针

#### Scenario: 新增问题只有一个落点
- **WHEN** 提出一条新的未决问题
- **THEN** 它被写入 `QUESTIONS.md`，并更新该文件的一览表；不写入其它文件

### Requirement: 答复后条目从台账清除

一条未决问题被答复后，其结论 SHALL 落入对应的 capability 规格，理由 SHALL 以该规格的说明或变更的 Why 承载；该条目 SHALL 随后**从台账中清除**，SHALL NOT 在台账与规格中各留一份。

台账是**待办的清单，不是决定的档案**。决定的档案是规格本身与版本历史。

#### Scenario: 答复后不留副本
- **WHEN** 一条未决问题已答复且结论已落入规格
- **THEN** 该条目从 `QUESTIONS.md` 中移除，不在台账中保留副本

#### Scenario: 台账回到空
- **WHEN** 全部未决问题都已答复并落入规格
- **THEN** 台账的一览为全零，不保留已答复条目的清单

### Requirement: 合并方向单向

代码 SHALL 只从 master 流向原型分支。原型分支 SHALL NOT 合并回 master。

单向使 master 永不依赖该分支，因此该分支可以被随时删除而不影响 master。

#### Scenario: 同步 master 的新内容
- **WHEN** 需要让原型跟上 master 的变化
- **THEN** 在原型分支上合并 master

#### Scenario: 原型不再需要时
- **WHEN** 原型完成其用途
- **THEN** 删除该分支，master 不受影响

### Requirement: 同步 master 只用 merge

在原型分支上同步 master SHALL 使用 `merge`，SHALL NOT 使用 `rebase`。

原型分支的历史无人审阅，因此合并提交的存在不构成问题；而 `rebase` 会在反复重放原型提交时不断产生冲突。

#### Scenario: 同步方式
- **WHEN** 在原型分支上引入 master 的新提交
- **THEN** 产生一个合并提交，而不是重写原型分支的既有提交

### Requirement: 收割时使用 worktree

在把原型的结论写回规格时，SHALL 使用 `git worktree` 同时检出两侧，SHALL NOT 通过切换分支来完成。

收割需要同时查看原型与修改规格；切换分支会中断原型的运行实例。

```bash
git worktree add ../pandora-proto prototype
```

#### Scenario: 收割时的目录布局
- **WHEN** 进行收割
- **THEN** master 与原型分支同时存在于两个目录中，无需切换分支

### Requirement: 不审不查的豁免不越过原型

原型的编码 SHALL NOT 经过代码审查。该豁免 SHALL 只适用于原型阶段，SHALL NOT 延伸到 master。

若原型中的某部分代码需要保留，SHALL 将其手工重写为正式代码并经过审查，SHALL NOT 通过反向合并带入。

反向合并会把豁免期间积累的问题一次性带进 master，而该豁免之所以能成立，前提正是它进不了 master。

#### Scenario: 原型代码需要保留时
- **WHEN** 原型中的某部分被认为值得保留
- **THEN** 该部分被手工重写并经过审查后进入 master，而不是从原型分支合并

### Requirement: 豁免有期限

不审不查的状态 SHALL NOT 无限期延续。原型完成其用途后 SHALL 二选一：删除，或将其代码作为正式代码重写并审查。SHALL NOT 停留在既未删除也未审查的状态。

#### Scenario: 上手使用之后
- **WHEN** 原型已被使用并完成其用途
- **THEN** 该分支被删除，或其中需要保留的部分被重写并审查

### Requirement: 分支随未决问题的清零而结束

原型分支 SHALL 在未决问题清零后结束。其未决问题 SHALL 为全部答复，而不是部分答复。

**清零与否由需求方认定**，不由规格的作者自行判断。

#### Scenario: 未决问题全部答复
- **WHEN** 相关变更的未决问题清单中不再有未答复的条目
- **THEN** 原型分支被删除

#### Scenario: 清零的认定
- **WHEN** 规格作者认为未决问题已清零
- **THEN** 该认定需经需求方确认后才生效

### Requirement: 原型按正式内容构建，置于独立分支

原型 SHALL 按正式内容构建，SHALL NOT 另建工程或简化形态。隔离 SHALL 由**独立分支**完成，而不是由目录或工程的分离完成。

#### Scenario: 原型与正式内容同构
- **WHEN** 检查原型的形态
- **THEN** 它与正式内容使用同一套结构与构建方式

#### Scenario: 隔离靠分支
- **WHEN** 需要隔离原型的影响
- **THEN** 通过独立分支，而不是通过独立工程或独立目录

### Requirement: 原型连接真实后端

原型 SHALL 连接真实后端，SHALL NOT 使用假数据或本地模拟数据。

部署流水线的拉取分支 SHALL 相应切换到原型所在分支。

> ⚠️ 该切换会使原型与 master 的构建**部署到同一目标**，两边互相覆盖。需要在实操时错开（时间上、或容器名与端口上），否则「上手用一用」可能点到另一边的版本。这是操作事项，不是规格要解决的问题。

#### Scenario: 数据来自真实后端
- **WHEN** 原型展示任何数据
- **THEN** 数据来自真实后端，不是本地伪造

### Requirement: 员工端原型产出可安装的 APK

员工端的原型 SHALL 构建出可安装的 APK，使「上手用一用」在员工端同样成立，而不是只能看图。

该 APK SHALL 由**本机**构建。CI SHALL NOT 构建 APK，SHALL NOT 为此增设构建阶段、Android SDK 或任何等价物。

这是需求方的决定，不是当前的取舍：**不考虑让 CI 承担 APK**。本机构建若遇障碍，SHALL 排除该障碍，SHALL NOT 把这件事移交给 CI。

#### Scenario: 员工端可上手
- **WHEN** 需要试用员工端的原型
- **THEN** 有一个可安装到手机的 APK 可用

#### Scenario: APK 的构建位置
- **WHEN** 需要产出 APK
- **THEN** 在本机构建，不通过 CI

#### Scenario: 本机构建受阻时
- **WHEN** 本机的 Flutter/Dart 工具链无法完成 APK 构建
- **THEN** 排除本机的障碍，而不是改为由 CI 构建

### Requirement: 原型覆盖全部能力，不构建旁路

原型 SHALL 覆盖全部能力，SHALL NOT 只做主干流程。

原型 SHALL NOT 构建任何旁路：遇到数据流阻塞时，**宁可不通，也不用假数据绕过**。

#### Scenario: 覆盖全部能力
- **WHEN** 检查原型覆盖的范围
- **THEN** 包含全部能力，不只是主干流程

#### Scenario: 阻塞时不绕行
- **WHEN** 原型的某条数据流走不通
- **THEN** 该处保持不通，不用假数据或模拟逻辑让它看起来能走通

### Requirement: goal 的描述优先于本规格

当构建原型所用的 goal 中包含与本规格不同的标准或约束时，SHALL 以 **goal 的描述为准**。

这是需求方为「降级模式」留的口子：规格保持高标准，而在原型阶段需要放宽时，通过 goal 声明即可，不必修改规格。规格因此不被污染，原型仍可以较低的保真度推进。

#### Scenario: goal 放宽了标准
- **WHEN** goal 中声明了与本规格不同的标准
- **THEN** 依 goal 执行，本规格不变

#### Scenario: goal 未额外声明
- **WHEN** goal 中没有声明不同的标准
- **THEN** 依本规格执行

### Requirement: 不可读的约束源不作为判断依据

当某份外部文档被声明为约束源、而其内容不可读取时，系统 SHALL NOT 据其做任何判断，也 SHALL NOT 假定不存在冲突。SHALL 请需求方提供该文档，或其中与本项目相关的部分。

> 背景：需求材料新增了一条链接，指向一份项目要求文档，并附言「一旦发现我们的计划有与之不符或相悖之处，应当立刻提出」。该文档不可读。需求方已确认它不作为硬性要求 —— 但这类情形以后还会遇到，故把处理方式定下来：**不能读的东西不能当作依据，也不能假装核对过。**

#### Scenario: 遇到不可读的约束源
- **WHEN** 某份外部文档被声明为约束源但无法读取
- **THEN** 不据其判断，并向需求方索取该文档或其相关部分

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Feature | [71163474 原型流程](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163474) | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除、合并方向单向、同步 master 只用 merge、收割时使用 worktree、不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型连接真实后端、员工端原型产出可安装的 APK、原型覆盖全部能力，不构建旁路、goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Story | [71163479 规格与未决问题只留在 master](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163479) | 规格与未决问题只存在于 master、未决问题只有一份、答复后条目从台账清除 |
| 公共能力 | Story | [71163483 单向合并与 worktree 收割](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163483) | 合并方向单向、同步 master 只用 merge、收割时使用 worktree |
| 公共能力 | Story | [71163488 原型豁免不越过原型且有期限](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163488) | 不审不查的豁免不越过原型、豁免有期限、分支随未决问题的清零而结束 |
| 公共能力 | Story | [71163491 原型同构、连真实后端且不设旁路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163491) | 原型按正式内容构建，置于独立分支、原型连接真实后端、原型覆盖全部能力，不构建旁路 |
| 公共能力 | Story | [71163494 员工端原型产出可安装 APK](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163494) | 员工端原型产出可安装的 APK |
| 公共能力 | Story | [71163499 goal 描述优先与不可读约束源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163499) | goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
