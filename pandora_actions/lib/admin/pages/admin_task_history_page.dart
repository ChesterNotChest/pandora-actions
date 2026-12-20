import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/task_history/task_history_repository.dart';

class AdminTaskHistoryPage extends StatefulWidget {
  const AdminTaskHistoryPage({
    super.key,
    this.repository = const UnavailableTaskHistoryRepository(),
    this.businessTime,
  });
  final TaskHistoryRepository repository;
  final BusinessTime? businessTime;
  @override
  State<AdminTaskHistoryPage> createState() => _HistoryState();
}

class _HistoryState extends State<AdminTaskHistoryPage> {
  final _search = TextEditingController();
  HistoryPage<HistoryTask>? _tasks;
  HistoryPage<HistoryVersion>? _versions;
  HistoryTask? _task;
  HistoryDetail? _detail;
  String? _taskError, _versionError, _detailError, _restoreError;
  bool _tasksLoading = false,
      _versionsLoading = false,
      _detailLoading = false,
      _saving = false,
      _denied = false;
  int _taskRequest = 0, _selection = 0, _detailRequest = 0, _pane = 0;
  int _restoreRequest = 0;
  String _keyword = '';
  BusinessTime get _time => widget.businessTime ?? BusinessTime.defaults;
  @override
  void initState() {
    super.initState();
    scheduleMicrotask(_loadTasks);
  }

  @override
  void dispose() {
    _taskRequest++;
    _selection++;
    _detailRequest++;
    _search.dispose();
    super.dispose();
  }

  String _error(Object error) {
    if (error is AppFailure) {
      if (error.kind == FailureKind.forbidden ||
          error.kind == FailureKind.unauthorized ||
          error.kind == FailureKind.admissionDenied) {
        _denied = true;
        _tasks = null;
        _versions = null;
        _task = null;
        _clearDetailSelection();
        _tasksLoading = false;
        _versionsLoading = false;
        _taskRequest++;
        _selection++;
      }
      return error.fields.isEmpty
          ? error.userMessage
          : error.fields.values.join('\n');
    }
    return '读取失败，请稍后重试。';
  }

  void _clearDetailSelection() {
    _detailRequest++;
    _detail = null;
    _detailLoading = false;
    _detailError = null;
    _requestedVersion = null;
    _restoreError = null;
  }

  Future<void> _loadTasks({int page = 0, bool reset = true}) async {
    if (!mounted || _saving) return;
    final request = ++_taskRequest;
    setState(() {
      _tasksLoading = true;
      _taskError = null;
      if (reset) {
        _selection++;
        _clearDetailSelection();
        _task = null;
        _versions = null;
        _versionsLoading = false;
        _versionError = null;
        _pane = 0;
      }
    });
    try {
      final result = await widget.repository.tasks(_keyword, page);
      if (mounted && request == _taskRequest) {
        setState(() {
          _tasks = result;
          _tasksLoading = false;
        });
      }
    } catch (e) {
      if (mounted && request == _taskRequest) {
        setState(() {
          _taskError = _error(e);
          _tasksLoading = false;
        });
      }
    }
  }

  void _selectTask(HistoryTask task) {
    if (_saving) return;
    setState(() {
      _selection++;
      _clearDetailSelection();
      _task = task;
      _versions = null;
      _versionError = null;
      _pane = 1;
    });
    unawaited(_loadVersions());
  }

  Future<void> _loadVersions({
    int page = 0,
    HistoryVersion? selectedVersion,
  }) async {
    final task = _task;
    if (task == null || !mounted || _saving) return;
    final selection = ++_selection;
    setState(() {
      _clearDetailSelection();
      _versionsLoading = true;
      _versionError = null;
    });
    try {
      final result = await widget.repository.versions(task.id, page);
      if (!mounted || selection != _selection || task.id != _task?.id) return;
      setState(() {
        _versions = result;
        _versionsLoading = false;
      });
      if (selectedVersion != null) {
        unawaited(_loadDetail(selectedVersion));
      }
    } catch (e) {
      if (mounted && selection == _selection) {
        setState(() {
          _versionError = _error(e);
          _versionsLoading = false;
        });
      }
    }
  }

  HistoryVersion? _requestedVersion;
  Future<void> _loadDetail(
    HistoryVersion version, {
    bool reveal = false,
  }) async {
    final task = _task;
    if (task == null || !mounted || _saving) return;
    final selection = _selection, request = ++_detailRequest;
    _requestedVersion = version;
    setState(() {
      _detailLoading = true;
      _detail = null;
      _detailError = null;
      _restoreError = null;
      if (reveal) _pane = 2;
    });
    try {
      final result = await widget.repository.detail(task.id, version.id);
      if (mounted && selection == _selection && request == _detailRequest) {
        setState(() {
          _detail = result;
          _detailLoading = false;
        });
      }
    } catch (e) {
      if (mounted && selection == _selection && request == _detailRequest) {
        setState(() {
          _detailError = _error(e);
          _detailLoading = false;
        });
      }
    }
  }

  Future<void> _restore() async {
    final task = _task, detail = _detail;
    if (task == null || detail == null || _saving || !detail.canRestore) return;
    var people = false, tags = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('恢复到 V${detail.version.number}？'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('将恢复名称、详情、起止时间和全天设置，并生成新版本。状态与审核仍按当前规则处理。'),
                  CheckboxListTile(
                    title: const Text('恢复关联人'),
                    value: people,
                    onChanged: (value) => update(() => people = value ?? false),
                  ),
                  CheckboxListTile(
                    title: const Text('恢复标签'),
                    value: tags,
                    onChanged: (value) => update(() => tags = value ?? false),
                  ),
                  const Text('勾选项存在失效人员或标签时，本次恢复将被阻止；可取消对应勾选后重试。'),
                ],
              ),
            ),
          ),
          actions: [
            PaperButton(
              label: '取消',
              variant: PaperButtonVariant.secondary,
              onPressed: () => Navigator.pop(context, false),
            ),
            PaperButton(
              label: '确认恢复',
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true || task.id != _task?.id) return;
    final selection = _selection, restoreRequest = ++_restoreRequest;
    HistoryDetail? restored;
    setState(() {
      _saving = true;
      _restoreError = null;
    });
    try {
      final result = await widget.repository.restore(
        task.id,
        detail,
        assignees: people,
        tags: tags,
      );
      if (!mounted || selection != _selection) return;
      restored = result;
      setState(() => _detail = result);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已恢复并生成 V${result.version.number}。')),
      );
    } catch (e) {
      if (mounted && selection == _selection) {
        setState(() {
          _restoreError = _error(e);
        });
      }
    } finally {
      // A stale selection must release the state owned by this request.
      if (mounted && restoreRequest == _restoreRequest) {
        setState(() => _saving = false);
      }
    }
    if (mounted && selection == _selection && restored != null) {
      unawaited(_loadTasks(page: _tasks?.page ?? 0, reset: false));
      unawaited(_loadVersions(selectedVersion: restored.version));
    }
  }

  String _date(String? value) =>
      value == null ? '—' : AppDate.dateTime(_time.parseInstant(value));
  String _status(String value) => TaskStatus.tryParse(value)?.label ?? value;
  Widget _notice(String text, {VoidCallback? retry}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text),
          if (retry != null)
            PaperButton(
              label: '重试',
              variant: PaperButtonVariant.secondary,
              onPressed: _saving ? null : retry,
            ),
        ],
      ),
    ),
  );
  Widget _pager<T>(HistoryPage<T> page, void Function(int) load) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      PaperIconButton(
        glyph: PaperGlyph.chevronLeft,
        semanticLabel: '上一页',
        tooltip: '上一页',
        onPressed: _saving || page.page == 0 ? null : () => load(page.page - 1),
      ),
      Text('第 ${page.page + 1} 页 · 共 ${page.total} 条'),
      PaperIconButton(
        glyph: PaperGlyph.chevronRight,
        semanticLabel: '下一页',
        tooltip: '下一页',
        onPressed: _saving || page.last ? null : () => load(page.page + 1),
      ),
    ],
  );
  Widget _panel(String title, Widget content, {Widget? footer}) => PaperCard(
    outerBorder: true,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              if (AppTheme.colors(context).isAdminLight) ...[
                EditorialIcon(switch (title) {
                  '任务' => EditorialGlyph.list,
                  '版本时间线' => EditorialGlyph.history,
                  _ => EditorialGlyph.document,
                }, color: AppTheme.colors(context).violetMark),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(title, style: AppTheme.text(context).section),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: Material(type: MaterialType.transparency, child: content),
        ),
        ?footer,
      ],
    ),
  );
  Widget _taskPane() => _panel(
    '任务',
    Column(
      children: [
        PaperTextField(
          controller: _search,
          enabled: !_saving,
          label: '任务名称或编号',
          prefixIcon: const PaperIcon(PaperGlyph.search),
          onFieldSubmitted: (_) {
            _keyword = _search.text;
            unawaited(_loadTasks());
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: PaperButton(
            label: '搜索',
            variant: PaperButtonVariant.secondary,
            onPressed: _saving
                ? null
                : () {
                    _keyword = _search.text;
                    unawaited(_loadTasks());
                  },
          ),
        ),
        Expanded(
          child: _tasksLoading
              ? const Center(child: CircularProgressIndicator())
              : _taskError != null
              ? _notice(
                  _taskError!,
                  retry: () => _loadTasks(page: _tasks?.page ?? 0),
                )
              : _tasks?.items.isEmpty != false
              ? _notice('暂无匹配的任务')
              : ListView(
                  children: [
                    for (final task in _tasks!.items) ...[
                      ListTile(
                        selectedTileColor: AppTheme.colors(context).isAdminLight
                            ? AppTheme.colors(context).sky
                            : AppTheme.colors(context).sky
                                  .withValues(alpha: .18),
                        shape:
                            AppTheme.colors(context).isAdminLight &&
                                task.id == _task?.id
                            ? Border(
                                left: BorderSide(
                                  color: AppTheme.colors(context).blueMark,
                                  width: 3,
                                ),
                              )
                            : null,
                        selected: task.id == _task?.id,
                        title: Text(task.name),
                        subtitle: Text(
                          '#${task.id} · ${_status(task.status)}\n${task.versionCount} 个版本',
                        ),
                        onTap: _saving ? null : () => _selectTask(task),
                      ),
                      if (task != _tasks!.items.last) _rowDivider(),
                    ],
                  ],
                ),
        ),
      ],
    ),
    footer: _tasks == null || _tasksLoading
        ? null
        : _pager(_tasks!, (page) => _loadTasks(page: page)),
  );
  Widget _versionPane() => _panel(
    '版本时间线',
    _task == null
        ? const SizedBox.shrink()
        : _versionsLoading
        ? const Center(child: CircularProgressIndicator())
        : _versionError != null
        ? _notice(
            _versionError!,
            retry: () => _loadVersions(page: _versions?.page ?? 0),
          )
        : _versions?.items.isEmpty != false
        ? _notice('尚无版本记录\n从功能启用后的任务操作开始记录')
        : ListView(
            children: [
              for (final version in _versions!.items) ...[
                ListTile(
                  selectedTileColor: AppTheme.colors(context).isAdminLight
                      ? AppTheme.colors(context).lilac
                      : AppTheme.colors(context).sky.withValues(alpha: .18),
                  shape:
                      AppTheme.colors(context).isAdminLight &&
                          version.id == _detail?.version.id
                      ? Border(
                          left: BorderSide(
                            color: AppTheme.colors(context).violetMark,
                            width: 3,
                          ),
                        )
                      : null,
                  leading: AppTheme.colors(context).isAdminLight
                      ? EditorialIcon(
                          EditorialGlyph.history,
                          color: AppTheme.colors(context).violetIcon,
                        )
                      : const Icon(Icons.history),
                  selected: version.id == _detail?.version.id,
                  title: Text('V${version.number} · ${version.actor}'),
                  subtitle: Text(
                    '${_date(version.recordedAt)}\n${version.summary}',
                  ),
                  isThreeLine: true,
                  onTap: _saving
                      ? null
                      : () => _loadDetail(version, reveal: true),
                ),
                if (version != _versions!.items.last) _rowDivider(),
              ],
            ],
          ),
    footer: _versions == null || _versionsLoading
        ? null
        : _pager(_versions!, (page) => _loadVersions(page: page)),
  );
  Widget _rowDivider() => Divider(
    height: 1,
    thickness: 1,
    indent: 12,
    endIndent: 12,
    color: AppTheme.colors(context).inkMuted.withValues(alpha: 0.18),
  );
  Widget _line(String label, String value) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(
          color: AppTheme.colors(context).inkMuted.withValues(alpha: 0.18),
        ),
      ),
    ),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.text(context).dense
              .copyWith(color: AppTheme.colors(context).inkMuted),
        ),
        const SizedBox(height: 4),
        Text(value),
      ],
    ),
  );
  Widget _detailPane() {
    final detail = _detail;
    return _panel(
      '版本详情',
      _detailLoading
          ? const Center(child: CircularProgressIndicator())
          : _detailError != null
          ? _notice(
              _detailError!,
              retry: _requestedVersion == null
                  ? null
                  : () => _loadDetail(_requestedVersion!),
            )
          : detail == null
          ? const SizedBox.shrink()
          : SelectionArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'V${detail.version.number} · ${detail.version.actor}',
                      style: AppTheme.text(context).section,
                    ),
                    Text(_date(detail.version.recordedAt)),
                    if (detail.version.sourceId != null)
                      Text('恢复自历史记录 #${detail.version.sourceId}'),
                    _line('任务名称', detail.snapshot['name'] as String),
                    _line('详情', detail.snapshot['detail'] as String? ?? '未填写'),
                    _line(
                      '版本当时状态',
                      _status(detail.snapshot['status'] as String),
                    ),
                    _line(
                      '开始时间',
                      _date(detail.snapshot['startTime'] as String),
                    ),
                    _line('结束时间', _date(detail.snapshot['endTime'] as String)),
                    _line('全天', detail.snapshot['allDay'] == true ? '是' : '否'),
                    _line('创建人', '${detail.snapshot['creatorName'] ?? '姓名未知'}'),
                    _line(
                      '创建时间',
                      _date(detail.snapshot['createdTime'] as String?),
                    ),
                    _line(
                      '完成时间',
                      _date(detail.snapshot['completedTime'] as String?),
                    ),
                    _line(
                      '关联人',
                      (detail.snapshot['assignees'] as List).isEmpty
                          ? '无'
                          : (detail.snapshot['assignees'] as List)
                                .map((p) => '${p['name'] ?? '姓名未知'}')
                                .join('、'),
                    ),
                    _line(
                      '标签',
                      (detail.snapshot['tags'] as List).isEmpty
                          ? '无'
                          : (detail.snapshot['tags'] as List)
                                .map((p) => '${p['name']} (#${p['id']})')
                                .join('、'),
                    ),
                    if (_restoreError != null)
                      Text(
                        _restoreError!,
                        style: TextStyle(
                          color: AppTheme.colors(context).danger,
                        ),
                      ),
                    if (_restoreError != null)
                      PaperButton(
                        label: '刷新版本详情',
                        variant: PaperButtonVariant.secondary,
                        onPressed: _saving
                            ? null
                            : () => _loadDetail(detail.version),
                      ),
                    const SizedBox(height: 12),
                    PaperButton(
                      label: _saving ? '正在恢复…' : '恢复到此版本',
                      onPressed: _saving || !detail.canRestore
                          ? null
                          : () => unawaited(_restore()),
                    ),
                    if (!detail.canRestore) const Text('当前版本或任务状态不支持恢复。'),
                  ],
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_denied) return _notice('无权限查看任务历史，请使用管理员账号。');
    return LayoutBuilder(
      builder: (context, constraints) {
        final panels = [_taskPane(), _versionPane(), _detailPane()];
        if (constraints.maxWidth < 950) {
          return Column(
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (var i = 0; i < 3; i++)
                    PaperButton(
                      label: ['任务', '时间线', '详情'][i],
                      variant: PaperButtonVariant.secondary,
                      onPressed:
                          _saving ||
                              (i == 1 && _task == null) ||
                              (i == 2 && _requestedVersion == null)
                          ? null
                          : () => setState(() => _pane = i),
                    ),
                ],
              ),
              Expanded(child: panels[_pane]),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: panels[0]),
            const SizedBox(width: AppSpace.adminWork),
            Expanded(child: panels[1]),
            const SizedBox(width: AppSpace.adminWork),
            Expanded(child: panels[2]),
          ],
        );
      },
    );
  }
}
