# standard--backend-admin-web-hosting Specification

## Purpose

管理端 Web 产物如何从服务端对外提供：`/admins` 下的静态资源、单页应用深层路由的回退，以及与构建基础路径成对的约定。产物本身不进版本库。

## Requirements

### Requirement: 管理端 Web 产物的托管
服务端 SHALL 在 `/admins` 路径下提供管理端 Web 产物。

#### Scenario: 访问管理端根路径
- **WHEN** 浏览器访问 `http://<host>:<port>/admins`
- **THEN** 返回管理端应用的入口页面

#### Scenario: 应用正常加载
- **WHEN** 管理端入口页面在浏览器中加载完成
- **THEN** 应用界面正常渲染，无因资源路径错误导致的空白页

### Requirement: 单页应用深链回退
服务端 SHALL 将 `/admins` 下未匹配到静态文件的路径回退至管理端入口页面，使客户端路由能够接管。

#### Scenario: 直接访问深层路由
- **WHEN** 浏览器直接访问 `http://<host>:<port>/admins/<任意客户端路由>`
- **THEN** 返回管理端入口页面，且应用渲染出该路由对应的界面

#### Scenario: 页面内刷新
- **WHEN** 用户在某个深层路由页面按下浏览器刷新
- **THEN** 页面正常加载并停留在同一路由，不发生 404

#### Scenario: 静态资源不被回退
- **WHEN** 请求 `/admins/` 下真实存在的静态资源（脚本、样式、字体、图片）
- **THEN** 直接返回该资源本身，而非入口页面

### Requirement: 基础路径与服务端挂载路径一致
管理端构建所使用的基础路径 SHALL 与服务端的挂载路径完全一致。

#### Scenario: 资源引用前缀正确
- **WHEN** 检查管理端页面发起的全部资源请求
- **THEN** 请求地址均以 `/admins/` 开头，且无 404

#### Scenario: 两端配置互相指认
- **WHEN** 查阅客户端构建配置与服务端托管配置
- **THEN** 两处均有注释指向对方，说明该路径必须成对修改

### Requirement: 构建产物不入版本库
管理端 Web 构建产物 SHALL NOT 提交至版本库。

#### Scenario: 产物目录被忽略
- **WHEN** 构建产物已放置到服务端的静态资源目录后执行 `git status`
- **THEN** 该产物目录不出现在未追踪文件列表中

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Feature | [71163414 管理端产物托管](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163414) | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
| 公共能力 | Story | [71163415 管理端托管、深链回退与路径一致](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163415) | 管理端 Web 产物的托管、单页应用深链回退、基础路径与服务端挂载路径一致、构建产物不入版本库 |
