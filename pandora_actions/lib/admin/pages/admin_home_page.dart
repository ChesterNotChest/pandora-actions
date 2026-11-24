import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/time/business_time.dart';
import '../features/home/admin_home_controller.dart';
import '../features/home/admin_home_repository.dart';
import '../features/home/admin_home_view.dart';

/// 管理端首页（部署后为 `/admins/`；应用内路径由 `frontend--admin-shell` 定义）。
///
/// 规格 `frontend--admin-home`：展示在岗人数、部门数、团队数、目标数与绿墙五项
/// 真实数据，**不展示**任务统计与效率指标；五项只在读取时跨来源聚合，
/// 单项来源失败不使整页失败、也不用 0 或推测值替代。
///
/// 使用方式（给路由 owner）：
/// - `const AdminHomePage()`：未注入端口 → 五项都如实报「暂不可用」（后端业务
///   未配置真实数据源时），绝不显示模拟数据；
/// - `AdminHomePage(repository: adapter)`：注入真实适配器后读取真实计数。
///
/// 本页只写右侧工作区内容：不定义路由、不渲染栏目名/类型标题，左侧导航与工作区
/// 框架由 `frontend--admin-shell` 负责。
class AdminHomePage extends StatefulWidget {
  const AdminHomePage({
    super.key,
    this.repository,
    this.clock,
    this.businessTime,
    this.greenWallWeeks = AdminHomeController.defaultGreenWallWeeks,
  });

  /// 指标读取端口；`null` → 未连接默认实现（显式失败，不返回假数据）。
  final AdminHomeRepository? repository;

  /// 业务日期时钟；`null` → 系统当前时刻。仅用于计算绿墙读取窗口。
  final HomeClock? clock;

  /// 业务时区；省略时读取构建配置。
  final BusinessTime? businessTime;

  /// 绿墙读取窗口的周数（含当天所在周，默认最近 12 周）。
  final int greenWallWeeks;

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  late AdminHomeController _controller;

  @override
  void initState() {
    super.initState();
    _controller = _createController();
    // 首次读取在 initState 触发：此时尚无监听者，通知不会在构建期触发重建。
    unawaited(_controller.load());
  }

  @override
  void didUpdateWidget(covariant AdminHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.repository, widget.repository) &&
        identical(oldWidget.clock, widget.clock) &&
        oldWidget.businessTime == widget.businessTime &&
        oldWidget.greenWallWeeks == widget.greenWallWeeks) {
      return;
    }
    // 读取来源变化：换控制器重新读取，绝不把两个来源的数据混在一起。
    _controller.dispose();
    _controller = _createController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_controller.load());
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  AdminHomeController _createController() => AdminHomeController(
    repository: widget.repository,
    clock: widget.clock,
    businessTime: widget.businessTime,
    greenWallWeeks: widget.greenWallWeeks,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        // 工作区边距由管理端外壳的 AdminWorkArea（24）统一提供；本页不再
        // 叠加第二层外边距，否则首页内容会比组织页、目标页各缩进 16。
        child: LayoutBuilder(
          builder: (context, constraints) {
            final fixed =
                constraints.maxWidth >= 960 &&
                constraints.maxHeight >= 700 &&
                MediaQuery.textScalerOf(context).scale(1) <= 1.3;
            return ListenableBuilder(
              listenable: _controller,
              builder: (context, child) {
                final content = AdminHomeView(
                  controller: _controller,
                  fillHeight: fixed,
                );
                return fixed ? content : SingleChildScrollView(child: content);
              },
            );
          },
        ),
      ),
    );
  }
}
