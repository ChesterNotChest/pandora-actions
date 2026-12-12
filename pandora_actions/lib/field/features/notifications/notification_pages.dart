import '../../../core/theme/app_theme.dart';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:go_router/go_router.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../../navigation/field_routes.dart';
import '../../navigation/field_page_dependencies.dart';
import 'notification_repository.dart';

String notificationTime(DateTime value) {
  final t = BusinessTime.fromEnvironment().toWall(value);
  String n(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${n(t.month)}-${n(t.day)} ${n(t.hour)}:${n(t.minute)}';
}

String notificationRelativeTime(DateTime value, {DateTime? now}) {
  final age = (now ?? DateTime.now()).difference(value);
  if (age.inMinutes < 1) return '刚刚';
  if (age.inHours < 1) return '${age.inMinutes}分钟前';
  if (age.inDays < 1) return '${age.inHours}小时前';
  if (age.inDays < 30) return '${age.inDays}天前';
  if (age.inDays < 365) return '${age.inDays ~/ 30}个月前';
  return '${age.inDays ~/ 365}年前';
}

String notificationError(Object e) =>
    e is AppFailure ? e.userMessage : '读取失败，请重试。';
void notificationBack(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

/// Hides all private notification descendants immediately when the session changes.
class NotificationSessionBoundary extends StatefulWidget {
  const NotificationSessionBoundary({super.key, required this.child});
  final Widget child;
  @override
  State<NotificationSessionBoundary> createState() => _SessionState();
}

class _SessionState extends State<NotificationSessionBoundary> {
  String? _initial;
  bool _initialized = false;
  @override
  Widget build(BuildContext context) {
    final controller = FieldPageDependencies.of(context).sessionController;
    if (controller == null) return widget.child;
    if (!_initialized) {
      _initial = controller.state.session?.token;
      _initialized = true;
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) => controller.state.session?.token == _initial
          ? widget.child
          : const SizedBox.shrink(),
    );
  }
}

class NotificationListPage extends StatefulWidget {
  const NotificationListPage({super.key, required this.repository});
  final NotificationRepository repository;
  @override
  State<NotificationListPage> createState() => _ListState();
}

class _ListState extends State<NotificationListPage> {
  final _items = <NotificationItem>[];
  final _scroll = ScrollController();
  bool _loading = false, _last = false;
  int _page = 0, _generation = 0;
  String? _error;
  int? _openId;
  final _mutating = <int>{};
  NotificationInboxFilter _filter = NotificationInboxFilter.all;
  NotificationCategory _category = NotificationCategory.all;
  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(reset: true));
  }

  @override
  void didUpdateWidget(NotificationListPage old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository) _load(reset: true);
  }

  Future<void> _load({bool reset = false, bool clear = false}) async {
    if (_loading && !reset) return;
    if (!mounted) return;
    final offset = !clear && _scroll.hasClients ? _scroll.offset : 0.0;
    final pages = reset && !clear ? (_page < 1 ? 1 : _page) : 1;
    final filter = _filter;
    final category = _category;
    final startPage = reset ? 0 : _page;
    final gen = reset ? ++_generation : _generation;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items.clear();
        _page = 0;
        _last = false;
      }
    });
    try {
      final loaded = <NotificationItem>[];
      var nextPage = startPage;
      var last = false;
      for (var i = 0; i < pages && !last; i++) {
        final result = await widget.repository.page(
          nextPage,
          filter: filter,
          category: category,
        );
        if (!mounted || gen != _generation) return;
        loaded.addAll(result.items);
        last = result.last;
        nextPage++;
      }
      setState(() {
        final ids = _items.map((i) => i.id).toSet();
        _items.addAll(loaded.where((i) => ids.add(i.id)));
        _last = last;
        _page = nextPage;
      });
      if (reset && offset > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && gen == _generation && _scroll.hasClients) {
            _scroll.jumpTo(offset.clamp(0.0, _scroll.position.maxScrollExtent));
          }
        });
      }
    } catch (e) {
      if (mounted && gen == _generation) {
        setState(() => _error = notificationError(e));
      }
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    _scroll.dispose();
    super.dispose();
  }

  void _select({
    NotificationInboxFilter? filter,
    NotificationCategory? category,
  }) {
    if ((filter == null || filter == _filter) &&
        (category == null || category == _category)) {
      return;
    }
    setState(() {
      _openId = null;
      _filter = filter ?? _filter;
      _category = category ?? _category;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _load(reset: true, clear: true);
  }

  Future<void> _mutate(NotificationItem item, {required bool delete}) async {
    if (_mutating.contains(item.id)) return;
    final repository = widget.repository;
    setState(() => _mutating.add(item.id));
    try {
      if (delete) {
        await repository.delete(item.id);
      } else {
        await repository.markUnread(item.id);
      }
      if (!mounted || repository != widget.repository) return;
      setState(() => _openId = null);
      await _load(reset: true);
    } catch (e) {
      if (mounted && repository == widget.repository) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is AppFailure ? e.userMessage : '操作失败，请重试。'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _mutating.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    artMotif: CheerfulMotif.envelope,
    backgroundColor: Theme.of(context).colorScheme.surface,
    header: PageHeader(
      showCheerfulArt: false,
      showBack: true,
      onBack: () => notificationBack(context, FieldRoutes.home),
      showActionLabels: true,
    ),
    onRefresh: () => _load(reset: true),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: CheerfulIllustratedRow(
            child: CheerfulMarker(
              child: Text(
                '通知',
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in NotificationInboxFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: ValueKey('notification-filter-${filter.name}'),
                      label: Text(filter.label),
                      selected: _filter == filter,
                      showCheckmark: false,
                      onSelected: (_) => _select(filter: filter),
                    ),
                  ),
                PopupMenuButton<NotificationCategory>(
                  tooltip: '通知类型',
                  initialValue: _category,
                  onSelected: (value) => _select(category: value),
                  itemBuilder: (_) => [
                    for (final category in NotificationCategory.values)
                      PopupMenuItem(
                        value: category,
                        child: Text(category.label),
                      ),
                  ],
                  child: Chip(
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_category.label),
                        const SizedBox(width: 4),
                        const CheerfulMaterialIcon(
                          Icons.expand_more_rounded,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const CheerfulDoodleDivider(),
        const Divider(height: 1, thickness: 0.5),
        Expanded(
          child: ListView(
            key: const PageStorageKey('notification-list'),
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: () => _load(reset: true),
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                ),
              if (!_loading && _error == null && _items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: Text(
                      _filter == NotificationInboxFilter.all &&
                              _category == NotificationCategory.all
                          ? '暂无通知'
                          : '暂无符合条件的通知',
                    ),
                  ),
                ),
              for (final item in _items) ...[
                _SwipeNotificationActions(
                  key: ValueKey('notification-actions-${item.id}'),
                  open: _openId == item.id,
                  busy: _mutating.contains(item.id),
                  onOpen: (open) =>
                      setState(() => _openId = open ? item.id : null),
                  onUnread: () => _mutate(item, delete: false),
                  onDelete: () => _mutate(item, delete: true),
                  child: _NotificationRow(
                    item: item,
                    onTap: () async {
                      if (_openId != null) {
                        setState(() => _openId = null);
                        return;
                      }
                      await context.push(
                        '${FieldRoutes.notifications}/${item.id}',
                      );
                      if (mounted) await _load(reset: true);
                    },
                  ),
                ),
                const Divider(height: 1, thickness: 0.5, indent: 64),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (!_last && !_loading && _error == null)
                TextButton(onPressed: () => _load(), child: const Text('加载更多')),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A reveal gesture, never a swipe-to-delete: only explicit buttons mutate state.
class _SwipeNotificationActions extends StatelessWidget {
  const _SwipeNotificationActions({
    super.key,
    required this.open,
    required this.busy,
    required this.onOpen,
    required this.onUnread,
    required this.onDelete,
    required this.child,
  });
  final bool open, busy;
  final ValueChanged<bool> onOpen;
  final VoidCallback onUnread, onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = (184 * MediaQuery.textScalerOf(context).scale(1)).clamp(
      184.0,
      MediaQuery.sizeOf(context).width * .8,
    );
    Widget action(
      String label,
      IconData icon,
      Color background,
      Color foreground,
      VoidCallback onPressed,
    ) => Expanded(
      child: SizedBox.expand(
        child: TextButton(
          style: TextButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            shape: const RoundedRectangleBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          onPressed: busy ? null : onPressed,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CheerfulMaterialIcon(icon, size: 21),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
    var dragDistance = 0.0;
    return ClipRect(
      child: Stack(
        children: [
          if (open)
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: width,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(
                    left: BorderSide(color: theme.dividerColor, width: .5),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    action(
                      '设为未读',
                      Icons.mark_email_unread_outlined,
                      theme.colorScheme.surface,
                      theme.colorScheme.onSurface,
                      onUnread,
                    ),
                    VerticalDivider(
                      width: .5,
                      thickness: .5,
                      color: theme.dividerColor,
                    ),
                    action(
                      '删除',
                      Icons.delete_outline_rounded,
                      theme.colorScheme.surface,
                      theme.colorScheme.error,
                      onDelete,
                    ),
                  ],
                ),
              ),
            ),
          GestureDetector(
            onHorizontalDragStart: (_) => dragDistance = 0,
            onHorizontalDragEnd: busy
                ? null
                : (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity.abs() > 30) onOpen(velocity < 0);
                  },
            onHorizontalDragUpdate: busy
                ? null
                : (details) {
                    dragDistance += details.delta.dx;
                    if (dragDistance < -24 && !open) onOpen(true);
                    if (dragDistance > 24 && open) onOpen(false);
                  },
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(open ? -width : 0, 0, 0),
              color: theme.colorScheme.surface,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item, required this.onTap});
  final NotificationItem item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final settledColor = CheerfulSkin.enabled(context) ? muted : Colors.grey;
    final color = item.settled ? settledColor : theme.colorScheme.onSurface;
    final icon = item.comment
        ? Icons.chat_bubble_outline_rounded
        : item.informational
        ? Icons.assignment_outlined
        : Icons.fact_check_outlined;
    return InkWell(
      key: ValueKey('notification-${item.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CheerfulMaterialIcon(
                      icon,
                      size: 25,
                      color: item.settled
                          ? settledColor
                          : theme.colorScheme.primary,
                    ),
                  ),
                  if (item.unread)
                    Positioned(
                      right: 2,
                      top: 0,
                      child: Semantics(
                        label: '未读',
                        child: Container(
                          key: ValueKey('notification-unread-${item.id}'),
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Tooltip(
                          message: notificationTime(item.occurredAt),
                          child: Text(
                            notificationRelativeTime(item.occurredAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: item.settled ? settledColor : muted,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.stateLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: item.settled
                          ? settledColor
                          : item.request
                          ? theme.colorScheme.primary
                          : muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationDetailPage extends StatefulWidget {
  const NotificationDetailPage({
    super.key,
    required this.repository,
    required this.id,
  });
  final NotificationRepository repository;
  final int id;
  @override
  State<NotificationDetailPage> createState() => _DetailState();
}

class _DetailState extends State<NotificationDetailPage> {
  NotificationItem? _item;
  String? _error, _readError;
  bool _loading = false, _read = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void didUpdateWidget(NotificationDetailPage old) {
    super.didUpdateWidget(old);
    if (old.repository != widget.repository || old.id != widget.id) _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final gen = ++_generation;
    setState(() {
      _loading = true;
      _item = null;
      _error = null;
      _readError = null;
    });
    try {
      final item = await widget.repository.detail(widget.id);
      if (!mounted || gen != _generation) return;
      setState(() {
        _item = item;
        _read = !item.unread;
      });
      if (item.unread) {
        try {
          await widget.repository.markRead(item.id);
          if (mounted && gen == _generation) setState(() => _read = true);
        } catch (_) {
          if (mounted && gen == _generation) {
            setState(() => _readError = '未能标记已读，请重试。');
          }
        }
      }
    } catch (e) {
      if (mounted && gen == _generation) {
        setState(() => _error = notificationError(e));
      }
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return FieldPageFrame(
      artMotif: CheerfulMotif.letter,
      header: PageHeader(
        showCheerfulArt: false,
        showBack: true,
        onBack: () => notificationBack(context, FieldRoutes.notifications),
        showActionLabels: true,
      ),
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading && item == null)
            const Center(child: CircularProgressIndicator()),
          if (_error != null) ...[
            Text(_error!),
            TextButton(onPressed: _load, child: const Text('重试')),
          ],
          if (item != null) ...[
            CheerfulIllustratedRow(
              child: CheerfulMarker(
                child: Text(
                  item.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${_read ? '已读' : '未读'} · ${item.stateLabel} · ${notificationTime(item.occurredAt)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            Text(item.summary, style: Theme.of(context).textTheme.bodyLarge),
            if (item.targetName != null) ...[
              const SizedBox(height: 24),
              Text(
                item.targetType == 'CUSTOMER_LIAISON'
                    ? '相关客户对接：${item.targetName}'
                    : '${item.targetType == 'JOURNAL' ? '相关日志' : '相关任务'}：${item.targetName}',
              ),
            ],
            if (item.processorName != null) ...[
              const SizedBox(height: 24),
              Text('处理人：${item.processorName}'),
              if (item.processedAt != null)
                Text('处理时间：${notificationTime(item.processedAt!)}'),
            ],
            if (item.reason != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('处理结果：${item.reason}'),
              ),
            if (_readError != null) ...[
              const SizedBox(height: 16),
              Text(_readError!),
              TextButton(onPressed: _load, child: const Text('重试标记已读')),
            ],
            const SizedBox(height: 32),
            FilledButton(
              onPressed:
                  item.canVisit &&
                      item.targetId != null &&
                      (const {'TASK', 'JOURNAL'}.contains(item.targetType) ||
                          (item.targetType == 'CUSTOMER_LIAISON' &&
                              item.customerId != null))
                  ? () async {
                      final destination = item.targetType == 'CUSTOMER_LIAISON'
                          ? '${FieldRoutes.customerDetailPath(item.customerId!)}?liaisonId=${item.targetId}'
                          : '${item.targetType == 'JOURNAL' ? FieldRoutes.journalDetailPath('${item.targetId}') : FieldRoutes.taskDetailPath('${item.targetId}')}?notificationId=${item.id}';
                      await context.push(destination);
                      if (mounted) await _load();
                    }
                  : null,
              child: Text(
                item.comment
                    ? '查看评论'
                    : item.targetType == 'CUSTOMER_LIAISON'
                    ? (item.canProcess && item.request ? '前往处理' : '查看客户')
                    : item.canProcess && item.request
                    ? '前往处理'
                    : '查看任务',
              ),
            ),
            if (!item.canVisit)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('当前无法访问相关内容。'),
              ),
          ],
        ],
      ),
    );
  }
}
