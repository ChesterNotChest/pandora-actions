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

## 当前缺口

本机目前没有可用的 Android 模拟器运行时（无 emulator、无 system-images、无 AVD，`adb devices` 为空且虚拟化未启用），因此本清单尚未产生录制结果，`calendar-capture.json` 明确标记为 `blocked`，不伪造录制步骤。
