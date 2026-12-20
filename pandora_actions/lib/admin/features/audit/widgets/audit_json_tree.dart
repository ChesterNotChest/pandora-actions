import 'package:flutter/material.dart';
import 'package:collection/collection.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/editorial_icon.dart';
import '../audit_snapshot_labels.dart';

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
    this.compareData = const {},
    this.showDiff = false,
    this.emptyLabel = '无',
  });

  /// `before` 或 `after`，用于稳定测试 key 与读屏语义。
  final String side;

  final Map<String, dynamic> data;
  final Map<String, dynamic> compareData;
  final bool showDiff;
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
        borderRadius: colors.panelRadius(AppRadius.chipBorder),
        border: Border.all(color: colors.hairline, width: AppStroke.hair),
      ),
      child: _JsonObject(
        side: side,
        path: r'$',
        entries: data.entries.toList(),
        comparison: compareData,
        showDiff: showDiff,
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
    required this.comparison,
    required this.showDiff,
  });

  final String side;
  final String path;
  final List<MapEntry<String, dynamic>> entries;
  final int depth;
  final Map<String, dynamic> comparison;
  final bool showDiff;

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
          borderRadius: colors.panelRadius(AppRadius.chipBorder),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (colors.isAdminLight)
                  EditorialIcon(
                    _expanded ? EditorialGlyph.down : EditorialGlyph.right,
                    size: 16,
                    color: colors.inkMuted,
                  )
                else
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
              comparison: widget.comparison[entry.key],
              hasComparison: widget.comparison.containsKey(entry.key),
              showDiff: widget.showDiff,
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
    required this.comparison,
    required this.hasComparison,
    required this.showDiff,
  });

  final String side;
  final String path;
  final String name;
  final dynamic value;
  final int depth;
  final dynamic comparison;
  final bool hasComparison;
  final bool showDiff;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles styles = AppTheme.text(context);
    final AppColors colors = AppTheme.colors(context);
    final Widget content;
    if (value is Map) {
      final entries = [
        for (final entry in (value as Map).entries)
          MapEntry<String, dynamic>(entry.key.toString(), entry.value),
      ];
      content = _JsonObject(
        side: side,
        path: path,
        entries: entries,
        depth: depth,
        comparison: comparison is Map
            ? Map<String, dynamic>.from(comparison)
            : const {},
        showDiff: showDiff,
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
        comparison: comparison is List
            ? {for (var i = 0; i < comparison.length; i++) '$i': comparison[i]}
            : const {},
        showDiff: showDiff,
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
    final changed =
        !hasComparison ||
        !const DeepCollectionEquality().equals(value, comparison);
    final highlight = showDiff && changed;
    final scalarHighlight = highlight && value is! Map && value is! List;
    return Container(
      color: scalarHighlight
          ? (side == 'before'
                ? const Color(0x33f85149)
                : const Color(0x332da44e))
          : null,
      padding: EdgeInsets.only(left: depth * 14.0, top: 1, bottom: 1),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.start,
        runSpacing: 2,
        children: <Widget>[
          if (highlight)
            Text(side == 'before' ? '− ' : '+ ', style: styles.dense),
          if (auditSnapshotLabels[name] case final label?)
            Text(
              '$label · ',
              style: styles.dense.copyWith(fontWeight: FontWeight.w600),
            ),
          Text(
            '$name: ',
            key: ValueKey<String>('audit-json-key-$side-$path'),
            style: styles.dense.copyWith(
              color: highlight
                  ? (side == 'before'
                        ? (colors.isAdminLight
                              ? const Color(0xffb42318)
                              : const Color(0xffffaaa4))
                        : (colors.isAdminLight
                              ? const Color(0xff1a7f37)
                              : const Color(0xff91e5a7)))
                  : colors.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          content,
          if (auditValueLabel(name, value) case final label?)
            Text(
              '（$label）',
              style: styles.dense.copyWith(color: colors.inkMuted),
            ),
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
