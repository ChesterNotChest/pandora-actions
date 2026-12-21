import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pandora_actions/core/ui/editorial_icon.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/app_theme.dart';
import '../../shell/admin_session.dart';
import '../../../core/ui/paper_ui.dart';
import '../home/admin_home_repository.dart';
import '../home/admin_home_controller.dart';
import 'customer_import_metrics.dart';
import 'customer_import.dart';

class CustomerImportPage extends StatefulWidget {
  const CustomerImportPage({
    super.key,
    this.metrics,
    this.pickFile = openCustomerImportFile,
    this.parseFile = parseCustomerImportInBackground,
    this.gateway = const UnavailableCustomerImportGateway(),
  });

  final Future<XFile?> Function() pickFile;
  final Future<List<CustomerImportRow>> Function(Uint8List) parseFile;
  final CustomerImportGateway gateway;
  final AdminHomeRepository? metrics;

  @override
  State<CustomerImportPage> createState() => _CustomerImportPageState();
}

Future<List<CustomerImportRow>> parseCustomerImportInBackground(
  Uint8List bytes,
) => compute(parseCustomerImportWorkbook, bytes);

Future<XFile?> openCustomerImportFile() => openFile(
  acceptedTypeGroups: const [
    XTypeGroup(
      label: 'Excel',
      extensions: ['xlsx'],
      mimeTypes: [
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ],
      uniformTypeIdentifiers: ['org.openxmlformats.spreadsheetml.sheet'],
    ),
  ],
);

class _CustomerImportPageState extends State<CustomerImportPage> {
  List<CustomerImportRow>? _rows;
  String? _filename;
  String? _error;
  bool _busy = false;
  final _horizontal = ScrollController();
  final _excluded = <int>{};
  final _edits = <int, CustomerImportEdits>{};
  Map<int, Map<String, dynamic>> _preview = {};
  final _matches = <int, Map<String, dynamic>>{};
  Map<int, String> _rejected = {};
  String? _result;
  List<String> _skippedDetails = const [];
  (int, int)? _activeCell;

  AdminSessionPort? _session;
  (String?, AdminAdmissionStatus?, AdminPosition?)? _identity;
  int _generation = 0;
  bool _forbidden = false;
  AdminHomeController? _metrics;
  bool _visible = true;

  void _bindMetrics() {
    _metrics?.dispose();
    _metrics = null;
    if (_forbidden ||
        _session?.snapshot.value.isAdmitted != true ||
        widget.metrics == null) {
      return;
    }
    _metrics = AdminHomeController(repository: widget.metrics)
      ..setVisible(_visible)
      ..load();
  }

  @override
  void didUpdateWidget(CustomerImportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.metrics != widget.metrics) _bindMetrics();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    final session = AdminSessionScope.maybeOf(context)?.session;
    _visible = visible;
    if (identical(session, _session)) {
      _metrics?.setVisible(visible);
      return;
    }
    _session?.snapshot.removeListener(_sessionChanged);
    _session = session;
    session?.snapshot.addListener(_sessionChanged);
    _resetSession();
  }

  @override
  void dispose() {
    _session?.snapshot.removeListener(_sessionChanged);
    _metrics?.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  (String?, AdminAdmissionStatus?, AdminPosition?) get _currentIdentity {
    final snapshot = _session?.snapshot.value;
    return (
      snapshot?.principal?.userId,
      snapshot?.status,
      snapshot?.principal?.position,
    );
  }

  void _sessionChanged() {
    if (_identity != _currentIdentity) setState(_resetSession);
  }

  void _resetSession({bool denied = false}) {
    _identity = _currentIdentity;
    _generation++;
    _busy = false;
    _forbidden = denied;
    _bindMetrics();
    _result = null;
    _skippedDetails = const [];
    _clearDraft();
  }

  void _clearDraft() {
    _rows = null;
    _filename = null;
    _excluded.clear();
    _edits.clear();
    _matches.clear();
    _activeCell = null;
    _invalidate();
  }

  bool _current(int generation) => mounted && generation == _generation;

  Future<void> _choose() async {
    if (_busy || _forbidden) return;
    final generation = _generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await widget.pickFile();
      if (!_current(generation) || file == null) return;
      if (!file.name.toLowerCase().endsWith('.xlsx')) {
        throw const FormatException('请选择 .xlsx 文件');
      }
      if (await file.length() > customerImportMaxBytes) {
        throw const FormatException('Excel 文件不能超过 5 MiB');
      }
      if (!_current(generation)) return;
      final bytes = await file.readAsBytes();
      if (!_current(generation)) return;
      final rows = await widget.parseFile(bytes);
      if (!_current(generation)) return;
      setState(() {
        _rows = rows.toList();
        _filename = file.name;
        _excluded.clear();
        _edits.clear();
        _matches.clear();
        _activeCell = null;
        _invalidate();
        _result = null;
        _skippedDetails = const [];
      });
    } on Object catch (error) {
      if (_current(generation)) {
        setState(
          () => _error = error is FormatException
              ? error.message
              : '无法读取 Excel，请重试',
        );
      }
    } finally {
      if (_current(generation)) setState(() => _busy = false);
    }
  }

  void _invalidate() {
    _preview = {};
    _rejected = {};
    _error = null;
  }

  Future<void> _send(
    CustomerImportSelection selection, {
    bool commit = false,
  }) async {
    final gateway = widget.gateway;
    final generation = _generation;
    if (_forbidden ||
        _busy ||
        selection.conflicts.isNotEmpty ||
        selection.winners.isEmpty) {
      return;
    }
    final payload = selection.winners.map((row) {
      final data = customerImportPayload(row, _edits[row.number]);
      if (commit) {
        final previous = _preview[row.number]!;
        data['expectedCustomerId'] = previous['matchedCustomerId'];
        final existing = previous['existing'];
        data['expectedCustomerUpdatedAt'] = existing is Map
            ? existing['updatedAt']
            : null;
      }
      return data;
    }).toList();
    setState(() {
      _busy = true;
      _error = null;
      _rejected = {};
      if (!commit) {
        _preview = {};
        _result = null;
        _skippedDetails = const [];
      }
    });
    try {
      if (commit) {
        final result = await gateway.commitCustomerImport(payload);
        if (!_current(generation)) return;
        setState(() {
          _result =
              '已创建 ${result['created']}，已更新 ${result['updated']}，'
              '已跳过 ${result['skipped']}（另有 ${selection.skipped.length} 条文件内重复行）';
          _skippedDetails = [
            for (final skipped in (result['skippedRows'] as List? ?? const []))
              '第 ${skipped['row']} 行 · ${skipped['name']} · ${switch (skipped['reason']) {
                'OLDER' => '早于现有资料',
                'UNCHANGED' => '与现有资料相同',
                _ => '已跳过',
              }}',
          ];
          _clearDraft();
        });
      } else {
        final response = await gateway.previewCustomerImport(payload);
        if (!_current(generation)) return;
        final entries = (response['rows'] as List).cast<Map<String, dynamic>>();
        final preview = {for (final row in entries) row['row'] as int: row};
        if (preview.length != payload.length ||
            selection.winners.any((row) => !preview.containsKey(row.number))) {
          throw const FormatException('预览结果与草稿不一致');
        }
        setState(() {
          _preview = preview;
          for (final entry in preview.entries) {
            if (entry.value['matchedCustomerId'] == null) {
              _matches.remove(entry.key);
            } else {
              _matches[entry.key] = entry.value;
            }
          }
        });
      }
    } on Object catch (failure) {
      if (!_current(generation)) return;
      setState(() {
        if (failure is AppFailure && failure.kind == FailureKind.forbidden) {
          _resetSession(denied: true);
          return;
        }
        _error = failure is AppFailure ? failure.userMessage : '无法完成导入请求，请重试';
        if (commit) {
          _preview = {};
          if (failure is AppFailure) {
            for (final field in failure.fields.entries) {
              final parts = field.key.split('.');
              if (parts.length < 3 || parts.first != 'rows') continue;
              final row = int.tryParse(parts[1]);
              if (row != null) {
                _rejected[row] = field.value;
                if (failure.code == 'IMPORT_PREVIEW_STALE') {
                  _matches.remove(row);
                }
              }
            }
          }
        }
      });
    } finally {
      if (_current(generation)) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final selection = selectCustomerImportRows(
      rows ?? const <CustomerImportRow>[],
      _edits,
      excluded: _excluded,
    );
    final canPreview =
        !_busy && selection.winners.isNotEmpty && selection.conflicts.isEmpty;
    final canCommit =
        canPreview &&
        _preview.length == selection.winners.length &&
        _preview.values.every(
          (row) => {'CREATE', 'UPDATE', 'SKIP'}.contains(row['status']),
        );
    if (_session?.snapshot.value.isAdmitted == false) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    if (_forbidden) {
      return const Align(
        alignment: Alignment.topLeft,
        child: Text('当前账号无权导入客户。'),
      );
    }
    final metrics = _metrics != null
        ? CustomerImportMetrics(controller: _metrics!)
        : const SizedBox.shrink();
    if (rows == null && _result == null) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            metrics,
            Material(
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: theme.dividerColor),
                borderRadius: AppTheme.colors(context)
                    .panelRadius(BorderRadius.circular(16)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '从 Excel 导入客户',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '请选择不超过 5 MiB 的 .xlsx 文件。浏览器只读取第一个工作表，确认导入后才会写入客户资料。',
                    ),
                    const SizedBox(height: 20),
                    PaperButton(
                      onPressed: _busy ? null : _choose,
                      label: '选择 Excel',
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error case final error?)
                      Text(
                        error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .36,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  metrics,
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PaperButton(
                        variant: PaperButtonVariant.secondary,
                        onPressed: _busy ? null : _choose,
                        label: rows == null ? '选择 Excel' : '重新选择 Excel',
                      ),
                      if (rows != null) ...[
                        PaperButton(
                          variant: PaperButtonVariant.secondary,
                          onPressed: canPreview ? () => _send(selection) : null,
                          label: '预览',
                        ),
                        PaperButton(
                          onPressed: canCommit
                              ? () => _send(selection, commit: true)
                              : null,
                          label: '确认导入',
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_busy) const LinearProgressIndicator(),
                  if (_result case final result?) Text(result),
                  if (_skippedDetails.isNotEmpty)
                    ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      itemCount: _skippedDetails.length,
                      itemBuilder: (_, index) => Text(_skippedDetails[index]),
                    ),
                  if (_error case final error?)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (rows != null) ...[
                    Wrap(
                      spacing: 16,
                      children: [
                        Text(
                          _filename ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          '共 ${rows.length} 行，错误 ${rows.where((row) => row.errors.isNotEmpty).length} 行',
                        ),
                      ],
                    ),
                    if (_preview.isNotEmpty)
                      Text(
                        '预览：新建 ${_statusCount('CREATE')}，更新 ${_statusCount('UPDATE')}，'
                        '跳过 ${_statusCount('SKIP')}，冲突 ${_statusCount('CONFLICT')}',
                      ),

                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
          if (rows != null) ...[
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('未发现可导入的数据行'))
                  : DefaultTextStyle.merge(
                      style: const TextStyle(fontSize: 14),
                      child: Scrollbar(
                        controller: _horizontal,
                        thumbVisibility: true,
                        notificationPredicate: (event) =>
                            event.metrics.axis == Axis.horizontal,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(scrollbars: false),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _draftTable(rows, selection),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  int _statusCount(String status) =>
      _preview.values.where((row) => row['status'] == status).length;

  void _edit(CustomerImportRow row, int field, String edited) {
    setState(() {
      if (field >= 0) {
        final index = _rows!.indexWhere((item) => item.number == row.number);
        if (index >= 0) {
          final updated = _rows![index].edit(field, edited);
          if (updated.name != row.name) _matches.remove(row.number);
          _rows![index] = updated;
        }
      } else {
        _edits[row.number] = (
          type: _edits[row.number]?.type,
          notesPresent: true,
          notes: edited.trim().isEmpty ? null : edited.trim(),
        );
      }
      _invalidate();
    });
  }

  static const _widths = <double>[44, 114, 156, 88, 170, 128, 128, 106, 106];

  Widget _cell(int column, Widget child) => column == 0
      ? _fixedCell(column, child)
      : Expanded(
          flex: _widths[column].toInt(),
          child: _fixedCell(column, child),
        );

  Widget _fixedCell(int column, Widget child) => SizedBox(
    width: _widths[column],
    child: Padding(padding: const EdgeInsets.all(4), child: child),
  );

  Widget _draftTable(
    List<CustomerImportRow> rows,
    CustomerImportSelection selection,
  ) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      controller: _horizontal,
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: _widths
            .reduce((total, width) => total + width)
            .clamp(constraints.maxWidth, double.infinity),
        height: constraints.maxHeight,
        child: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppTheme.colors(context).isAdminLight
                    ? Theme.of(context).colorScheme.surface
                    : Theme.of(context).colorScheme.surfaceContainerLow,
                border: Border(
                  top: BorderSide(
                    color: AppTheme.colors(context).ink,
                    width: 1.4,
                  ),
                  bottom: BorderSide(color: AppTheme.colors(context).rule),
                ),
              ),
              child: Row(
                children: [
                  for (final (index, title) in const [
                    '',
                    '源行 / 状态',
                    '客户名称',
                    '客户类型',
                    '备注',
                    '会员到期日',
                    '权益已返金额',
                    '活动参与次数',
                    '未中奖次数',
                  ].indexed)
                    _cell(
                      index,
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Scrollbar(
                child: ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) =>
                      _row(context, rows[index], selection),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _editableCell(
    CustomerImportRow row,
    int field,
    String value,
    bool editable,
  ) {
    if (editable && _activeCell == (row.number, field)) {
      return TextFormField(
        key: ValueKey((row.number, field)),
        initialValue: field == 1 && row.source[1].isEmpty ? '' : value,
        autofocus: true,
        style: const TextStyle(fontSize: 14),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.all(4),
        ),
        onChanged: (edited) => _edit(row, field, edited),
        onFieldSubmitted: (_) => setState(() => _activeCell = null),
        onTapOutside: (_) => setState(() => _activeCell = null),
      );
    }
    return InkWell(
      onTap: editable
          ? () => setState(() => _activeCell = (row.number, field))
          : null,
      child: Text(
        value.isEmpty ? '—' : value,
        style: const TextStyle(fontSize: 14),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    CustomerImportRow row,
    CustomerImportSelection selection,
  ) {
    final expiry = row.membershipExpiresOn?.toIso8601String().split('T').first;
    final values = [...row.source];
    if (expiry != null) values[1] = expiry;
    if (values[1].isEmpty) values[1] = '未知';
    return _draftRow(context, row, values, selection);
  }

  Widget _draftRow(
    BuildContext context,
    CustomerImportRow row,
    List<String> values,
    CustomerImportSelection selection,
  ) {
    final number = row.number;
    final excluded = _excluded.contains(number);
    final edits = _edits[number];
    final preview = _preview[number];
    final match = _matches[number];
    final existing = match?['existing'];
    final initialType = existing is Map
        ? existing['customerType'] as String?
        : null;
    final initialNotes = existing is Map ? existing['notes'] as String? : null;
    final previousExpiry = existing is Map
        ? existing['membershipExpiresOn']
        : null;
    final notes = edits?.notesPresent == true ? edits!.notes : initialNotes;
    final errors = [
      ...row.errors.entries.map((item) => '${item.key}：${item.value}'),
      ?selection.conflicts[number],
      ?_rejected[number],
      if (preview?['errors'] case final Map errors)
        ...errors.values.whereType<String>(),
    ];
    final label = excluded
        ? '已排除'
        : switch (preview?['status']) {
            'CREATE' => '将创建',
            'UPDATE' => '将更新',
            'SKIP' => '将跳过',
            'CONFLICT' => '冲突',
            _ => selection.skipped.contains(number) ? '文件内跳过' : '待预览',
          };
    final styles = Theme.of(context);
    final editable = !_busy && !excluded;
    return Container(
      color: match != null
          ? Color.alphaBlend(
              Colors.green.withValues(alpha: 0.14),
              styles.colorScheme.surface,
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _cell(
                0,
                IconButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          if (!_excluded.remove(number)) _excluded.add(number);
                          _activeCell = null;
                          _invalidate();
                        }),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.all(4),
                  tooltip: excluded ? '恢复第 $number 行' : '排除第 $number 行',
                  icon: AppTheme.colors(context).isAdminLight
                      ? EditorialIcon(
                          excluded ? EditorialGlyph.back : EditorialGlyph.close,
                          color: excluded
                              ? AppTheme.colors(context).blueIcon
                              : AppTheme.colors(context).redIcon,
                        )
                      : Icon(excluded ? Icons.undo : Icons.close),
                ),
              ),
              _cell(
                1,
                Text('第 $number 行\n$label', style: styles.textTheme.titleSmall),
              ),
              _cell(2, _editableCell(row, 0, values[0], editable)),
              _cell(
                3,
                DropdownButton<String>(
                  isDense: true,
                  isExpanded: true,
                  value: edits?.type ?? initialType ?? 'ORDINARY',
                  items: const [
                    DropdownMenuItem(value: 'ORDINARY', child: Text('普通')),
                    DropdownMenuItem(value: 'ENTERPRISE', child: Text('企业')),
                  ],
                  onChanged: editable
                      ? (type) {
                          setState(() {
                            _edits[number] = (
                              type: type,
                              notesPresent: edits?.notesPresent ?? false,
                              notes: edits?.notes,
                            );
                            _invalidate();
                          });
                        }
                      : null,
                ),
              ),
              _cell(4, _editableCell(row, -1, notes ?? '', editable)),
              for (var field = 1; field < 5; field++)
                _cell(
                  field + 4,
                  _editableCell(row, field, values[field], editable),
                ),
            ],
          ),
          if (existing is Map)
            Padding(
              padding: const EdgeInsets.only(left: 48, bottom: 4),
              child: Text(
                '库内到期日 ${previousExpiry ?? '未知'}',
                style: const TextStyle(fontSize: 14),
              ),
            ),
          if (errors.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 48, bottom: 4),
              child: Text(
                errors.join(' · '),
                style: TextStyle(color: styles.colorScheme.error),
              ),
            ),
        ],
      ),
    );
  }
}
