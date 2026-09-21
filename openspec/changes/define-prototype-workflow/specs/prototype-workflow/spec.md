## ADDED Requirements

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

#### Scenario: 未决问题全部答复
- **WHEN** 相关变更的未决问题清单中不再有未答复的条目
- **THEN** 原型分支被删除
