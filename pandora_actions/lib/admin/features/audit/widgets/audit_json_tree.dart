import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// 系统日志 before_json / after_json 的统一 JSON 树。
///
/// 服务端返回的是一层业务字段对象；这里仍按通用 JSON 规则递归渲染对象与数组，
/// 既覆盖当前扁平快照，也不会在将来出现嵌套值时退化成一段原始字符串。对象节点
/// 可展开/折叠，标量直接显示；不提供编辑、导入或任意 JSON 粘贴入口。
class AuditJsonTree extends StatelessWidget {
  const AuditJsonTree({
    super.key,
    required this.data,
    required this.side,
    this.emptyLabel = '无',
  });

  /// `before` 或 `after`，用于稳定测试 key 与读屏语义。
  final String side;

  final Map<String, dynamic> data;
  final String emptyLabel;

  static Key treeKey(String side) => ValueKey<String>('audit-json-tree-$side');

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    if (data.isEmpty) {
      return Text(
        emptyLabel,
        key: treeKey(side),
        style: styles.dense.copyWith(color: colors.inkMuted),
      );
    }
    return Container(
      key: treeKey(side),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xs,
        vertical: AppSpace.xxs,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadius.chipBorder,
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: _JsonObject(
        side: side,
        path: r'$',
        entries: data.entries.toList(),
        depth: 0,
      ),
    );
  }
}

/// 一个 JSON 对象节点：标题行可折叠，子项按缩进排列。
class _JsonObject extends StatefulWidget {
  const _JsonObject({
    required this.side,
    required this.path,
    required this.entries,
    required this.depth,
  });

  final String side;
  final String path;
  final List<MapEntry<String, dynamic>> entries;
  final int depth;

  @override
  State<_JsonObject> createState() => _JsonObjectState();
}

class _JsonObjectState extends State<_JsonObject> {
  late bool _expanded = widget.depth < 1;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        InkWell(
          key: ValueKey<String>(
            'audit-json-toggle-${widget.side}-${widget.path}',
          ),
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: AppRadius.chipBorder,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_right,
                  size: 16,
                  color: colors.inkMuted,
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    '${widget.path} {${widget.entries.length}}',
                    style: styles.dense.copyWith(
                      color: colors.inkMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          for (final MapEntry<String, dynamic> entry in widget.entries)
            _JsonValueRow(
              side: widget.side,
              path: '${widget.path}.${entry.key}',
              name: entry.key,
              value: entry.value,
              depth: widget.depth + 1,
            ),
      ],
    );
  }
}

/// 单个字段：标量直接展示，对象/数组递归展开。
class _JsonValueRow extends StatelessWidget {
  const _JsonValueRow({
    required this.side,
    required this.path,
    required this.name,
    required this.value,
    required this.depth,
  });

  final String side;
  final String path;
  final String name;
  final dynamic value;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Widget content;
    if (value is Map) {
      final List<MapEntry<String, dynamic>> entries = value.entries
          .map(
            (MapEntry<dynamic, dynamic> e) =>
                MapEntry<String, dynamic>(e.key.toString(), e.value),
          )
          .toList();
      content = _JsonObject(
        side: side,
        path: path,
        entries: entries,
        depth: depth,
      );
    } else if (value is List) {
      content = _JsonObject(
        side: side,
        path: path,
        entries: <MapEntry<String, dynamic>>[
          for (int i = 0; i < value.length; i++)
            MapEntry<String, dynamic>('$i', value[i]),
        ],
        depth: depth,
      );
    } else {
      content = Text(
        _formatScalar(value),
        key: ValueKey<String>('audit-json-value-$side-$path'),
        style: styles.dense.copyWith(
          color: value == null ? colors.inkMuted : colors.ink,
        ),
      );
    }
    // 字段名与值按可用宽度自然换行：长字段名或放大字号时值换到下一行，
    // 而不是让行内容挤出快照容器。字段名与值仍保持独立文本节点。
    return Padding(
      padding: EdgeInsets.only(left: depth * 14.0, top: 1, bottom: 1),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.start,
        runSpacing: 2,
        children: <Widget>[
          Text(
            '$name: ',
            key: ValueKey<String>('audit-json-key-$side-$path'),
            style: styles.dense.copyWith(
              color: colors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          content,
        ],
      ),
    );
  }

  static String _formatScalar(dynamic value) {
    if (value == null) return 'null';
    if (value is String) return '"$value"';
    return value.toString();
  }
}
