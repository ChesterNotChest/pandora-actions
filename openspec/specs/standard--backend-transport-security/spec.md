# standard--backend-transport-security Specification

## Purpose

服务端一侧对外流量的加密：以 TLS 提供服务并拒绝明文、证书自签名且 SAN 含实际访问地址、证书与口令经挂载与环境变量注入而不进镜像，未注入时行为与引入本能力前一致。客户端如何信任这张证书由 `standard--client-certificate-trust` 规定，本规格只承担服务端证书职责。

## Requirements

### Requirement: 对外服务使用加密传输

服务端 SHALL 通过 TLS 对外提供服务。客户端与服务端之间的全部流量 SHALL 加密。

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

TLS 配置 SHALL 默认关闭，SHALL 经环境变量注入启用参数，SHALL NOT 内嵌于镜像。

关闭时行为 SHALL 与未引入本能力时一致。

#### Scenario: 未注入配置时以明文运行
- **WHEN** 启动容器时未提供 TLS 相关环境变量
- **THEN** 应用以明文 HTTP 正常启动，行为不变

#### Scenario: 注入配置后启用加密
- **WHEN** 启动容器时提供了证书路径与口令
- **THEN** 应用以 HTTPS 启动

#### Scenario: 镜像中不含环境相关的配置值
- **WHEN** 检查镜像内容
- **THEN** 不包含证书路径、口令或任何环境相关的配置值

### Requirement: 健康检查兼容两种状态

容器健康检查 SHALL 在启用与未启用 TLS 两种状态下均能正确探活。

#### Scenario: 未启用 TLS 时探活成功
- **WHEN** 容器以明文模式启动
- **THEN** 健康检查判定为健康

#### Scenario: 启用 TLS 时探活成功
- **WHEN** 容器以加密模式启动
- **THEN** 健康检查判定为健康，而不是因协议不符误判为不健康

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Feature | [71163420 传输安全](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163420) | 对外服务使用加密传输、明文请求不可用、证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用、健康检查兼容两种状态 |
| 公共能力 | Story | [71163421 TLS 对外服务并拒绝明文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163421) | 对外服务使用加密传输、明文请求不可用、健康检查兼容两种状态 |
| 公共能力 | Story | [71163422 自签名证书、外置与默认关闭](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163422) | 证书为自签名且包含访问地址、证书不内嵌于镜像、配置默认关闭且经环境变量启用 |
