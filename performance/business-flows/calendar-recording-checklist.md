# 日历视图录制步骤清单

目标：在本机 Android 模拟器使用测试构建访问 `http://127.0.0.1:18080`，按下面的真实操作顺序抓取业务请求，写入脱敏的 `calendar-capture.json`。

## 环境前置

1. 启动共享 GUI 后端与 MySQL（端口保持 `18080`、`33306`，profile 保持 `dev,loadtest`），并完成业务夹具播种。
2. 模拟器可访问宿主机映射地址 `http://127.0.0.1:18080`（Android 模拟器需要按实际宿主机映射地址配置测试构建；HTTPS 代理信任仅限录制环境）。
3. 使用具备可见任务与日历夹具的测试账号登录；不要把真实令牌、密码、Cookie 写入录制文件。

## 操作与请求对应

| 顺序 | 实际操作 | 预期业务请求 | 记录要点 |
| --- | --- | --- | --- |
| 1 | 打开应用日历页（默认月视图） | `GET /api/tasks` | 记录 `status`、`associatedOnly=true`、`rangeStart`/`rangeEnd`、`page`、`size` 与可见任务 |
| 2 | 月视图点击日期或任务行进入周视图 | 仅当页面真实发起请求时记录 `GET /api/tasks` | 若切换为本地数据切换而页面没有发请求，`local_only=true` 且 `request=null` |
| 3 | 周视图点击日期进入日视图 | 仅当页面真实发起请求时记录 `GET /api/tasks` | 同上；不要人为补造请求 |
| 4 | 周视图或日视图点击可见任务打开详情 | `GET /api/tasks/{task_id}` | 记录实际选择的 `task_id` 或回放占位符 `{{task_id}}` |
| 5 | 返回并退出 | 记录实际操作，不额外补请求 | 检查清单内无认证头、令牌、密码 |

## 脱敏与检查

- 捕获后去除 `Authorization`、`Cookie`、令牌、密码和原始会话标识；顶层写 `"recorded": true`、`"redacted": true`，并注明来源为本机 Android 模拟器。
- 回放仅执行 `local_only` 为假且含 `method/path/params` 的实际业务请求，本地切换不发起请求。
- 完成后运行：

```bash
python performance/business-flows/checks.py calendar-capture \
  --capture performance/business-flows/calendar-capture.json \
  --jmx performance/business-flows.jmx \
  --flow performance/business-flows/flow.groovy
```

## 当前录制状态

2026-12-17 已在本机 Android 15 模拟器（`emulator-5554`，应用包 `com.pandora.actions`）完成实际操作录制并写入 `calendar-capture.json`：

- 打开「视图」进入默认月视图：观察到应用发出的 6 个月网格 `GET /api/tasks` 查询，已按实际顺序记录，日期使用夹具动态占位符；
- 点击日期进入周视图：观察到周范围 `GET /api/tasks` 查询；
- 点击日期进入日视图：观察到日范围 `GET /api/tasks` 查询；
- 点击可见任务 `work-1` 打开详情：观察到 `GET /api/tasks/1`，清单以 `{{task_id}}` 从夹具取值回放。

录制清单已脱敏，未包含令牌、密码或原始会话标识；回放仅包含上述实际观察到的任务列表和任务详情请求。日视图渲染时应用额外发出的用户资料等辅助请求不属于日历列表/详情回放范围，未纳入清单。运行 `check_calendar_capture` 与单次路径核对均已通过。
