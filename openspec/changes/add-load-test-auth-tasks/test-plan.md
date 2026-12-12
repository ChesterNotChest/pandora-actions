# Test Plan

## 模块 A机械检查

skip_specs: true，无规格场景映射。以下定位为计划交付，勾选仅表示检查和断言映射已核实。

- Test/check:
  - [ ] performance/auth-tasks.jmx::login-batch
- Assertion scope: 检查业务成功、令牌非空且可用于本人会话，按批次记录成功数、耗时和吞吐，排除会话探测耗时。

- Test/check:
  - [ ] performance/auth-tasks.jmx::task-list
- Assertion scope: 按角色分别请求默认页、组合筛选和深页，固定排序和页大小，对照预期 ID 集合、总数与分页边界，记录各组 P95。

## 复审补充检查

- Test/check:
  - [ ] performance/auth-tasks.jmx::login-batch
  - [ ] performance/auth-tasks.jmx::auth-me-probe
  - [ ] performance/auth-tasks.jmx::task-default
  - [ ] performance/auth-tasks.jmx::task-filter
  - [ ] performance/auth-tasks.jmx::task-deep
  - [ ] performance/auth-tasks.jmx::task-full
  - [ ] performance/auth-tasks.jmx::task-stable-early
  - [ ] performance/auth-tasks.jmx::task-invalidated-recompute
- Assertion scope: | 标签（员工与负责人各自独立） | GET /api/tasks 参数 | 员工 total/last | 负责人 total/last | |---|---|---|---| | task-default | page=0&size=20 | 60/false | 600/false | | task-filter | keyword=PERFMATCH&mineOnly=true&page=0&size=20 | 30/false | 30/false | | task-deep | 员工 page=2，负责人 page=29，size=20 | 60/true | 600/true |  独立数据集含 5 部门、每部门 2 团队、50 账号（5 部门负责人和 45 员工），每人 60 个未归档自有任务、其中 30 个含 PERFMATCH；共 3000 个任务，无跨部门关联。员工可见 60／不可见 2940，负责人可见本部门 600／不可见 2400。用固定业务排序及 ID 作为同值对照，并由种子清单按实际 API 排序生成逐页预期 ID；试跑冻结并校验清单，逐标签断言 total、按序 ID、last。各档由模块 A 恢复同一测试库快照和会话，复核组织及角色数据。GET /api/auth/me 使用 auth-me-probe 独立标签，断言 data.user.userId 和 username 匹配线程账号；排除探测耗时。集中登录每档重复 5 批，每批每人一次。

按修订设计核对独立标签与交付字段。

- Assertion scope: 负责人深页 page=29，last=true，员工保持 page=2；同一键提前 304 要求原 ETag、空正文及列表 SQL 次数为 0（独占窗口，扣除准备请求）；修改可见任务后应返回 200、新正文与 ETag。
