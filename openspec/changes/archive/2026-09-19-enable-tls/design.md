## Context

实现前已实测确认环境约束（见 proposal.md）：阿里云对未备案域名做网络层拦截，只能以 IP 访问，因此只能用自签名证书。

本变更的实现在规格之前完成 —— 因为 IP SAN 的有效性、挂载卷的权限行为这些必须先跑才知道，写规格时无法凭推测确定。规格按实测结果回填。

## Goals / Non-Goals

**Goals**

- 传输加密，为认证落地扫清前提
- 换证书不需要重建镜像
- 不启用时行为与之前完全一致

**Non-Goals**

- 受信任证书（环境不允许）
- 反向代理（Spring Boot 直接终结 TLS，不增加容器）
- 自动续期（825 天有效期，课程周期内不会到期）

## Decisions

### D1. Spring Boot 直接终结 TLS，不引入反向代理

```
被考虑的方案                    放弃原因
──────────────────────────     ──────────────────────────
nginx/caddy 反向代理终结 TLS    多一个容器；证书、代理配置多一层要维护
Spring Boot 直接配 TLS          ← 采用，改动最小，保持单容器
```

注意：spec 中「不存在独立的前端静态资源服务」禁的是**托管前端页面**，不是「终结 TLS」。加反向代理不违反那条，但此处没有采用的必要。

### D2. 证书走挂载卷，不打进镜像

自签名证书 825 天到期。换证书时若证书在镜像里，就要重走一遍流水线。

```
/opt/pandora/certs/pandora.p12    →  容器内 /certs/pandora.p12（只读挂载）
```

**权限是这一步的坑**（实测踩到）：

```
容器内应用以 uid 100 运行（Dockerfile 的 adduser）
挂载保留源目录的权限位

目录 700 root:root  →  uid 100 连【进入目录】都不行
                       文件权限再对也读不到
                       → java.io.FileNotFoundException: Permission denied
```

**目录与文件都要改属主**，只改文件不够。这个失败只在真跑时出现，编译与测试都发现不了。

### D3. 配置默认关闭，经环境变量注入

```yaml
server:
  ssl:
    enabled: ${SSL_ENABLED:false}        # 默认关闭 → 行为不变
    key-store: ${SSL_KEYSTORE:}
    key-store-password: ${SSL_KEYSTORE_PASSWORD:}
    key-store-type: ${SSL_KEYSTORE_TYPE:PKCS12}
```

与 `server.port` 同样的模式。好处：

- 未注入时行为与引入前完全一致，不破坏既有部署
- 证书路径与口令不进镜像
- 换证书只改 `docker run` 的参数

### D4. 健康检查先试 HTTPS 再退回 HTTP

```dockerfile
CMD wget ... "https://127.0.0.1:${SERVER_PORT:-8080}/actuator/health" ... \
 || wget ...  "http://127.0.0.1:${SERVER_PORT:-8080}/actuator/health" ... \
 || exit 1
```

镜像不该区分「TLS 版」与「明文版」—— 那会让镜像与部署配置耦合。让探针自己适配。

`--no-check-certificate` 是必需的（自签名）。

### D5. 证书口令当前复用数据库口令

**这是已知的简化，不是设计意图。**

分离需要重建证书，而当前收益低。记为待改进项。

## Risks / Trade-offs

| 风险 | 缓解 |
|---|---|
| 浏览器显示证书警告 | 自签名的必然代价，已确认可接受；演示前可在演示机导入证书 |
| 证书口令与数据库口令共用 | 已知简化，记录在案 |
| 明文端口从 200 变为 400 | 这是期望行为（拒绝明文），但需通知可能依赖明文访问的调用方 |
| 证书到期（2028-12） | 有效期长于项目周期；换证书是「替换文件 + 重启容器」 |
