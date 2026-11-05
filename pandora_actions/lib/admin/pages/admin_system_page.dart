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

    return SingleChildScrollView(
      child: PaperCard(
        padding: const EdgeInsets.all(40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.info_outline, color: colors.inkMuted, size: 32),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('本机可观测信息', style: text.section),
                      const SizedBox(height: 8),
                      Text(
                        '页面只读展示当前运行环境，不修改任何系统配置。',
                        style: text.dense.copyWith(color: colors.inkMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
            LayoutBuilder(
              builder: (context, constraints) {
                final cards = <Widget>[
                  for (int index = 0; index < model.rows.length; index++)
                    Container(
                      padding: const EdgeInsets.all(26),
                      decoration: BoxDecoration(
                        color: <Color>[
                          colors.sky,
                          colors.butter,
                          colors.mint,
                        ][index % 3],
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            <IconData>[
                              Icons.info_outline,
                              Icons.check,
                              Icons.grid_view_outlined,
                            ][index % 3],
                            size: 22,
                            color: colors.inkMuted,
                          ),
                          const SizedBox(height: 24),
                          Text(
                            model.rows[index].label,
                            maxLines: 1,
                            style: text.dense.copyWith(color: colors.inkMuted),
                          ),
                          const SizedBox(height: 20),
                          ReadOnlyText(
                            model.rows[index].value.split('（').first,
                            style: text.section.copyWith(fontSize: 26),
                          ),
                          if (model.rows[index].value.contains(
                            '（',
                          )) ...<Widget>[
                            const SizedBox(height: 8),
                            ReadOnlyText(
                              model.rows[index].value
                                  .substring(
                                    model.rows[index].value.indexOf('（') + 1,
                                  )
                                  .replaceFirst(RegExp(r'）$'), ''),
                              style: text.dense.copyWith(
                                color: colors.inkMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                ];
                if (constraints.maxWidth < 760) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final card in cards)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: card,
                        ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < cards.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 28),
                      Expanded(child: cards[i]),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 48),
            const Divider(),
            const SizedBox(height: 20),
            Text(
              '只读环境快照 · 不提供任何修改入口',
              style: text.dense.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: 28),
            Align(
              alignment: Alignment.centerLeft,
              child: PaperButton(
                label: '返回首页',
                variant: PaperButtonVariant.secondary,
                icon: PaperGlyph.back,
                onPressed: () => _goHome(context),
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
