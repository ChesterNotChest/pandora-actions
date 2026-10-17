import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';

import '../features/organization/organization_controller.dart';
import '../features/organization/organization_repository.dart';
import '../features/organization/widgets/organization_workspace.dart';

/// 管理端组织架构页（`frontend--admin-organization`，路由 `/org`）。
///
/// - 组织树为浏览主体（部门 → 团队 → 负责人/成员），所选节点的详情与当前操作
///   在一个连贯的承载区里处理，不铺成第三个窄栏；
/// - 维护入口按后端资格提供：管理员/创始人全局；部门老总只维护本人负责部门下的
///   团队与负责人；团队长只维护本人负责团队的成员；任何角色都不能改属团队部门；
/// - 查看范围与维护范围分开：树按查看权限展示可见节点，维护动作另有资格说明；
/// - 数据来自可注入的 [OrganizationRepository]。未注入时使用
///   [UnconnectedOrganizationRepository]：读取与维护都**真实失败**（业务 OpenAPI
///   当前为空），不返回空数据冒充成功，也不显示假负责人或假成员。
class AdminOrganizationPage extends StatefulWidget {
  const AdminOrganizationPage({super.key, this.repository});

  /// 可选注入的应用层端口；未注入时为未连接实现（显式失败）。
  final OrganizationRepository? repository;

  @override
  State<AdminOrganizationPage> createState() => _AdminOrganizationPageState();
}

class _AdminOrganizationPageState extends State<AdminOrganizationPage> {
  late AdminOrganizationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
  }

  @override
  void didUpdateWidget(covariant AdminOrganizationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.repository, widget.repository)) {
      _controller.dispose();
      _controller = _createController();
    }
  }

  AdminOrganizationController _createController() {
    final controller = AdminOrganizationController(
      repository:
          widget.repository ?? const UnconnectedOrganizationRepository(),
    );
    // 首屏读取：失败按失败呈现，不留常驻加载态，也不填充占位数据。
    unawaited(controller.load());
    return controller;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colors(context);
    // 工作区外边距由管理端外壳的 AdminWorkArea 提供（见 frontend--admin-shell 契约 §4），
    // 本页不自带外边距，也不接管外壳的左侧导航。
    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(child: OrganizationWorkspace(controller: _controller)),
    );
  }
}
