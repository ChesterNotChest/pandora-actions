# 本机 HTTP / JVM 采集

在仓库根目录运行。需要 Docker Desktop 或本机 Linux Docker、Compose v2、Bash、OpenSSL、Maven、JDK 17+ 和 Python 3.10+。Windows 使用 Git Bash。构建时需要依赖源，施压时三个容器只共享 `network_mode: none` 的 lo，不发布端口，不读取工作站的 .env 或访问 ECS。OSS 配置仅指向 localhost，外部模型未配置，日志只验原文保存及回读。不要将本机结果外推到线上。

```bash
bash performance/runtime.sh build
bash performance/runtime.sh calibrate
bash performance/runtime.sh measure
```

每次调用首行给出 run ID，工作文件在 `performance/.runtime/<run>/<档位>/`。每档独立启动空 MySQL 8.4，按仓库的 V48、组织预检、后续 Flyway 顺序迁移，核对合成数据和空会话，退出时清理该次 Compose 项目及匿名卷。每轮保持同一个服务包。数据库为一次性测试库，关闭 binlog 以便 V62 创建触发器，启用 performance_schema 记录窗口内表行读取增量。一次性随机口令和会话只在测试中使用。

`observe.sh` 在应用容器用 jcmd、jstat、ss、pidstat 和 vmstat 做实测。Probe.java 通过本地 Attach 连接 PID 1，按端口选择 Tomcat 注册域。JMX 开始及结束快照包围每个窗口，另有每 5 秒定时采集，登录窗口即使短于 5 秒也有差值。仅回环可见的 9191 用于同步标记。以同一 Linux 内核的 UTC 时钟关联 Locust、JVM 和 MySQL。Windows 主机的其他进程不在 vmstat 范围内。

本 change 使用独立的 Locust HttpUser 驱动两组业务流量。登录按每档 5 批，校准只跑 1 批。每人独立会话、查询及 ETag，冷首轮核对列表、月视图和未读数。稳定对照冻结写入。混合中月视图每 15 秒，前台通知首页和主动浏览各每 60 秒，按账号错峰，日志每人一次。修订范围变化后单列重算，末尾用员工编辑任务验证员工月视图和负责人通知变化。只覆盖本设施需要的同步窗口，模块 B 后台 45 分钟扫描及设施 A SQL 分析分别交付。
