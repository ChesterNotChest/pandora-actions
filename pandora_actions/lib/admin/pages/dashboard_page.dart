import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';
import '../widgets/api_result.dart';
import '../widgets/async_view.dart';
import '../widgets/page_scaffold.dart';

/// 管理端首页 —— 统计信息。
///
/// 见 openspec/specs/admin-console-shell 的「管理端有首页并展示统计信息」。
///
/// 展示哪六项由 `apiMetaAdminStatsGet` 给出（后端 `AdminStatsService`），
/// 客户端不自己算。措辞与规格保持一致 —— 用「已关闭」而不是「已完成」，
/// 因为任务没有独立于已关闭的完成态。
class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  AdminStats? _stats;
  bool _loading = true;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首屏取数不能放在 initState：SessionScope.of 是一次依赖登记
    // （dependOnInheritedWidgetOfExactType），在 initState 里查会直接抛错。
    // 放在这里并用 _started 挡住后续重复触发 —— 会话变化也会走到这里。
    if (_started) return;
    _started = true;
    // 再推迟到本帧结束：didChangeDependencies 处在构建期，此刻发起只会让
    // 加载态和数据在同一帧里打架。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await session.api.apiMetaAdminStatsGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      setState(() {
        _loading = false;
        _stats = res.ok ? res.data<AdminStats>() : null;
        _error = res.ok ? null : res.failure;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return AdminPageScaffold(
      title: '首页',
      description: '全公司当前的事实：任务、人员与组织的规模。',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('刷新'),
        ),
      ],
      child: AsyncView(
        loading: _loading,
        error: _error,
        isEmpty: stats == null,
        onRetry: _load,
        emptyText: '暂无统计数据',
        child: stats == null
            ? const SizedBox.shrink()
            : _DashboardBody(stats: stats),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.stats});

  final AdminStats stats;

  @override
  Widget build(BuildContext context) {
    final items = <_StatItem>[
      _StatItem('任务总数', stats.taskTotal, Icons.task_alt),
      _StatItem('进行中', stats.taskInProgress, Icons.play_circle_outline),
      _StatItem('已关闭', stats.taskClosed, Icons.check_circle_outline),
      _StatItem('在岗人员', stats.userActive, Icons.badge_outlined),
      _StatItem('部门数', stats.departmentCount, Icons.apartment),
      _StatItem('团队数', stats.teamCount, Icons.groups_outlined),
    ];

    return ListView(
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [for (final item in items) _StatCard(item: item)],
        ),
        const SizedBox(height: 28),
        Text('业务闭环', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          '左侧导航按闭环分组，这里是每条闭环里最常走的那一步。',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: const [
            _LoopCard(
              title: '组织建设',
              steps: '录入人员 → 创立部门并任命负责人 → 在部门内建团队并任命负责人 → 加入成员',
              target: '/users',
              action: '去人员管理',
            ),
            _LoopCard(
              title: '任务流转',
              steps: '创建或派发 → 跟踪进度 → 标记完成 → 删除',
              target: '/tasks',
              action: '去任务管理',
            ),
            _LoopCard(
              title: '组织架构',
              steps: '树的上下级来自人员、部门与团队三者的关系',
              target: '/org',
              action: '去看组织架构',
            ),
          ],
        ),
        const SizedBox(height: 28),
        const _RuntimeCard(),
      ],
    );
  }
}

class _StatItem {
  const _StatItem(this.label, this.value, this.icon);

  final String label;
  final int? value;
  final IconData icon;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.item});

  final _StatItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 200,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(item.icon, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(color: scheme.outline, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                // 接口没给值时显示 '-' 而不是 0 —— 0 是一个事实，缺值是另一回事。
                item.value?.toString() ?? '-',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoopCard extends StatelessWidget {
  const _LoopCard({
    required this.title,
    required this.steps,
    required this.target,
    required this.action,
  });

  final String title;
  final String steps;
  final String target;
  final String action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 320,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 6),
              Text(
                steps,
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.go(target),
                  child: Text(action),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 运行环境。
///
/// 这一块原先单独占一个「系统信息」页，现并入首页 —— 它不属于任何业务闭环，
/// 单列一个导航项会让「导航按闭环分组」出现一个说不通的分组。
///
/// 留在界面上是因为它承载的两条构建参数（`--base-href` 与
/// `--no-web-resources-cdn`）不是优化项而是必需项：漏掉任何一个，内网下
/// 管理端就是白屏或豆腐块。见 openspec/specs/admin-web-hosting 与 README。
class _RuntimeCard extends StatelessWidget {
  const _RuntimeCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = <(String, String)>[
      ('运行平台', kIsWeb ? 'Web' : defaultTargetPlatform.name),
      ('构建模式', kReleaseMode
          ? 'release'
          : (kProfileMode ? 'profile' : 'debug')),
      ('渲染器', kIsWeb ? 'CanvasKit / skwasm（产物内本地副本）' : '原生'),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('运行环境', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 88,
                      child: Text(
                        label,
                        style: TextStyle(fontSize: 13, color: scheme.outline),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        value,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              '管理端由服务端托管在 /admins 下，深链由服务端回退到入口页面。'
              '浏览器原生 Ctrl+F 对 Flutter Web 无效（文字不在 DOM 里），'
              '故各列表页都自带搜索。',
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}
