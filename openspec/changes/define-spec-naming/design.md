## Context

规格库有 24 个 capability，命名无统一门类。本变更只立一条取名规则，不含迁移。

读者的两种形态：

| 读者 | 怎么找规格 |
|---|---|
| 人 | 扫 `openspec/specs/` 的目录列表，凭名字猜内容，再点进去看 |
| Agent | 按名字检索与筛选，**按名字决定要不要读** —— 它不会「顺手点开看看」 |

两者的共同点是：**名字是第一个也是唯一一个必然经过的信息**。名字里没有门类，就得逐个打开才知道。

## Goals / Non-Goals

**Goals**

- 新增的 capability 从名字就能看出属于哪一类
- 规则由钩子执行，而不是靠记性
- 钩子的拒绝信息自带改法，读到即知道怎么改

**Non-Goals**

- 迁移存量 24 个 capability
- 改 `openspec/changes/archive/` 下的历史
- 约束规格正文的写法（那是 `code-style` 与各 capability 自己的事）

## Decisions

### D1. 门类写在名字里，而不是多分一层目录

另一种做法是分目录：

```
openspec/specs/backend/server-foundation/spec.md
```

**不采用的理由**：OpenSpec 的 capability 标识就是目录名本身。多一层会让标识变成 `backend/server-foundation`，与工具链、与既有规格正文里的全部互相引用、与 `QUESTIONS.md` 里的条目同时错位 —— 而换来的只是把同样的信息换了个位置存放。

代价是名字变长（`backend--data-access` 比 `data-access` 多 9 个字符）。这个代价是显式的、每条命令都看得见的，且不牵连任何结构。

### D2. 只约束新增，不迁移存量

一次性迁移看起来更整齐，但迁移要同时改动：

- 规格正文里的互相引用（`code-style` 指向 `repo-layout`、`repo-layout` 指向 `code-style`）
- `QUESTIONS.md`、`Dockerfile`、`.env.example`、`githooks/commit-msg` 注释中的路径
- 未归档的 `containerize-and-ci` 里的两个 delta 目录

这与「立规矩」是两件事。合在一起做，出问题时无法判断是规则本身不对，还是迁移漏了一处。

**代价**：规格库会长期处于「两种命名并存」的状态 —— 新的带前缀，旧的裸名。接受，因为规则约束的是**新增**，并存不产生歧义：带前缀的一定是新的，裸名的一定是旧的，存量迁移完成的那天这个区分自然消失。

### D3. 钩子只认「spec.md 被新增」

判据取 `git diff --cached --diff-filter=A`，且路径须匹配 `openspec/specs/<cap>/spec.md` 或 `openspec/changes/<change>/specs/<cap>/spec.md`。

三个不触发的情形各有理由：

| 情形 | 为何放行 |
|---|---|
| 修改既有 capability 的正文 | 不是新增。若校验，钩子启用当天就会拒绝一切提交 |
| 重命名（`git mv`） | 记为 `R` 而非 `A`。且重命名到合规名本就无需拦 |
| `openspec/changes/archive/` 下 | 存档是历史记录，历史不追改 |

spec.md 是 capability 的标记文件 —— 一个 capability 首次出现，必然伴随一份 spec.md 被新增。用文件而非目录做判据，是因为 git 不追踪空目录，且目录的新增在 diff 里不显式出现。

## Risks / Trade-offs

| 风险 | 影响 | 处置 |
|---|---|---|
| 两类命名长期并存 | 读者可能以为裸名的已被废弃 | `procedure--spec-naming` 的正文里写明「只约束新增，存量保留原名直到另行迁移」 |
| 门类判不准 | 提议者卡住，或随手选一个 | 表里给 `standard--` 作兜底（跨两端或不属于任一端）。四种情形穷尽，不留无处可归的名字 |
| 钩子误伤导致提交被无理由拒绝 | 挫伤使用意愿，进而有人绕过 `--no-verify` | 四条验证项覆盖放行路径；拒绝信息自带改法与四类管辖 |
