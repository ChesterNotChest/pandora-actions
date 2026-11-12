## Context

依据 e13f8418 对应 Regression 42238442576：frontend 12 项旧断言/架构失败，specs 缺少两个最高层场景；contract 在 setup 下载 checkout 三次失败，quality-gate 为依赖失败。

## Goals / Non-Goals

保留用户确认的管理员/创始人免审、职工树与历史恢复业务。只修复证据指向的问题；不复制 api adapter 白名单，不放松门禁，不将 runner 网络问题伪装修成契约问题。

## Decisions

任务历史生成类型仅由 api/ 适配器消费，通过原领域端口注入。树路径测试定位独立 breadcrumb 并核对父级和当前菜单，不依赖旧的拼接标题。状态测试按具体任务行核对待验收与已完成，不全局禁止已完成文字。活动任务状态 MODIFIED 完整复制已同步主规格，保留原有场景及新免审场景。

## Risks / Trade-offs

本机 Flutter 3.47.3 与 CI 3.47.5 有差异；契约依赖独立测试 MySQL，必须记录实测范围。远端 setup 网络故障需 runner 网络修复或正常重试，本轮不修改权限或代理配置。

## 构建阶段补充

frontend-build 的真实入口闭包检查发现四份跨端共享组件仍在 lib/shared。按既有共享边界将职工树页面/端口、头像组件/端口迁到 lib/core，保留唯一实现及全部行为；同步所有真实 Dart 导入，不增加例外目录或更改门禁。核心不依赖端侧代码。
