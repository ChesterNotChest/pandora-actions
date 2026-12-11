# Design

## Context

APP 客户 Excel 导入已实现并归档（`2026-12-11-import-customers-from-excel`），核心为纯 Dart 解析器 `customer_import.dart`（`archive`+`xml` 直读 OOXML 原始文本）、`customer_import_page.dart`（`CustomerImportPage`，预览/提交/判新/草稿/X 排除界面）与 `CustomerApiRepository` 中的 `CustomerImportGateway` 实现（复用共享 OpenAPI 客户端的 `apiCustomersImportPreviewPost`/`apiCustomersImportPost`）。后端 `POST /api/customers/import` 与 `/preview` 已存在且仅创始人 `cust edit=mng`，事务原子语义已由 `backend--customer-import` 固定。管理端 Web 已有左侧导航+右侧工作区外壳、路由/导航/页面绑定/依赖注入四层注册机制，且共享同一 `BackendApi` 客户端与 `AdminApi`/`AdminApiContext` 边界。管理端 Web 准入当前仅限在职管理员，创始人不能进入；导入却是创始人专属，二者存在准入缺口。

## Goals / Non-Goals

**Goals:**
- 把导入解析、预览/提交/判新/草稿交互机械搬迁到管理端 Web，行为与 APP 一致。
- 移除 APP 的导入入口与实现，APP 客户列表回归浏览与资料维护。
- 保持浏览器本地解析，不改为服务器上传或异步任务；后端不变。

**Non-Goals:**
- 不新增管理端客户列表/客户管理页面（用户仅要求导入页）。
- 不改变后端 `backend--customer-import` 的端点或任何职位授权矩阵。
- 不在本 change 放开创始人进入管理端 Web 的准入（待用户确认准入方案）；不设计「APP 保留作为准入落地前的替代/回退入口」。

## Decisions

1. **搬迁位置**：解析器、`CustomerImportPage` 与导入网关直接迁到 `lib/admin/features/customer_import/`（`customer_import.dart`、`customer_import_page.dart`、`admin_customer_import_repository.dart`），不新增 `admin/pages/` 页面壳或「页面壳+页面实现」双层；`AdminPageBindings` 按现模式 deferred 直接接入 `CustomerImportPage`，`AdminRoutes`/`AdminNav`/`AdminPageDependencies` 各加一条注册。理由：APP 的 `CustomerImportPage` 已是完整页面（仅需把 `Dialog.fullscreen` 改为工作区页面），无需再包一层管理端壳。

2. **浏览器本地解析与文件选择**：保留 `file_selector` 的 `openFile`+`XTypeGroup` 选 `.xlsx` 并 `readAsBytes`，解析仍用 `archive`+`xml` 纯 Dart 实现，既有 `file_selector` 支持 Web 选定即可，不另做失败回退双实现。解析沿用现有「进入 loading 后启动解析、完成前禁用重复选择/预览/提交」的 `_busy` 状态机；`parseCustomerImportInBackground` 的 `compute` 在 Web 不产生独立 isolate，实际阻塞与吞吐按真实浏览器验证，本设计不预先断言「5 MiB 主线程同步即可接受」，也不新增 worker/isolate 平台。绝不改为服务器上传或异步任务。

3. **导入网关**：新增 `AdminCustomerImportRepository implements CustomerImportGateway`，经 `AdminApi.invoke` 调用共享客户端的两个导入端点，并复制 `_CustomerImportWireRequest` 的「省略组不落空」处理（notes 缺省与显式 null 区分）。理由：复用共享 OpenAPI 客户端，后端 DTO/事务不变。

4. **源列口径**：导入源列明写六列（会员备注、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间），会员备注映射为客户名称而非备注，用户名称/会员名称忽略且不 fallback。该口径与 `change-customer-import-match-to-membership-note` 预期结果一致；主规格归档后自洽，不引用任何 change 名。

5. **成功后不刷新列表**：`CustomerImportPage` 的 `onImported` 在管理端删除，成功后仅清空草稿。理由：管理端无客户列表页，不越界新增客户管理。

6. **权限与准入（开放决策）**：导入授权沿用后端创始人 `cust edit=mng`，页面仅创始人呈现导入入口；但管理端 Web 准入当前仅管理员，创始人无法进入。准入方案（是否向创始人开放管理端、开放范围、是否单独 Web 入口）待用户确认，本 change 在确认前不放开权限、不设计 APP 回退。

## Risks / Trade-offs

- **创始人准入缺口（阻塞）**：管理端仅管理员准入、导入仅创始人，二者不一致。若强行先接入会暴露无准入的入口。缓解：以开放决策挂起，待用户确认后由对应 change（backend--role-permission / frontend--admin-shell）落地，本 change 不擅自放开。
- **Web 解析耗时/阻塞未验证**：`compute` 在 Web 无 isolate，较大文件的解析耗时与主线程阻塞程度尚未在真实浏览器测得。缓解：保留 loading 态与完成前禁重复，验收阶段按真实浏览器验证后再定是否需要 worker，不预下断语。
- **源列语义一致性**：本 change 与匹配 change 若并行开发，六列口径可能不一致。缓解：严格按依赖顺序，匹配 change 先合入，本 change 只机械搬迁并以该六列为准。

## Task Follow-up

- 移除 APP 端导入入口与实现时，一并在 task 阶段清理 APP 侧「客户 Excel 导入」宣称（路由、入口文案与相关测试）；主规格 sync 后新 `frontend--admin-customer-import` 的 Purpose 保持自洽、不含「从 APP 搬迁」等遗留宣称。该清理记录在实现 task 的 follow-up 位置，本计划阶段不改主规格。
