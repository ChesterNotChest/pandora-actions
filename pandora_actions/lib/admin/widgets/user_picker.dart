import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';

/// 从人员里挑若干个。
///
/// 本系统里「挑人」是多对多的默认动作：任务的关联人、部门的成员、团队的成员，
/// 三处都是多对多（见 openspec/specs/data-model）。故挑人的界面只做一份。
///
/// 返回选中的 id 列表；取消返回 null —— 两者不同：取消表示「这次什么都不做」，
/// 空列表表示「一个都不留」，调用方要能分辨。
class UserPicker extends StatefulWidget {
  const UserPicker({
    super.key,
    required this.candidates,
    required this.selected,
    required this.title,
  });

  final List<UserSummary> candidates;
  final List<int> selected;
  final String title;

  static Future<List<int>?> show(
    BuildContext context, {
    required List<UserSummary> candidates,
    required List<int> selected,
    required String title,
  }) {
    return showDialog<List<int>>(
      context: context,
      builder: (context) => UserPicker(
        candidates: candidates,
        selected: selected,
        title: title,
      ),
    );
  }

  @override
  State<UserPicker> createState() => _UserPickerState();
}

class _UserPickerState extends State<UserPicker> {
  late final Set<int> _picked = widget.selected.toSet();
  String _keyword = '';

  List<UserSummary> get _visible {
    final keyword = _keyword.trim().toLowerCase();
    if (keyword.isEmpty) return widget.candidates;
    return widget.candidates.where((u) {
      final name = (u.name ?? '').toLowerCase();
      final username = (u.username ?? '').toLowerCase();
      return name.contains(keyword) || username.contains(keyword);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = _visible;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 浏览器原生 Ctrl+F 对 Flutter Web 无效（文字不在 DOM 里），
            // 故凡是长列表都得自带搜索。见 README 的「已知约束」。
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: '按姓名或登录名筛选',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _keyword = value),
            ),
            const SizedBox(height: 8),
            Text(
              '已选 ${_picked.length} 人 / 共 ${widget.candidates.length} 人',
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Text(
                        widget.candidates.isEmpty ? '没有可选的人员' : '没有匹配的人员',
                        style: TextStyle(color: scheme.outline),
                      ),
                    )
                  : ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (context, index) {
                        final user = visible[index];
                        final id = user.id;
                        if (id == null) return const SizedBox.shrink();
                        return CheckboxListTile(
                          dense: true,
                          value: _picked.contains(id),
                          title: Text(user.name ?? '未命名'),
                          subtitle: Text(
                            [
                              user.position ?? '',
                              if ((user.departments ?? []).isNotEmpty)
                                (user.departments ?? [])
                                    .map((d) => d.name ?? '')
                                    .join('、'),
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: const TextStyle(fontSize: 12),
                          ),
                          onChanged: (checked) => setState(() {
                            if (checked == true) {
                              _picked.add(id);
                            } else {
                              _picked.remove(id);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_picked.toList()),
          child: const Text('确定'),
        ),
      ],
    );
  }
}
