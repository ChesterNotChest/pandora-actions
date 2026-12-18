# procedure--prototype-workflow Specification

## Purpose

规定每次需求修改后的规格对齐检查及未决问题登记，并记录已结束的单向原型模式：该模式下规格与未决问题只留在 master、代码单向流向原型分支、原型按正式内容构建并连真实后端、员工端 APK 由本机构建而持续集成只覆盖服务端与管理端 Web、原型的校验以本地与流水线共用的入库脚本为入口、验收状态如实记录，不审不查的豁免只到原型为止，以及它在未决问题清零后如何结束。

## Requirements

### Requirement: 规格与未决问题只存在于 master

仅在本规格描述的历史单向原型模式下，规格文档 SHALL 只存在于 master，未决问题清单及答案 SHALL 记录在 master 的仓库根 `QUESTIONS.md`；该模式的原型分支不承载规格及问题。当前 dev 集成与普通功能分支 SHALL 携带其 OpenSpec 工作和根目录 `QUESTIONS.md`，不套用历史原型分支的单向限制。

原型分支只承载代码。若答案记在分支上，而分支永不合并回 master，答案即随之丢失。

#### Scenario: 未决问题位于 master
- **WHEN** 在历史单向原型模式下查找某条未决问题
- **THEN** 它在 master 的仓库根 `QUESTIONS.md` 中，不在该模式的原型代码分支上

#### Scenario: 分支不含规格
- **WHEN** 检查历史单向原型模式下原型分支的内容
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

### Requirement: 每次需求修改后检查规格对齐并登记问题
每次新增、修改或删除需求后 SHALL 检查受影响规格的 Purpose、Scope、要求、场景、依赖引用及权限约定是否一致；变更同步主规格与吸收问题答复 SHALL 同样执行检查。已确认结论 SHALL 同步至相关条款，SHALL NOT 只修改一处而留下相反要求。

尚有冲突、缺口或待确认选择时，SHALL 在根目录 QUESTIONS.md 登记涉及文件及条款、未对齐内容、待确认问题、影响与状态并更新一览。已有相同问题 SHALL 更新原条目，新问题 SHALL 使用未用过的编号。其他文档只保留指针。SHALL NOT 自行补充未确认业务规则，也 SHALL NOT 在仍有问题时宣称全部对齐。

#### Scenario: 明确结论同步关联规格
- **WHEN** 已确认需求影响多个规格
- **THEN** 同步所有受影响条款并检查引用，不保留旧冲突要求

#### Scenario: 未确认冲突进入唯一台账
- **WHEN** 修改后发现尚无结论的冲突或缺口
- **THEN** 在 QUESTIONS.md 登记或更新同一问题及影响，不自行选择业务结果

#### Scenario: 无未决问题时如实记录
- **WHEN** 检查未发现未对齐内容
- **THEN** 如实记录检查结果，不新增无实际内容的问题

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

该 APK SHALL 由**本机**构建。这是需求方的决定，不是当前的取舍：**不考虑让 CI 承担 APK**。CI SHALL NOT 构建 APK，SHALL NOT 为此增设构建阶段、Android SDK 或任何等价物，也不得声称已在 CI 校验 APK 打包这一层；APK 的构建责任 SHALL 留在本机，本机工具链若遇障碍 SHALL 在本机排除，SHALL NOT 把构建移交给 CI。

APK 是否已在设备或模拟器上安装运行 SHALL 如实记录：未实际安装运行时记为「已产出、未在设备上验证」，SHALL NOT 记为已验证；设备与模拟器属于验收环境，不作为交付要求。

#### Scenario: 员工端可上手
- **WHEN** 需要试用员工端的原型
- **THEN** 有一个可安装到手机的 APK 可用

#### Scenario: APK 的构建位置
- **WHEN** 需要产出 APK
- **THEN** 在本机构建，不通过 CI

#### Scenario: 流水线里员工端只构建 Web 形态
- **WHEN** 检查流水线对员工端的构建
- **THEN** 只构建 Web 形态用于自足约束校验，不构建 APK、不为 APK 增设 Android SDK

#### Scenario: APK 构建命令不含 Web 专用参数
- **WHEN** 检查员工端 APK 的构建命令
- **THEN** 不含只对 Web 构建有意义的参数（如禁用 CDN 资源），该参数只施加在 Web 形态的构建命令上

#### Scenario: 未在设备上验证时如实标记
- **WHEN** APK 已构建但未在任何设备或模拟器上安装运行
- **THEN** 验收记录标明「已产出、未在设备上验证」，不记为已验证

#### Scenario: 缺少设备不阻塞交付
- **WHEN** 本机没有可用的 Android 设备或模拟器
- **THEN** APK 照常构建并交付，安装运行状态如实标记，不因此中止交付

### Requirement: 原型的校验以入库脚本为入口

原型阶段对产物与链路的校验 SHALL 以**入库的脚本**为入口，SHALL NOT 以一次性手工命令或人工比对作为唯一机制。同一入口 SHALL 在本地与流水线中同样可用且判据一致；原型分支 SHALL 复用 master 的脚本，SHALL NOT 另写一套。

覆盖范围至少包括：产物自足约束、契约链路（实现派生契约与已提交契约一致、已提交契约与生成客户端一致）、部署目标证书与客户端固定值一致。各自的判据分别由 `standard--self-contained-build`、`standard--backend-api-contract`、`standard--client-certificate-trust` 承载，阶段编排与阻断行为由 `procedure--ci-pipeline` 承载 —— 本规格只规定「入口入库且两侧共用」这一点，不重复判据与编排。

#### Scenario: 本地与流水线同一入口
- **WHEN** 在本地或在流水线校验原型产物
- **THEN** 调用同一个入库脚本，得到一致的判据

#### Scenario: 不以人工比对为唯一手段
- **WHEN** 需要确认契约是否漂移、生成客户端是否滞后，或证书固定值是否仍一致
- **THEN** 由入库脚本给出可复核的结果，不要求以逐次手工命令作为唯一机制

#### Scenario: 原型分支不另立判据
- **WHEN** 原型需要一项新的校验
- **THEN** 复用 master 中已有的脚本或其扩展，不在原型分支上另写一套判据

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

本次组织层级、维护范围、管理端准入或对齐流程调整尚未同步到 CodeArts；以下保留既有追踪链接，不代表远端条目已更新。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | goal 的描述优先于本规格、不可读的约束源不作为判断依据、不审不查的豁免不越过原型、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型的校验以入库脚本为入口、原型覆盖全部能力，不构建旁路、原型连接真实后端、合并方向单向、同步 master 只用 merge、员工端原型产出可安装的 APK、收割时使用 worktree、未决问题只有一份、每次需求修改后检查规格对齐并登记问题、答复后条目从台账清除、规格与未决问题只存在于 master、豁免有期限 |
| 公共能力 | Feature | [71163474 原型流程](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163474) | goal 的描述优先于本规格、不可读的约束源不作为判断依据、不审不查的豁免不越过原型、分支随未决问题的清零而结束、原型按正式内容构建，置于独立分支、原型的校验以入库脚本为入口、原型覆盖全部能力，不构建旁路、原型连接真实后端、合并方向单向、同步 master 只用 merge、员工端原型产出可安装的 APK、收割时使用 worktree、未决问题只有一份、每次需求修改后检查规格对齐并登记问题、答复后条目从台账清除、规格与未决问题只存在于 master、豁免有期限 |
| 公共能力 | Story | [71163479 规格与未决问题只留在 master](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163479) | 未决问题只有一份、答复后条目从台账清除、规格与未决问题只存在于 master、每次需求修改后检查规格对齐并登记问题 |
| 公共能力 | Story | [71163483 规范原型单向合并与 worktree 收割](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163483) | 合并方向单向、同步 master 只用 merge、收割时使用 worktree |
| 公共能力 | Story | [71163488 原型豁免不越过原型且有期限](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163488) | 不审不查的豁免不越过原型、分支随未决问题的清零而结束、豁免有期限 |
| 公共能力 | Story | [71163491 原型同构、连真实后端且不设旁路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163491) | 原型按正式内容构建，置于独立分支、原型覆盖全部能力，不构建旁路、原型连接真实后端 |
| 公共能力 | Story | [71163494 员工端原型产出可安装 APK](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163494) | 员工端原型产出可安装的 APK |
| 公共能力 | Story | [71163499 遵循执行目标约束并核验约束来源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163499) | goal 的描述优先于本规格、不可读的约束源不作为判断依据 |
| 公共能力 | Story | [71163953 原型校验以入库脚本为入口](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163953) | 原型的校验以入库脚本为入口 |
