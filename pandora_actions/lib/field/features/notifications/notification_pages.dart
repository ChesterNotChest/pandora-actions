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

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    if (!mounted) return;
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    final pages = reset ? (_page < 1 ? 1 : _page) : 1;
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
        final result = await widget.repository.page(nextPage);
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

  @override
  Widget build(BuildContext context) => FieldPageFrame(
    header: PageHeader(
      showBack: true,
      onBack: () => notificationBack(context, FieldRoutes.home),
    ),
    onRefresh: () => _load(reset: true),
    child: ListView(
      key: const PageStorageKey('notification-list'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_error != null)
          Column(
            children: [
              Text(_error!),
              TextButton(
                onPressed: () => _load(reset: true),
                child: const Text('重试'),
              ),
            ],
          ),
        if (!_loading && _error == null && _items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: Text('暂无通知')),
          ),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: InkWell(
                key: ValueKey('notification-${item.id}'),
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  await context.push('${FieldRoutes.notifications}/${item.id}');
                  if (mounted) await _load(reset: true);
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.unread)
                            Padding(
                              padding: const EdgeInsets.only(top: 8, right: 8),
                              child: Semantics(
                                label: '未读',
                                child: const CircleAvatar(
                                  radius: 4,
                                  backgroundColor: Colors.red,
                                ),
                              ),
                            ),
                          Expanded(
                            child: Text(
                              item.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: item.settled ? Colors.grey : null,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: item.settled ? Colors.grey : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        children: [
                          Text(
                            item.stateLabel,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          Text(
                            notificationTime(item.occurredAt),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (!_last && !_loading && _error == null)
          TextButton(onPressed: () => _load(), child: const Text('加载更多')),
      ],
    ),
  );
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
      header: PageHeader(
        showBack: true,
        onBack: () => notificationBack(context, FieldRoutes.notifications),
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
            Text(item.title, style: Theme.of(context).textTheme.headlineSmall),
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
                '${item.targetType == 'JOURNAL' ? '相关日志' : '相关任务'}：${item.targetName}',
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
                      const {'TASK', 'JOURNAL'}.contains(item.targetType)
                  ? () async {
                      await context.push(
                        '${item.targetType == 'JOURNAL' ? FieldRoutes.journalDetailPath('${item.targetId}') : FieldRoutes.taskDetailPath('${item.targetId}')}?notificationId=${item.id}',
                      );
                      if (mounted) await _load();
                    }
                  : null,
              child: Text(
                item.comment
                    ? '查看评论'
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
