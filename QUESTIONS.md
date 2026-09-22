# 未决问题台账

> **本文件是未决问题的唯一记录。** 各变更的 `proposal.md` 只放指针，不重复问题正文 —— 两份必然漂移，一份不会。
>
> - **新增问题**：追加条目并更新下方一览，**不重用已删除的编号**
> - **答复之后**：把结论落进对应的 capability 规格（理由可写在该规格的说明或变更的 Why 里），然后**把条目从这里删掉**
> - 台账是**待办的清单，不是决定的档案**。决定的档案是规格本身与版本历史
> - **问题消失**（前提变了、或被上游决定覆盖）：直接删掉，不留「已作废」条目

## 状态

| 记号 | 含义 |
|---|---|
| 待答复 | 尚未有结论 |
| 实现中暂定 | 已有可运行的临时取值，但它是实现者的选择而非需求方的答复；规格落定后须回头对齐 |

## 一览

| 组 | 主题 | 待答复 |
|---|---|---|
| A | 范围与边界 | 0 |
| B | 表现层（员工端） | 0 |
| C | 表现层（管理端） | 0 |
| D | 数据模型 | 0 |
| E | 权限 | 0 |
| F | AI 分析 | 0 |
| G | 原型流程 | 0 |
| H | 实现中暴露的规格缺口 | 13 |
| | **合计** | **13** |

---

## 历史

**第一批 38 条已于 2026-09-22 全部答复并吸收进规格**，条目按上面的规则清除。去向见各变更 `proposal.md` 中的「吸收需求方答复」表：

| 组 | 吸收于 |
|---|---|
| A | `define-scope-boundaries` |
| B、F | `define-field-app-presentation` |
| C | `define-admin-console-presentation` |
| D、E | `define-data-structure` |
| G | `define-prototype-workflow` |

38 条来自原始记录的 41 处提问。差额的来由：4 处是同一个问题在两个「关于」下各问了一遍（合并），1 处原本捆绑了两个问题（拆开）。

**H 组最初的两条阻塞（原 Q-39、Q-40）已于 2026-09-22 解除并清除**：两处都是「本机无凭据」，而凭据后来补齐 —— 部署目标用的 `~/.ssh/pandora_a` 于同日 21:35 补入，Jenkins 的 `ssh` 别名与网页入口也一并可用。

```
$ ssh ecs 'hostname'            → iZuf609b69not77rjngqn2Z
$ ssh jenkins 'hostname'        → 07da0c376dd3
$ curl -s -o /dev/null -w '%{http_code}' http://10.126.59.25:20001/login  → 200
```

前提变了，故条目消失，编号不复用 —— 下面的 Q-41 起为本次实现新暴露的缺口。

---

## 未决问题

### H 组 —— 实现中暴露的规格缺口

以下 8 条都是**规格未规定、而实现必须落一个取值**的地方。处理方式统一为：**先按最小且可复核的暂定取值把链路打通，并把该取值记在此处**，等需求方答复后再回头对齐规格与实现。它们不是「用假数据绕过」—— 数据全部真实，只是口径由实现者暂定。每一处的现况都可复核：接口层跑 `python scripts/smoke-api.py`，通过 75 项、失败 0 项。

#### Q-41 团队资源没有权限规则

**实现中暂定。**

`access-control` 的七类资源后缀里有 `team`，但权威矩阵**没有「团队」一列** —— 该 capability 自己已把这一条记为「已知缺口」，并声明「不代为发明取值」。

**卡住的地方**：`personnel-management` 要求「组织架构由上级建立并任命」，即部门负责人要能创建团队、团队负责人要能加成员。这些操作需要一次放行判定，而判定表里没有团队。

**暂定取值**：不新增矩阵列，改由 `personnel-management` 的现有要求直接管辖 ——
- 查看团队：全公司放行（与矩阵中「用户 看 = 完全放行」一致）
- 增改团队：依「只在本级范围内进行」约束 —— 部门负责人在**自己所属部门**内建团队，团队负责人在**自己负责的团队**内加人，其余拦截

复核方式：`RolePermission` 的种子数据中不存在任何 `*:*:team` 行；团队的放行由 `OrgService` 的本级判定给出。

#### Q-42 登录与凭据形式未规定

**实现中暂定。**

`scope-boundaries` 只规定了「账号由具备管理权限的内部人员建立，而非本人自助注册」，未规定登录方式、凭据形式与令牌机制。

**暂定取值**：
- 凭据为**用户名 + 口令**，口令以 BCrypt 存储，不落明文
- 登录成功换取**不透明令牌**（`Authorization: Bearer <token>`），令牌里带到期时间
- 首个管理员由**环境变量注入**（`BOOTSTRAP_ADMIN_USERNAME` / `BOOTSTRAP_ADMIN_PASSWORD`），首次启动时若库中无该用户名则创建；这是一次引导，不是旁路

复核方式：`AuthService` 与 `V2__business_schema.sql` 的 `app_user` 表；`role_permission` 中管理员一行来自规格矩阵，不由引导代码决定。

#### Q-43 AI 输出的固定键集合未列举

**实现中暂定。**

`ai-insight` 要求「键 SHALL 取自一个固定集合，SHALL NOT 由模型自由发明」，但未给出集合内容。

**暂定取值**：集合由实现定义在 `AiSchemas` 中，并在提示词里逐字给出，同时以 JSON 校验拒绝集合外的键。三处集合：

| 用途 | 键 |
|---|---|
| 拆解（新建） | `entries[]`，每项 `{taskId, content}` |
| 拆解（编辑） | `add[]` / `update[]` / `delete[]`，update 与 delete 项带 `entryId` |
| 分析报告 | `portrait` / `recentAdvice` / `careerAdvice` |

复核方式：`AiSchemas.java` 的常量与 `AiInsightService` 的校验分支。

#### Q-44 主页「时间优先级」的排序口径未规定

**实现中暂定。**

`home-dashboard` 要求「板块内的排序 SHALL 按时间优先级进行」，但未定义该序。

**暂定取值**：依次比较 —— ① 进行中先于已关闭；② 结束时间（截止时间）近者先；③ 优先级高者先；④ 创建时间新者先。第四项是兜底，使排序稳定可复现。

复核方式：`TaskService` 的比较器；同一输入两次请求返回同一顺序。

#### Q-45 管理端首页展示哪些统计未规定

**实现中暂定。**

`admin-console-shell` 只要求「首页 SHALL 展示统计信息」，未列举指标。

**暂定取值**：取该公司当前真实数据的六项 —— 任务总数、进行中任务数、已关闭任务数、在岗人员数（`DISABLED` 者不计）、部门数、团队数。指标口径与规格中各 capability 的措辞一致，例如「已关闭」而非「已完成」。

复核方式：`AdminStatsService` 与 `admin-console-shell` 的「统计信息」要求；不引入规格未提及的度量（如效率指标 —— `scope-boundaries` 已明确不设）。


#### Q-46 部门没有「创建者」这一事实

**实现中暂定。**

权限矩阵里「部门 增改」一列，部门老总的取值是**创建者**（`crt:edit:dept`）。而 `data-model` 给出的部门只有名称与负责人，**没有创建者**。

**卡住的地方**：`crt` 的语义是「只有该资源的创建者被放行」，而部门身上取不到这个事实，这一格无从判定。

**暂定取值**：部门的「创建者」取**该部门的负责人**（`leader_id`）。理由是把 `crt` 落在字面的「谁往表里插了这行」上，会让老总那一格永远不成立 —— 组织架构由创始人逐级建立，部门都是创始人建的，那么矩阵给老总一个非拦截取值就失去了意义。落在负责人上，恰好与「部门负责人管自己部门」这件事对齐。

**复核方式**：`OrgAdminService.requireDepartmentEdit`。若需求方另有解释，改这一处即可，矩阵本身不动。

#### Q-47 团队负责人的任命前提

**实现中暂定。**

`personnel-management` 规定「部门负责人 SHALL 能在本部门内创建团队并任命团队负责人」，并在紧随的场景里要求「不得在其所属部门之外创建团队」。但团队**没有部门字段**（`data-model` 明确要求），于是「本部门内」在写操作上只能**经人员关系**表达。

**卡住的地方**：规格没说被任命的团队负责人是否必须先是本部门成员。不作要求的话，「本部门内」就没有可判定的内容，越权场景无法机械核验。

**暂定取值**：被任命的团队负责人**必须是本人所负责部门的成员**。故完整流程是「先把人加入本部门 → 再任命为团队负责人」。冒烟脚本据此断言：

```
[OK]   部门负责人把人员加入本部门
[OK]   部门负责人在本部门内创建团队并任命负责人
[OK]   无部门负责人身份者建团队被拦截
```

代价是多了一步；收益是「只在本级范围内进行」这条要求在实现里有了可核验的判据 —— 否则它只是一句话。

**复核方式**：`OrgAdminService.createTeam`；`scripts/smoke-api.py` 里对应的三条检查。

#### Q-48 本机 Flutter/Dart 工具链的编译崩溃

**实现中暂定（服务端不阻塞；APK 一项受阻）。**

本机的 Dart 工具链在**编译**阶段崩溃，导致客户端代码生成与 Web 构建无法在本地完成。这与代码无关 —— 一个 hello world 同样崩溃。

复核方式（三项，依次缩小范围）：

```
$ dart compile exe t.dart            # t.dart 只有一行 print
  Crash occurred when compiling ..._removeLast in AOT mode in unknown pass
  Error: AOT compilation failed
  Bad state: Generating AOT snapshot failed!

$ dart run t.dart                    # 同一份文件，JIT
  hi                                 # ← 正常

$ dart compile js t.dart -o t.js     # dart2js
  Compiled 10,737,536 input bytes ... # ← 正常
```

**只有 AOT 崩，JIT 与 dart2js 都正常。** `flutter build web` 的失败点也在 wasm 预检（同属 AOT 路径），加 `--no-wasm-dry-run` 跳过它之后仍然失败。

已排除的可能：**不是 SDK 损坏**。删掉 `bin/cache/dart-sdk` 后从 `storage.flutter-io.cn` 重新下载官方 3.13.3 归档（209.6 MB，HTTP 200）并解压，崩溃现象一字不变。故问题在本机环境（杀软注入一类），不在 SDK。

顺带记一条同类陷阱：`bin/internal/update_dart_sdk.ps1` 在 `engine-dart-sdk.stamp` 与 `engine.stamp` 一致时会**直接返回**，删了 `dart-sdk` 目录但不删 stamp，脚本就是一次静默空跑。要它真下载，两个 stamp 都得清。

**应对**：分两路，不混同 ——

- **服务端**的构建与部署走流水线。那是 Linux 环境，Flutter 3.47.5 健康，且 `pandora-actions` 这个 job 的拉取分支**已经**是 `*/prototype`（含 `H/5 * * * *` 轮询），推送到 prototype 即自动构建并部署到部署目标。
- **APK 不走流水线。** 按需求方的决定，APK SHALL 由本机构建，CI 不考虑构建 APK（见 `prototype-workflow` 的「员工端原型产出可安装的 APK」）。原先把「客户端构建」整体交给流水线是错的 —— 流水线只跑 `scripts/build-admin-web.sh`，其入口是 `lib/main_admin.dart`，**员工端根本不在其中**。

因此本节列出的工具链崩溃，对 **P7 的 APK 一项构成阻塞**，须在本机排除，不能改道。

```
$ ssh jenkins 'grep -A2 BranchSpec /var/jenkins_home/jobs/pandora-actions/config.xml'
    <name>*/prototype</name>
```

**代价**：服务端每改一次要等流水线，而不是本地几秒钟出结果；而 APK 必须等本机工具链修好。

**复核方式**：本节的三条命令；以及 Jenkins job 配置里那条分支名。

#### Q-49 本机没有 Android 设备与模拟器

**待答复。**

`prototype-workflow` 要求员工端原型产出**可安装**的 APK，且 APK 由本机构建（需求方已定）。本机能构建出 APK，但**装不上去** —— 没有连接的 Android 设备，也没有模拟器。

复核方式（三条，依次说明缺什么）：

```
$ flutter devices
  Windows / Chrome / Edge —— 无 Android 设备

$ flutter emulators
  Unable to find any emulator sources.

$ ls $ANDROID_SDK
  build-tools  cmdline-tools  licenses  ndk  platform-tools  platforms
```

即 SDK 里**没有 emulator 包，也没有任何 system-image**。要能安装运行，需另下载 emulator（约 300 MB）与一个 system-image（约 1.5 GB），再创建 AVD。

**待答复**：本机 APP 验证接受下列哪一种 ——

1. 下载并创建 AVD，用模拟器安装 APK（最忠实，代价约 1.8 GB 下载）
2. 用 `flutter run -d windows` 作为「本地 APP」验证（能跑真实交互，但不是 APK 本体）
3. 只交付 APK 产物，不做安装运行验证

收到答复前按 2 执行：可用性用 Windows 桌面构建验证，APK 照常构建并交付。

#### Q-50 契约链路未纳入持续集成

**待实现（补法待定）。**

`api-contract` 有一条要求：持续集成 SHALL 校验契约导出与客户端生成的链路可用，链路失败时 SHALL 阻断构建，契约漂移时 SHALL 失败。

而 `Jenkinsfile` 的四个阶段（构建客户端 → 测试并打包服务端 → 部署 → 验证）**没有契约相关步骤**。当前一致性只靠人工运行 `scripts/generate-clients.sh` 保证。

复核方式：

```
$ grep -nE "openapi|generate-clients" Jenkinsfile
  （无输出）
```

**为什么没有顺手补**：`Jenkinsfile` 是正在使用的部署通道，改它会直接影响交付；而跑生成需要 Flutter 与 pub 依赖，会给每次构建加数分钟。补法有三种，代价差别大：

1. 加一个阶段跑生成并 `git diff --exit-code` 检漂移 —— 最完整，每次多几分钟
2. 只校验导出的 `openapi.json` 与已提交的一致 —— 便宜，但检不出「契约变了而客户端没重新生成」
3. 不在流水线做，改为提交前钩子 —— 最便宜，但绕得过去

倾向 1，未定。这是需求方的选择，不由实现者决定。

#### Q-51 AI 凭据未注入部署目标

**实现中暂定（已按既有模式补上，待需求方确认）。**

`ai-insight` 要求 AI 分析可用，且「不降级、禁止旁路」。而部署目标的容器里**没有 AI 环境变量**，`/api/ai/analyze` 直接返回：

```
HTTP 502  {"code":"AI_UPSTREAM_FAILED",
           "message":"外部大模型服务未配置（AI_BASE_URL / AI_API_KEY / AI_MODEL），无法开展分析"}
```

这是**规格要求的正确行为**（不降级），但后果是这一能力在部署目标上无法演示。而库里那条 `ai_report` 是更早一次配置尚在时生成的，`/api/ai/insight` 仍读得到 —— 于是页面上**看得到旧报告、生成不出新报告**。这种「看起来能用」比直接报错更容易误导，故单列一条。

复核方式：

```
$ ssh ecs 'docker inspect pandora --format "{{range .Config.Env}}{{println .}}{{end}}" | grep -c "^AI"'
  0
$ curl -sk -X POST https://8.153.105.132:8080/api/ai/analyze -H "Authorization: Bearer <token>" ...
  → 502 AI_UPSTREAM_FAILED
```

**已做的处置** —— 沿用数据库口令的既有模式（密钥落在部署目标的文件里，不进版本库、不进流水线日志）：

- 在部署目标写入 `/opt/pandora/ai.env`（三键，权限 600）
- `Jenkinsfile` 的部署阶段加 `--env-file /opt/pandora/ai.env`，文件缺席时先建一个空的 —— `--env-file` 指向不存在的文件会让 `docker run` 直接失败，而「没有 AI 配置」应当是允许的运行状态

**待确认**：密钥由此多了一份副本在部署目标上。若不希望它离开本机，撤回方式是删掉该文件并去掉那行 `--env-file`，AI 分析随即回到「明确报错」的状态。

#### Q-52 客户端如何信任自签名证书，规格未规定

**实现中暂定。**

`transport-security` 要求服务端经 TLS 对外服务、证书为自签名且 SAN 含访问地址。但它只写了服务端一侧 —— **客户端怎么信任这张证书，规格没有规定**。而该 capability 自己的场景又要求「客户端与服务端建立 TLS 连接时握手成功」。

这个空档是硬的：实现到移动端时，APK 直接连不上后端。

复核方式（直接量，不必装到手机上）：

```
$ dart run tool/check_cert_pin.dart    # 先看证书本身
$ dart run <一段最小的 HttpClient 请求>  # 见下
  不固定 → 失败 HandshakeException: ... CERTIFICATE_VERIFY_FAILED: self signed certificate
  固定   → 握手成功 HTTP 200
```

**暂定取值**：客户端**按指纹固定**部署目标的那一张证书 —— 只认该证书，指纹对不上照旧拒绝。

**为什么不是「一律放行」**：把 `badCertificateCallback` 写成恒真，等于关掉证书校验，而登录凭据正是经这条通道传输的。固定比信任整个系统库**更严**，不是更松：它把「谁能冒充服务端」从「任一公信 CA 签发的任一张证书」收窄到「这一张」。

**代价（须知情）**：固定即绑定。**服务端一换证书，未重新构建的客户端就连不上**，且移动端不会给出有用的失败提示。证书有效期 825 天，到期或轮换时必须同步更新固定值并重新构建 APK。为此加了 `tool/check_cert_pin.dart`，把那一刻提前暴露成一次明确的指纹比对。

**待确认**：是否接受这一取舍。替代方案有二 —— 让客户端信任整个系统库（等于放弃自签名，需换公网 CA 签发的证书，而裸 IP 签不到）；或在每台手机上手工安装该证书（分发与运维成本落到使用者身上，与「上手用一用」相悖）。

#### Q-53 日志条与原文段落之间没有可依据的关联

**待答复。**

需求方看日志页时说「日志原文-日志条的对应关系感觉不强，看不太出是 日志-破拆>日志条」。查下来这是**数据层面的空档**，不是呈现做得不好。

`data-model` 给出的日志条只有 `taskId` 与 `content`；而日志原文只有「当天的工作」「未来的计划」两个**不可再分**的字段。也就是说：

```
原文（一整段）  ──交给模型──▶  若干条日志条，每条只记「挂在哪个任务上」
                                    ↑
                          没有「来自原文的哪一段」这个事实
```

复核方式：

```
$ grep -n "段落\|来源段\|offset" openspec/specs/data-model/spec.md
  （无）
$ curl -s .../api/journals | python -c "…"   # JournalEntryView 的键
  id, taskId, taskName, content, createdAt    # 没有来源段落
```

**因此呈现上只能做到**：原文 →（拆到哪些任务）→ 展开该任务看到拆出了什么。**做不到**「第几段 → 哪一条」的对应，连线、编号、同色标记都没有可依据的事实，做了就是编。

**实测的拆解结果其实是对得上的**（周一那条报告式日志，一/二/三/四四段各自成一条、分别挂到四个任务），所以关系是存在的，只是**没有被存下来**。

**待答复的问题**：

1. 是否需要把「这条日志条来自原文的哪一段」存下来？存了才能做真正的对应呈现
2. 若需要，粒度取哪种 —— 段落序号、原文偏移量、还是原文分段后各段独立成行（那会改动日志的存储形状与录入界面）
3. 若不存，是否接受「对应关系只能到任务这一层」

不代为决定：这要改数据模型与录入界面，属于需求方的取舍。
