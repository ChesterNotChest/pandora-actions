import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/ui/paper_ui.dart';
import '../features/system/runtime_facts_source.dart';
import '../features/system/system_view_model.dart';

/// 管理端系统信息页（`/system`，部署后 `/admins/system`）。
///
/// 只做两件事，与 `frontend--admin-system` 的两条 Requirement 一一对应：
/// 1. 列出**本机可判定**的运行平台、构建模式与渲染器信息；
/// 2. 提供返回管理端首页的入口。
///
/// 事实边界：
/// - 三项事实来自本进程运行环境读数（[RuntimeFactsSource]），是本地同步读数：
///   没有加载中 / 失败 / 重试 / 超时状态，也没有可下拉刷新的数据源；
/// - 不读服务端、不定义任何远端端口、不编造系统设置或后端运行指标；
/// - 渲染器不由运行环境报告时如实写「未由运行环境报告」，不写猜测值。
///
/// 视觉与交互全部引用 `core/ui/paper_ui.dart` 与 `core/theme/app_theme.dart`
/// 的公共契约：本页不自建配色、字号、图标或溢出控件，也不放页面类型标题
/// （管理端页眉禁冗余页面名，正文可有信息分组）。
class AdminSystemPage extends StatelessWidget {
  const AdminSystemPage({super.key, this.factsSource, this.onBack});

  /// 运行环境事实读取端口；`null` → 读取真实运行环境。
  ///
  /// 仅用于测试注入替身，生产不提供第二套回退实现。
  final RuntimeFactsSource? factsSource;

  /// 返回动作；`null` → 返回管理端首页（`/`）。
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final SystemInfoViewModel model = SystemInfoViewModel(
      facts: (factsSource ?? RuntimeFactsSource.forCurrentRuntime()).load(),
    );

    return Scaffold(
      backgroundColor: colors.paper,
      // 页眉自带顶部安全区；这里只保证正文底部不被系统区域遮挡。
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            PageHeader(showBack: true, onBack: () => _goHome(context)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpace.adminWork),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        PaperCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              // 正文的信息分组标题（不是页眉里的页面类型标题）。
                              Text('本机可观测信息', style: text.section),
                              const SizedBox(height: AppSpace.md),
                              for (
                                int index = 0;
                                index < model.rows.length;
                                index++
                              ) ...<Widget>[
                                _FactRow(fact: model.rows[index]),
                                if (index != model.rows.length - 1)
                                  const SizedBox(height: AppSpace.sm),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpace.lg),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PaperButton(
                            label: '返回首页',
                            variant: PaperButtonVariant.secondary,
                            icon: PaperGlyph.back,
                            onPressed: () => _goHome(context),
                            semanticHint: '返回管理端首页',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 返回管理端首页。
  ///
  /// 页面不自建路由表（归 `frontend--admin-shell`）：优先使用注入的返回动作，
  /// 其次回到 `go_router` 的管理端首页 `/`，最后回退到外层导航栈。
  void _goHome(BuildContext context) {
    final VoidCallback? injected = onBack;
    if (injected != null) {
      injected();
      return;
    }
    if (GoRouter.maybeOf(context) != null) {
      context.go('/');
      return;
    }
    final NavigatorState? navigator = Navigator.maybeOf(context);
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    }
  }
}

/// 一行运行环境事实：左侧固定宽度标签列、右侧完整可读取值列。
class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact});

  final SystemFact fact;

  /// 标签列固定宽度：长文本不得改变列布局。
  static const double labelWidth = 112;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: labelWidth,
          child: Text(
            fact.label,
            style: text.dense.copyWith(color: colors.inkMuted),
            maxLines: 1,
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          // 只读值不截断、可选中：鼠标与键盘都能读到完整原文。
          child: ReadOnlyText(fact.value, style: text.body),
        ),
      ],
    );
  }
}
