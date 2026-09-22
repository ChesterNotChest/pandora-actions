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
| H | 原型构建的凭据阻塞 | 2 |
| | **合计** | **2** |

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

---

## 未决问题

### H 组 —— 原型构建的凭据阻塞

原型构建（`build-prototype`）的 P1 ~ P6 不需要外部凭据，P7「真实部署」需要。以下两条同源：**本机没有任何通往部署链路的凭据**。

#### Q-39 部署目标的 SSH 私有钥不在本机

**待答复。**

原型要求连接真实后端并部署到既有目标，而部署目标 `8.153.105.132` 的 SSH 认证在本机不通过。

复核方式与实测输出：

```
$ ssh -o BatchMode=yes root@8.153.105.132 hostname
root@8.153.105.132: Permission denied (publickey,password).

$ ssh -i ~/.ssh/id_ed25519 root@8.153.105.132 hostname
root@8.153.105.132: Permission denied (publickey,password).

$ ssh -i ~/.ssh/id_ed25519_training_server_backend root@8.153.105.132 hostname
root@8.153.105.132: Permission denied (publickey,password).
```

本机 `~/.ssh/` 只有两把私钥：`id_ed25519`（通用）与 `id_ed25519_training_server_backend`（`~/.ssh/config` 指向 `39.105.95.40`，非本目标）。**没有一把能登录部署目标**。

目标本身是活的 —— 这不是网络问题：

```
$ curl -k -s https://8.153.105.132:8080/actuator/health
{"components":{"db":{...,"status":"UP"},...},"status":"UP"}
```

**影响**：P7 无法执行。既有部署是 master 的构建（骨架，无业务接口），原型无法上机。

**需要**：部署目标的 SSH 私钥（对应 Jenkins 凭据 `ecs-deploy-key` 的那把），或等效的部署通道。

#### Q-40 部署流水线的拉取分支需切到原型分支

**待答复。**

`prototype-workflow` 要求「部署流水线的拉取分支 SHALL 相应切换到原型所在分支」。该切换在 Jenkins 平台上完成，而本机不可达 Jenkins。

复核方式：仓库内无 Jenkins 地址，`ci/Dockerfile` 的注释只说明它跑在学校的 Ubuntu 宿主机上。

**影响**：同 Q-39，属 P7。切换动作本身是平台操作，不在版本库内，无法由提交完成。

**需要**：Jenkins 的访问方式，或由需求方代为把流水线的拉取分支切到 `prototype`。

> **两条均未以假数据或旁路绕过。** 原型连接真实后端这一约束不因部署受阻而放宽 —— 本机可运行服务端并与真实数据库、真实模型服务连通，故 P1 ~ P6 的正常验证路径成立，无需降级。
