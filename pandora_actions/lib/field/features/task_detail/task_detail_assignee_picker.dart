import 'dart:async';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import 'task_detail_models.dart';
import 'task_detail_repository.dart';

/// 打开「选择关联人」浮层。
///
/// 返回确认后的人员列表；取消返回 `null`（不做任何变更）。
///
/// 数据来自可注入的 [TaskAssigneeDirectory]：未接入真实人员目录时端口**显式失败**，
/// 浮层如实显示失败与重试，绝不把「读不到」显示成「没有可选人员」。
Future<List<TaskPerson>?> showTaskAssigneePicker(
  BuildContext context, {
  required TaskAssigneeDirectory directory,
  required List<TaskPerson> selected,
}) {
  return showModalBottomSheet<List<TaskPerson>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (BuildContext context) =>
        TaskAssigneePickerSheet(directory: directory, selected: selected),
  );
}

/// 关联人选择浮层（勾选 + 确认回写草稿）。
class TaskAssigneePickerSheet extends StatefulWidget {
  const TaskAssigneePickerSheet({
    super.key,
    required this.directory,
    required this.selected,
  });

  final TaskAssigneeDirectory directory;

  /// 已选（打开时的草稿状态）。
  final List<TaskPerson> selected;

  @override
  State<TaskAssigneePickerSheet> createState() =>
      TaskAssigneePickerSheetState();
}

class TaskAssigneePickerSheetState extends State<TaskAssigneePickerSheet> {
  final TextEditingController _query = TextEditingController();

  late List<TaskPerson> _selected;
  List<TaskPerson> _results = const <TaskPerson>[];
  TaskDetailFailure? _failure;
  bool _loading = false;
  bool _loaded = false;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    _selected = List<TaskPerson>.of(widget.selected);
    _loading = true;
    // 首次读取在 initState 里只发起，不 setState；回包后的状态更新才是安全的。
    unawaited(_fetch(''));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _isSelected(TaskPerson person) =>
      _selected.any((TaskPerson item) => item.id == person.id);

  void _toggle(TaskPerson person, bool? value) {
    setState(() {
      if (value ?? false) {
        if (!_isSelected(person)) {
          _selected = <TaskPerson>[..._selected, person];
        }
      } else {
        _selected = _selected
            .where((TaskPerson item) => item.id != person.id)
            .toList(growable: false);
      }
    });
  }

  Future<void> _search(String query) async {
    _lastQuery = query;
    setState(() {
      _loading = true;
      _failure = null;
    });
    await _fetch(query);
  }

  Future<void> _fetch(String query) async {
    _lastQuery = query;
    try {
      final List<TaskPerson> found = await widget.directory.searchAssignable(
        query,
      );
      if (!mounted || query != _lastQuery) return; // 过期响应不回写
      setState(() {
        _results = found;
        _loading = false;
        _loaded = true;
      });
    } on TaskDetailFailure catch (failure) {
      if (!mounted || query != _lastQuery) return;
      setState(() {
        _failure = failure;
        _loading = false;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted || query != _lastQuery) return;
      setState(() {
        _failure = const TaskDetailFailure(
          TaskDetailFailureKind.unknown,
          message: '人员读取失败，请重试。',
        );
        _loading = false;
        _loaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.fieldPage,
          0,
          AppSpace.fieldPage,
          AppSpace.sm,
        ),
        child: SizedBox(
          height: maxHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('选择关联人', style: text.section),
              const SizedBox(height: AppSpace.xs),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: PaperTextField(
                      label: '搜索姓名',
                      controller: _query,
                      textInputAction: TextInputAction.search,
                      onFieldSubmitted: (String value) =>
                          unawaited(_search(value)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  PaperButton(
                    label: '搜索',
                    variant: PaperButtonVariant.secondary,
                    icon: PaperGlyph.search,
                    onPressed: () => _search(_query.text),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.xs),
              Expanded(child: _buildResults(context)),
              const SizedBox(height: AppSpace.xs),
              Row(
                children: <Widget>[
                  Expanded(
                    child: PaperButton(
                      label: '取消',
                      variant: PaperButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: PaperButton(
                      label: '确认',
                      onPressed: () => Navigator.of(context).pop(_selected),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);

    if (_loading && !_loaded) {
      // `Semantics` 不是 const 构造，故 const 只落在最内层可 const 的部件上。
      return Center(
        child: Semantics(
          liveRegion: true,
          label: '正在读取人员，请稍候',
          child: const CircularProgressIndicator(strokeWidth: AppStroke.strong),
        ),
      );
    }

    final TaskDetailFailure? failure = _failure;
    if (failure != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            PaperIcon(
              PaperGlyph.warning,
              color: AppTheme.colors(context).danger,
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              failure.userMessage,
              textAlign: TextAlign.center,
              style: text.dense,
            ),
            const SizedBox(height: AppSpace.sm),
            PaperButton(
              label: '重试',
              variant: PaperButtonVariant.secondary,
              icon: PaperGlyph.refreshHint,
              onPressed: () => _search(_lastQuery),
            ),
          ],
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(child: Text('没有可关联的人员', style: text.dense));
    }

    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (BuildContext context, int index) {
        final TaskPerson person = _results[index];
        return PaperCheckboxField(
          value: _isSelected(person),
          label: person.name,
          onChanged: (bool? value) => _toggle(person, value),
        );
      },
    );
  }
}
