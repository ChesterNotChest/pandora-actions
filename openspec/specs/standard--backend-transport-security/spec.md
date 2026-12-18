# standard--backend-transport-security Specification

## Purpose

服务端一侧对外流量的加密与来源地址信任边界：以 TLS 提供服务并拒绝明文、证书自签名且 SAN 含实际访问地址、证书与口令经挂载与环境变量注入而不进镜像，明确生产配置下缺少 TLS 时拒绝启动，非生产未注入时保持原行为；客户端来源地址默认取直接 TCP 对端，只有显式配置的可信代理才采信当前实现支持的转发头。客户端如何信任这张证书由 `standard--client-certificate-trust` 规定，本规格只承担服务端证书与来源地址提取职责。

## Requirements

### Requirement: 对外服务使用加密传输

生产服务端 SHALL 由应用自身通过 TLS 对外提供服务，客户端与生产服务端之间的全部流量 SHALL 加密。非生产本地/测试环境可按以下默认关闭规则使用明文，不扩大到生产。

认证落地后，凭据会经此通道传输 —— 明文传输凭据不是可接受的取舍。

#### Scenario: HTTPS 可访问
- **WHEN** 以 HTTPS 访问管理端根路径
- **THEN** 返回正常页面

#### Scenario: HTTPS 下深层路由可用
- **WHEN** 以 HTTPS 直接访问管理端的深层路由
- **THEN** 正常渲染该路由对应的界面

#### Scenario: 健康检查端点经 HTTPS 可用
- **WHEN** 以 HTTPS 访问健康检查端点
- **THEN** 返回健康状态

### Requirement: 明文请求不可用

服务端 SHALL NOT 在加密端口上接受明文请求。

#### Scenario: 明文请求被拒
- **WHEN** 对加密端口发起明文 HTTP 请求
- **THEN** 请求被拒绝，不返回页面内容

### Requirement: 证书为自签名且包含访问地址

证书 SHALL 由自签名方式签发，且 SHALL 在 SAN 中包含实际访问所用的 IP 地址。

本部署目标在阿里云，未备案域名被网络层拦截，只能以 IP 访问；而公网 CA 不为裸 IP 签发证书。自签名是此环境下的唯一可行路径。

只写 CN 不写 SAN 的证书会被现代浏览器拒绝，因此 SAN 是必需项而非可选。

本规格只规定服务端提供的证书。客户端一侧如何信任它 —— 系统信任的正常证书链照常通过、被固定主机按证书 SHA-256 指纹校验、Web 形态交由浏览器 TLS 机制 —— 由 `standard--client-certificate-trust` 规定。握手成功是两侧各自责任共同成立的结果：服务端提供合规证书，客户端完成信任判定；本规格不重复客户端规则。

#### Scenario: 证书包含 IP SAN
- **WHEN** 检查服务端返回的证书
- **THEN** 其 SAN 中包含部署目标的公网 IP

#### Scenario: 证书可用且未过期
- **WHEN** 服务端提供的证书在有效期内，且客户端按 `standard--client-certificate-trust` 完成信任判定
- **THEN** 握手成功，证书在有效期内

#### Scenario: 任一侧不成立则握手失败
- **WHEN** 服务端未提供合规证书，或客户端未按 `standard--client-certificate-trust` 判定为可信任
- **THEN** 握手不成功，不因另一侧成立而放行

#### Scenario: 证书为自签名
- **WHEN** 检查证书的签发者与主体
- **THEN** 两者相同，非受信任 CA 签发

### Requirement: 证书不内嵌于镜像

证书与私钥 SHALL 存放于镜像之外，SHALL NOT 打进应用镜像。

自签名证书有有效期，换证书时不应重建镜像，也不应重新走一遍流水线。

#### Scenario: 镜像中不含证书
- **WHEN** 检查应用镜像内容
- **THEN** 不包含任何证书或私钥文件

#### Scenario: 换证书不需要重建镜像
- **WHEN** 替换挂载卷中的证书文件并重启容器
- **THEN** 新证书生效，镜像未被重建

#### Scenario: 容器能读取证书
- **WHEN** 容器以非 root 用户运行
- **THEN** 该用户对证书文件及其所在目录均有访问权限

### Requirement: 配置默认关闭且经环境变量启用

非生产 TLS 配置 SHALL 默认关闭，并经环境变量注入启用参数，不内嵌于镜像。显式生产配置（prod）下应用 SHALL 校验 TLS 已启用且证书配置完整；缺失时启动失败，不回退明文或依赖其他入口代替该校验。

关闭时仅非生产环境保持原明文行为。容器生产部署必须显式启用生产配置并挂载证书，由应用终止 TLS。

#### Scenario: 未注入配置时以明文运行
- **WHEN** 非生产容器未提供 TLS 相关环境变量
- **THEN** 应用以明文 HTTP 正常启动，行为不变

#### Scenario: 生产缺少 TLS 拒绝启动
- **WHEN** 显式以 prod 配置启动但 TLS 未启用或缺少必需证书配置
- **THEN** 应用拒绝启动，不绑定明文服务，不降级继续运行

#### Scenario: 注入配置后启用加密
- **WHEN** 启动容器时提供了证书路径与口令
- **THEN** 应用以 HTTPS 启动

#### Scenario: 镜像中不含环境相关的配置值
- **WHEN** 检查镜像内容
- **THEN** 不包含证书路径、口令或任何环境相关的配置值

### Requirement: 健康检查兼容两种状态

容器健康检查 SHALL 在启用与未启用 TLS 两种状态下均能正确探活。

#### Scenario: 未启用 TLS 时探活成功
- **WHEN** 非生产容器以明文模式启动
- **THEN** 健康检查判定为健康

#### Scenario: 启用 TLS 时探活成功
- **WHEN** 容器以加密模式启动
- **THEN** 健康检查判定为健康，而不是因协议不符误判为不健康

### Requirement: 客户端来源地址默认取直接 TCP 对端
服务端解析客户端来源地址时 SHALL 默认使用 TCP 直接对端地址（`HttpServletRequest.getRemoteAddr()`）。未配置可信代理，或直接对端未命中可信列表时，服务端 SHALL 忽略 `X-Forwarded-For`；SHALL NOT 仅因直接对端位于私网或回环地址而采信该头。直接对端地址 SHALL 去除首尾空白，并在为方括号包裹的 IPv6 字面量时去除外层方括号；无有效地址时 SHALL 使用 `unknown`。

#### Scenario: 默认忽略转发头
- **WHEN** 未配置 `AUTH_TRUSTED_PROXIES`，请求直接来自私网或回环地址并携带 `X-Forwarded-For`
- **THEN** 来源地址仍为直接对端地址，私网/回环不自动获得信任

#### Scenario: 未命中可信列表
- **WHEN** 已配置可信代理，但直接对端不在列表中，请求携带 `X-Forwarded-For`
- **THEN** 来源地址仍为直接对端地址

### Requirement: 可信代理配置只接受显式地址或 IPv4 CIDR
可信代理列表 SHALL 只来自部署配置 `AUTH_TRUSTED_PROXIES`（`pandora.auth.trusted-proxies`），SHALL 为逗号分隔的显式 IP 地址或 IPv4 CIDR；空值或全空条目 SHALL 表示没有可信代理。显式地址 SHALL 支持 IPv4 与 IPv6 字面量，SHALL NOT 接受主机名；CIDR SHALL 只支持 IPv4，前缀长度 SHALL 在 0–32。配置条目 SHALL 去除首尾空白，空条目 SHALL 被忽略；主机名、IPv6 CIDR、无效 IPv4、越界前缀等非法条目 SHALL 使应用启动失败，SHALL NOT 静默忽略。

#### Scenario: 空配置没有可信代理
- **WHEN** `AUTH_TRUSTED_PROXIES` 未配置、为空或只含空条目
- **THEN** 可信代理列表为空，任何直接对端都不会触发转发头采信

#### Scenario: 非法配置启动失败
- **WHEN** `AUTH_TRUSTED_PROXIES` 包含主机名、IPv6 CIDR 或越界前缀
- **THEN** 应用启动失败，不静默忽略该配置

### Requirement: 可信代理匹配只针对直接对端
显式地址匹配 SHALL 去除首尾空白后按大小写不敏感精确比较（直接对端为方括号 IPv6 时去除方括号）；IPv4 CIDR SHALL 将直接对端与网段都解析为 32 位整数后按前缀掩码比较。IPv6 显式地址 SHALL NOT 做压缩/展开规范化，IPv6 CIDR SHALL NOT 被支持。只有直接对端命中列表时，服务端才 SHALL 采信 `X-Forwarded-For`。

#### Scenario: 精确可信对端
- **WHEN** 直接对端地址等于 `AUTH_TRUSTED_PROXIES` 中的显式地址
- **THEN** 该请求被认定为来自可信代理，可进入转发头处理

#### Scenario: IPv4 CIDR 可信对端
- **WHEN** 直接对端地址落在 `AUTH_TRUSTED_PROXIES` 配置的 IPv4 CIDR 内
- **THEN** 该请求被认定为来自可信代理，可进入转发头处理

### Requirement: 可信对端的 X-Forwarded-For 只取首段
当直接对端命中可信列表，且请求带有非空 `X-Forwarded-For` 时，来源地址 SHALL 取该头第一个逗号分隔段的 `trim()` 结果；首段为空时 SHALL 回退到直接对端地址。首段 SHALL 只做首尾空白去除，不再去方括号、端口或做其他规范化。服务端 SHALL NOT 继续读取后续段，SHALL NOT 校验首段是否为合法 IP，SHALL NOT 使用 RFC 7239 `Forwarded`、`X-Real-IP` 或其他转发头，也 SHALL NOT 执行逐跳或整条链校验。

#### Scenario: 采信首段
- **WHEN** 可信代理转发的 `X-Forwarded-For` 为 `198.51.100.7, 10.1.2.3`
- **THEN** 来源地址为 `198.51.100.7`，不是最后一段或代理地址

#### Scenario: 首段为空回退
- **WHEN** 直接对端可信，但 `X-Forwarded-For` 为空、空白或以逗号开头导致首段为空
- **THEN** 来源地址回退为直接对端地址

#### Scenario: 仅逗号或逗号后只有空白
- **WHEN** 可信代理的 `X-Forwarded-For` 为 `,`、`,,,`，或逗号后只有空白
- **THEN** 首段为空，来源地址回退为直接对端地址，不因该头报错

#### Scenario: 不解析其他转发头
- **WHEN** 请求只携带 `Forwarded` 或 `X-Real-IP`，未携带 `X-Forwarded-For`
- **THEN** 来源地址仍为直接对端地址

## 边界与依赖

本规格只冻结当前实现的来源地址提取：默认直接 TCP 对端；只有直接对端命中显式可信代理配置时，才采信 `X-Forwarded-For` 的首个逗号分隔段。当前实现不支持 RFC 7239 `Forwarded`、`X-Real-IP`、IPv6 CIDR、逐跳验证或任意多层代理/CDN 链，且不把首段校验为合法 IP；IPv6 显式地址按当前实现的字符级允许集识别，未做完整地址校验，也不做压缩/展开规范化。多层代理/CDN 的来源链构造、清洗和逐跳校验不在本规格内，需由部署规范另行明确；当前实现不宣称覆盖任意代理链。来源地址在登录失败频控与认证事件观测中的使用见 `backend--user`。

## CodeArts 关联

本次新增的来源地址/可信代理条款尚未单独同步到 CodeArts；以下保留既有传输安全关联，新增条款以本规格正文为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 健康检查兼容两种状态、可信代理匹配只针对直接对端、可信代理配置只接受显式地址或 IPv4 CIDR、可信对端的 X-Forwarded-For 只取首段、客户端来源地址默认取直接 TCP 对端、对外服务使用加密传输、明文请求不可用、证书不内嵌于镜像、证书为自签名且包含访问地址、配置默认关闭且经环境变量启用 |
| 公共能力 | Feature | [71163420 传输安全](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163420) | 健康检查兼容两种状态、可信代理匹配只针对直接对端、可信代理配置只接受显式地址或 IPv4 CIDR、可信对端的 X-Forwarded-For 只取首段、客户端来源地址默认取直接 TCP 对端、对外服务使用加密传输、明文请求不可用、证书不内嵌于镜像、证书为自签名且包含访问地址、配置默认关闭且经环境变量启用 |
| 公共能力 | Story | [71163421 TLS 对外服务并拒绝明文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163421) | 健康检查兼容两种状态、对外服务使用加密传输、明文请求不可用 |
| 公共能力 | Story | [71163422 自签名证书、外置与默认关闭](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163422) | 证书不内嵌于镜像、证书为自签名且包含访问地址、配置默认关闭且经环境变量启用 |
| 公共能力 | Story | [71305949 可信代理与来源地址](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305949) | 客户端来源地址默认取直接 TCP 对端、可信代理配置只接受显式地址或 IPv4 CIDR、可信代理匹配只针对直接对端、可信对端的 X-Forwarded-For 只取首段 |
