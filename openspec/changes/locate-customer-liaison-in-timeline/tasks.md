# Tasks

## 1. backend--customer-liaison

- [X] 1.1 backend--customer-liaison / 对接记录单条读取定位 / 单条定位与状态可见 — 复用原单条状态谓词，补齐并运行 test-plan.md 对应 MySQL HTTP 测试，核对该场景全部断言。

- [X] 1.2 backend--customer-liaison / 对接记录单条读取定位 / 越权或不存在不泄露 — 统一失权和不存在错误，补齐并运行 test-plan.md 对应 MySQL HTTP 测试，核对该场景全部断言。

- [X] 1.3 backend--customer-liaison / 对接记录单条读取定位 / 跨客户记录标识按不存在处理 — 约束路径客户绑定，补齐并运行 test-plan.md 对应 MySQL HTTP 测试，核对该场景全部断言。

- [X] 1.4 backend--customer-liaison / 对接记录单条读取定位 / 可见位置与分页一致 — 实现同快照可见前序计数并比对真实列表，补齐并运行 test-plan.md 对应 MySQL HTTP 测试，核对该场景全部断言。

- [X] 1.5 backend--customer-liaison / 对接记录单条读取定位 / 定位参数与旧客户端 — 更新参数校验、OpenAPI 双端契约及生成客户端，补齐并运行 test-plan.md 对应 MySQL HTTP 测试，核对该场景全部断言。

## 2. frontend--field-notification

- [X] 2.1 frontend--field-notification / 客户对接通知定位历史记录 / 跳入不在第一页的旧记录 — 接通三类通知与目标页直达，断言请求次数和顺序，补齐并运行 test-plan.md 对应 Flutter 通知测试，核对该场景全部断言。

- [X] 2.2 frontend--field-notification / 客户对接通知定位历史记录 / 目标客户无权时收束 — 清理失效目标及缓存，补齐并运行 test-plan.md 对应 Flutter 通知测试，核对该场景全部断言。

## 3. frontend--field-customer-detail

- [X] 3.1 frontend--field-customer-detail / 客户详情底部对接记录列表 / 列表折叠与行内展开 — 保留普通入口折叠及展开，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.2 frontend--field-customer-detail / 客户详情底部对接记录列表 / 作者姓名与历史作者展示 — 核对历史作者与姓名展示，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.3 frontend--field-customer-detail / 客户详情底部对接记录列表 / 左侧日期时间轴与同日合并 — 改为同日首条并替换旧末条断言，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.4 frontend--field-customer-detail / 客户详情底部对接记录列表 / 对接卡片缺口固定顶部 — 回归卡片顶部几何布局，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.5 frontend--field-customer-detail / 客户详情底部对接记录列表 / 分页、空态与失败 — 保留普通分页空态与重试，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.6 frontend--field-customer-detail / 客户详情底部对接记录列表 / 切换客户与失权隔离 — 隔离会话与请求代次，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.7 frontend--field-customer-detail / 客户详情底部对接记录列表 / 正文完整展示 — 回归长正文，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.8 frontend--field-customer-detail / 通知目标在时间轴原位显示 / 定位只执行一次 — 删除置顶副本，验证滚动、高亮计时和原位审核，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.9 frontend--field-customer-detail / 通知目标在时间轴原位显示 / 双向浏览相邻页 — 前插与追加相邻页，验证锚点、去重和边界，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。

- [X] 3.10 frontend--field-customer-detail / 通知目标在时间轴原位显示 / 定位漂移与失效 — 验证漂移限次、手动重试和销毁后无回写，补齐并运行 test-plan.md 对应 Flutter 组件测试，核对该场景全部断言。
