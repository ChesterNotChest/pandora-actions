import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';
import '../widgets/api_result.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/user_picker.dart';

/// 任务管理 —— 管理端的完整增删改查。
///
/// 见 openspec/specs/task-management：
///
/// - 「管理端 SHALL 提供任务的完整增删改查」 —— 列表（查）、新建（增）、变更
///   （改）、删除（删），外加「标记完成 / 重新打开」这一对状态动作
/// - 「任务属性：名称、进度、详情、关联人、截止时间、紧急程度」 —— 每张卡片
///   上这六项都在，另外补上规格同样要求的起止时间、来源与状态
/// - 「进度不是存储字段，等于日志条数」 —— 故进度直接读 `entryCount`，
///   界面上不做任何加权或百分比换算
/// - 「来源是相对当前用户的判定」 —— 直接展示服务端算出的 `source`，
///   客户端不按创建者自己推。同一条任务换个登录人看可以不同
/// - 「关联人是多对多」 —— 选人用 [UserPicker]，不是单选
/// - 「创建者标记完成，非创建者不能」 —— 这是规格点名了执行者的唯一一处，
///   故只有创建者那一行摆出「标记完成 / 重新打开」；其余动作（变更、删除）
///   规格没有点名，按钮一律摆出，由服务端按矩阵判
class AdminTasksPage extends StatefulWidget {
  const AdminTasksPage({super.key});

  @override
  State<AdminTasksPage> createState() => _AdminTasksPageState();
}

class _AdminTasksPageState extends State<AdminTasksPage> {
  List<TaskView> _tasks = const [];
  List<UserSummary> _users = const [];

  /// 状态与优先级的可选值取自 `apiMetaTaskStatusesGet` / `apiMetaTaskPrioritiesGet`，
  /// 不在客户端写死「进行中/已关闭」「高/低」—— 那是枚举的字面量，服务端是定义处。
  List<String> _statuses = const [];
  List<String> _priorities = const [];

  bool _loading = true;
  String? _error;
  bool _started = false;

  String _keyword = '';
  String _statusFilter = '';
  String _priorityFilter = '';
  String _sourceFilter = '';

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

  int? get _myId => SessionScope.of(context).user?.id;

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.apiTasksGet(),
        session.api.apiMetaTaskStatusesGet(),
        session.api.apiMetaTaskPrioritiesGet(),
        session.api.apiUsersGet(),
      ]);
      if (!mounted) return;
      if (results.any((res) => res.statusCode == 401)) {
        await session.handleUnauthorized();
        return;
      }
      final tasks = results[0];
      if (!tasks.ok) {
        setState(() {
          _loading = false;
          _error = tasks.failure;
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = null;
        _tasks = tasks.data<List<TaskView>>() ?? const [];
        _statuses =
            results[1].ok ? (results[1].data<List<String>>() ?? const []) : const [];
        _priorities =
            results[2].ok ? (results[2].data<List<String>>() ?? const []) : const [];
        _users =
            results[3].ok ? (results[3].data<List<UserSummary>>() ?? const []) : const [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  Future<void> _reload() async {
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiTasksGet();
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      setState(() => _tasks = res.data<List<TaskView>>() ?? const []);
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  Future<void> _openForm({TaskView? task}) async {
    final draft = await showDialog<_TaskDraft>(
      context: context,
      builder: (context) => _TaskFormDialog(
        task: task,
        priorities: _priorities,
        users: _users,
      ),
    );
    if (draft == null || !mounted) return;

    final session = SessionScope.of(context);
    setState(() => _loading = true);
    try {
      final res = task?.id == null
          ? await session.api.apiTasksPost(
              body: CreateTaskRequest(
                name: draft.name,
                priority: draft.priority,
                detail: draft.detail,
                assigneeIds: draft.assigneeIds,
                startTime: draft.startTime,
                endTime: draft.endTime,
              ),
            )
          : await session.api.apiTasksIdPut(
              id: task!.id,
              body: UpdateTaskRequest(
                name: draft.name,
                priority: draft.priority,
                detail: draft.detail,
                assigneeIds: draft.assigneeIds,
                startTime: draft.startTime,
                endTime: draft.endTime,
              ),
            );
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        setState(() => _loading = false);
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, task == null ? '已创建任务' : '已保存变更');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  /// 标记完成 —— 规格点名只有创建者能做。
  Future<void> _finish(TaskView task) async {
    if (task.id == null) return;
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiTasksIdFinishPost(id: task.id);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, '已标记完成：${task.name ?? task.id}');
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  Future<void> _reopen(TaskView task) async {
    if (task.id == null) return;
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiTasksIdReopenPost(id: task.id);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, '已重新打开：${task.name ?? task.id}');
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  Future<void> _delete(TaskView task) async {
    if (task.id == null) return;
    final ok = await confirmAction(
      context,
      title: '删除任务',
      message: '${task.name ?? '该任务'}将被停用（逻辑删除），记录保留。',
      confirmText: '确认删除',
    );
    if (!ok || !mounted) return;
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiTasksIdDelete(id: task.id);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, '已删除任务：${task.name ?? task.id}');
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  Future<void> _showDetail(TaskView task) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _TaskDetailDialog(task: task),
    );
  }

  /// 本页的可见行。
  ///
  /// 搜索与筛选落在客户端：列表接口没有查询参数，且返回的就是当前用户可见的
  /// 全量。必须有 —— 浏览器原生 Ctrl+F 对 Flutter Web 无效（文字不在 DOM 里），
  /// 不给搜索就等于没有搜索。见 README 的「已知约束」。
  List<TaskView> get _visible {
    final keyword = _keyword.trim().toLowerCase();
    return _tasks.where((task) {
      if (_statusFilter.isNotEmpty && task.status != _statusFilter) return false;
      if (_priorityFilter.isNotEmpty && task.priority != _priorityFilter) {
        return false;
      }
      if (_sourceFilter.isNotEmpty && task.source != _sourceFilter) return false;
      if (keyword.isEmpty) return true;
      final assignees =
          (task.assignees ?? []).map((a) => a.name ?? '').join(' ');
      final haystack = [
        task.name ?? '',
        task.detail ?? '',
        task.creatorName ?? '',
        task.status ?? '',
        task.priority ?? '',
        assignees,
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final filtered = _keyword.trim().isNotEmpty ||
        _statusFilter.isNotEmpty ||
        _priorityFilter.isNotEmpty ||
        _sourceFilter.isNotEmpty;

    return AdminPageScaffold(
      title: '任务管理',
      description: '任务、进度、关联人与状态。进度即日志条数，来源相对当前登录人判定。',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('刷新'),
        ),
        FilledButton.icon(
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add_task, size: 18),
          label: const Text('新建任务'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _toolbar(context),
          const SizedBox(height: 12),
          Expanded(
            child: AsyncView(
              loading: _loading,
              error: _error,
              isEmpty: visible.isEmpty,
              onRetry: _load,
              emptyIcon: Icons.task_alt_outlined,
              emptyText: filtered ? '没有匹配的任务' : '还没有任务',
              emptyHint: filtered
                  ? '换个关键词，或把筛选还原为全部。'
                  : '公司成员都可以创建任务，上级还可以向下级无条件派发。',
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 8),
                itemCount: visible.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _TaskCard(
                  task: visible[index],
                  isCreator: visible[index].creatorId != null &&
                      visible[index].creatorId == _myId,
                  onDetail: () => _showDetail(visible[index]),
                  onEdit: () => _openForm(task: visible[index]),
                  onFinish: () => _finish(visible[index]),
                  onReopen: () => _reopen(visible[index]),
                  onDelete: () => _delete(visible[index]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 240,
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search, size: 20),
              hintText: '按任务名、详情或关联人筛选',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) => setState(() => _keyword = value),
          ),
        ),
        _filterDropdown(
          label: '状态',
          value: _statusFilter,
          options: _statuses,
          onChanged: (value) => setState(() => _statusFilter = value),
        ),
        _filterDropdown(
          label: '紧急程度',
          value: _priorityFilter,
          options: _priorities,
          onChanged: (value) => setState(() => _priorityFilter = value),
        ),
        _filterDropdown(
          label: '来源',
          value: _sourceFilter,
          // 来源只有两个取值，且是服务端算出来的相对判定，故不取自 meta 接口。
          options: const ['个人', '公司'],
          onChanged: (value) => setState(() => _sourceFilter = value),
        ),
        Text(
          '共 ${_tasks.length} 条，当前显示 ${_visible.length} 条',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
      ],
    );
  }

  Widget _filterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return SizedBox(
      width: 150,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          const DropdownMenuItem<String>(value: '', child: Text('全部')),
          for (final option in options)
            DropdownMenuItem<String>(value: option, child: Text(option)),
        ],
        onChanged: (next) => onChanged(next ?? ''),
      ),
    );
  }
}

/// 一条任务。
///
/// 用卡片而不是表格：任务的属性有九项，其中详情与关联人是变长的，
/// 塞进表格列要么被截断，要么把表格撑到必须横向滚动。
class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.isCreator,
    required this.onDetail,
    required this.onEdit,
    required this.onFinish,
    required this.onReopen,
    required this.onDelete,
  });

  final TaskView task;

  /// 当前登录人是不是这条任务的创建者。规格把「标记完成」的资格给了创建者。
  final bool isCreator;

  final VoidCallback onDetail;
  final VoidCallback onEdit;
  final VoidCallback onFinish;
  final VoidCallback onReopen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final closed = task.status == '已关闭';
    final assignees = (task.assignees ?? [])
        .map((a) => a.name ?? '')
        .where((n) => n.isNotEmpty)
        .join('、');
    final detail = task.detail ?? '';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    task.name ?? '未命名任务',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    _chip(context, task.status ?? '—',
                        closed ? scheme.outline : scheme.primary),
                    _chip(context, task.priority ?? '—', scheme.tertiary),
                    // 来源不是任务的固有属性，是「相对当前登录人」的判定，
                    // 故措辞上带住这一点，免得被当成一个可编辑字段。
                    _chip(context, '来源：${task.source ?? '—'}', scheme.secondary),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (detail.isNotEmpty) ...[
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
            ],
            _meta(context, '进度', '${task.entryCount ?? 0} 条日志'),
            _meta(context, '关联人', assignees.isEmpty ? '未指定' : assignees),
            _meta(
              context,
              '起止',
              '${_fmtDate(task.startTime)} → ${_fmtDate(task.endTime)}',
            ),
            _meta(context, '截止', _fmtDateTime(task.endTime)),
            _meta(context, '创建者', task.creatorName ?? '—'),
            if (task.finishedAt != null)
              _meta(context, '完成于', _fmtDateTime(task.finishedAt)),
            const SizedBox(height: 6),
            Row(
              children: [
                TextButton(onPressed: onDetail, child: const Text('详情')),
                TextButton(onPressed: onEdit, child: const Text('变更')),
                // 完成与重新打开只给创建者 —— 规格点名了这一处执行者，服务端同样
                // 只认创建者。非创建者不摆按钮，不是替服务端把关：摆出来也必然被拒。
                if (isCreator)
                  closed
                      ? TextButton(onPressed: onReopen, child: const Text('重新打开'))
                      : TextButton(onPressed: onFinish, child: const Text('标记完成')),
                const Spacer(),
                TextButton(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: const Text('删除'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: color)),
    );
  }

  Widget _meta(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  static String _fmtDate(DateTime? dt) {
    if (dt == null) return '—';
    final local = dt.toLocal();
    return '${local.year}-${_two(local.month)}-${_two(local.day)}';
  }

  static String _fmtDateTime(DateTime? dt) {
    if (dt == null) return '未设置';
    final local = dt.toLocal();
    return '${_fmtDate(local)} ${_two(local.hour)}:${_two(local.minute)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// 任务详情。查的一部分 —— 列表上放不下的是详情原文与日志条。
class _TaskDetailDialog extends StatelessWidget {
  const _TaskDetailDialog({required this.task});

  final TaskView task;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = task.entries ?? const <JournalEntryView>[];

    return AlertDialog(
      title: Text(task.name ?? '未命名任务'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _row(context, '状态', task.status ?? '—'),
              _row(context, '紧急程度', task.priority ?? '—'),
              _row(context, '来源', '${task.source ?? '—'}（相对当前登录人的判定）'),
              _row(context, '创建者', task.creatorName ?? '—'),
              _row(
                context,
                '关联人',
                (task.assignees ?? []).map((a) => a.name ?? '').join('、'),
              ),
              _row(context, '开始', _TaskCard._fmtDateTime(task.startTime)),
              _row(context, '截止', _TaskCard._fmtDateTime(task.endTime)),
              _row(context, '完成于', _TaskCard._fmtDateTime(task.finishedAt)),
              _row(context, '进度', '${task.entryCount ?? 0} 条日志'),
              const SizedBox(height: 12),
              Text('详情', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                (task.detail ?? '').isEmpty ? '（未填写）' : task.detail!,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              Text(
                '日志条（进度即它的条数）',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              if (entries.isEmpty)
                Text(
                  '还没有日志条。',
                  style: TextStyle(fontSize: 13, color: scheme.outline),
                )
              else
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border: Border.all(color: scheme.outlineVariant),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _TaskCard._fmtDateTime(entry.createdAt),
                            style: TextStyle(fontSize: 11, color: scheme.outline),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.content ?? '',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: scheme.outline),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// 表单填完的结果。与接口的两个请求体同形，由弹窗回传、由列表页发请求 ——
/// 弹窗只管取值，不管发请求，失败时能留在原地改。
class _TaskDraft {
  const _TaskDraft({
    required this.name,
    required this.priority,
    this.detail,
    this.assigneeIds,
    this.startTime,
    this.endTime,
  });

  final String name;
  final String priority;
  final String? detail;
  final List<int>? assigneeIds;
  final DateTime? startTime;
  final DateTime? endTime;
}

class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({
    required this.task,
    required this.priorities,
    required this.users,
  });

  /// null 表示新建。
  final TaskView? task;
  final List<String> priorities;
  final List<UserSummary> users;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.task?.name ?? '');
  late final TextEditingController _detail =
      TextEditingController(text: widget.task?.detail ?? '');

  /// 新建时默认取集合里的最后一档，即「低」—— meta 接口按枚举声明次序给出，
  /// 低在后。写死字符串会把枚举字面量抄第二遍。
  ///
  /// 变更时若任务当前的取值不在集合里（取值集合没取到，或服务端改了字面量），
  /// 退回「未选择」：下拉框的 value 必须在 items 里，落空会直接断言失败。
  late String _priority = _initialPriority();

  String _initialPriority() {
    final current = widget.task?.priority;
    if (current != null && widget.priorities.contains(current)) return current;
    if (widget.task != null) return '';
    return widget.priorities.isEmpty ? '' : widget.priorities.last;
  }

  late List<int> _assigneeIds = (widget.task?.assignees ?? const <NamedRef>[])
      .map((a) => a.id)
      .whereType<int>()
      .toList();

  late DateTime? _startTime = widget.task?.startTime;
  late DateTime? _endTime = widget.task?.endTime;

  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
    super.dispose();
  }

  /// 日期 + 时刻两步取一个时间点。
  ///
  /// 不用「只取日期再补一个零点或当日末尾」那种凑法：那等于替用户把一个没说出口
  /// 的取整规则定下来，截止时间尤其经不起这个 —— 补零点会让当天一开始就算逾期。
  /// 多一次点击换语义准确。不要时刻的直接点「确定」走默认值即可。
  Future<DateTime?> _pick(DateTime? initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial ?? now),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickAssignees() async {
    final picked = await UserPicker.show(
      context,
      candidates: widget.users,
      selected: _assigneeIds,
      title: '关联人（多对多）',
    );
    if (picked == null || !mounted) return;
    setState(() => _assigneeIds = picked);
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '任务名不能为空');
      return;
    }
    if (_priority.isEmpty) {
      setState(() => _error = '请选择紧急程度');
      return;
    }
    if (_startTime != null && _endTime != null && _endTime!.isBefore(_startTime!)) {
      setState(() => _error = '截止时间早于开始时间');
      return;
    }
    Navigator.of(context).pop(_TaskDraft(
      name: name,
      priority: _priority,
      detail: _detail.text.trim().isEmpty ? null : _detail.text.trim(),
      assigneeIds: _assigneeIds,
      startTime: _startTime,
      endTime: _endTime,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCreate = widget.task == null;
    final assigneeNames = widget.users
        .where((u) => u.id != null && _assigneeIds.contains(u.id))
        .map((u) => u.name ?? '')
        .where((n) => n.isNotEmpty)
        .join('、');

    return AlertDialog(
      title: Text(isCreate ? '新建任务' : '变更任务'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(
                  labelText: '任务名',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _detail,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '详情',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue:
                          _priority.isEmpty ? null : _priority,
                      decoration: const InputDecoration(
                        labelText: '紧急程度',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final priority in widget.priorities)
                          DropdownMenuItem<String>(
                            value: priority,
                            child: Text(priority),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _priority = value ?? _priority),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickAssignees,
                      icon: const Icon(Icons.group_add_outlined, size: 18),
                      label: Text(
                        _assigneeIds.isEmpty
                            ? '指定关联人'
                            : '关联人 ${_assigneeIds.length} 人',
                      ),
                    ),
                  ),
                ],
              ),
              if (assigneeNames.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  assigneeNames,
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _timeField(
                      label: '开始时间',
                      value: _startTime,
                      onPick: () async {
                        final picked = await _pick(_startTime);
                        if (picked != null && mounted) {
                          setState(() => _startTime = picked);
                        }
                      },
                      onClear: () => setState(() => _startTime = null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _timeField(
                      label: '截止时间',
                      value: _endTime,
                      onPick: () async {
                        final picked = await _pick(_endTime);
                        if (picked != null && mounted) {
                          setState(() => _endTime = picked);
                        }
                      },
                      onClear: () => setState(() => _endTime = null),
                    ),
                  ),
                ],
              ),
              // 来源不在这里 —— 它由服务端按「创建者是不是当前登录人」判定，
              // 客户端送不了也改不了。要让它变，只能换个人来看。
              const SizedBox(height: 8),
              Text(
                '来源不进表单：它由服务端按创建者判定，同一条任务对不同人可不同。',
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }

  Widget _timeField({
    required String label,
    required DateTime? value,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value == null
                  ? '未设置'
                  : '${_TaskCard._fmtDate(value)} ${_two(value.hour)}:${_two(value.minute)}',
              style: TextStyle(
                fontSize: 13,
                color: value == null ? scheme.outline : null,
              ),
            ),
          ),
          if (value != null)
            InkWell(
              onTap: onClear,
              child: Icon(Icons.close, size: 16, color: scheme.outline),
            ),
          const SizedBox(width: 4),
          InkWell(
            onTap: onPick,
            child: Icon(Icons.event, size: 18, color: scheme.primary),
          ),
        ],
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
