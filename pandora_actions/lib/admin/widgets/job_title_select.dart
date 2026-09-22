import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';

/// 未设置职称时用的哨兵值。
///
/// 不用 null：职称网格里不存在空串，用它当「未设置」在类型上是安全的，
/// 也免得下拉框的 value 在 null 与非 null 之间反复。
const String kNoJobTitle = '';

/// 把职称网格排成「层级升序，同层按序列」。
///
/// 序列的先后取自服务端给出的次序，不在这里硬编码「管理、技术、业务、技能」——
/// 那份次序是规格的一部分，客户端再抄一遍就等于规格改字面量时要改两处。
List<JobTitleItem> orderJobTitles(List<JobTitleItem> items) {
  final tracks = <String>[];
  for (final item in items) {
    final track = item.track;
    if (track != null && !tracks.contains(track)) tracks.add(track);
  }
  int trackIndex(String? track) {
    final index = tracks.indexOf(track ?? '');
    return index < 0 ? tracks.length : index;
  }

  final ordered = List<JobTitleItem>.of(items);
  ordered.sort((a, b) {
    final byLevel = (a.level ?? 0).compareTo(b.level ?? 0);
    if (byLevel != 0) return byLevel;
    return trackIndex(a.track).compareTo(trackIndex(b.track));
  });
  return ordered;
}

/// 职称下拉框 —— 全系统里修改职称的**唯一入口**。
///
/// 规格要求职称「只能由管理员在管理端的人员管理页面逐人编辑，SHALL 以下拉框
/// 形式提供选择」。故它长在人员列表的每一行里，而不是藏进编辑弹窗；
/// 取值也限定在 `apiMetaJobTitlesGet` 给出的 4 序列 × 7 层级共 28 个名称内。
///
/// 职称**不参与权限判定**（见 openspec/specs/job-title），所以这里的改动
/// 不牵扯任何放行逻辑，只是展示口径变了。
class JobTitleSelect extends StatelessWidget {
  const JobTitleSelect({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.width = 168,
  });

  final List<JobTitleItem> items;

  /// 当前职称；[kNoJobTitle] 表示未设置。
  final String value;

  final ValueChanged<String> onChanged;

  /// 无权编辑时置灰。判定在服务端（职称只由管理员编辑），这里只是不把
  /// 一个必然失败的下拉框摆出来。
  final bool enabled;

  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ordered = orderJobTitles(items);

    // 当前值不在网格里（例如网格改过字面量）时不静默丢值，如实展示，
    // 否则用户会以为职称被清了。
    final known = value.isEmpty || ordered.any((t) => t.label == value);

    // 用 DropdownButton 而不是 DropdownButtonFormField：后者管的是「表单初始
    // 值」，而这里的值在保存后会由外层重建换掉，受控组件才对得上。
    return SizedBox(
      width: width,
      child: DropdownButton<String>(
        value: known ? value : null,
        isDense: true,
        isExpanded: true,
        hint: Text(
          known ? '未设置' : value,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: scheme.outline),
        ),
        items: [
          const DropdownMenuItem<String>(
            value: kNoJobTitle,
            child: Text('未设置', style: TextStyle(fontSize: 13)),
          ),
          for (final item in ordered)
            if (item.label != null)
              DropdownMenuItem<String>(
                value: item.label,
                child: Text(
                  item.track == null
                      ? item.label!
                      : '${item.track} · ${item.label}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
        ],
        onChanged: enabled
            ? (next) {
                if (next != null && next != value) onChanged(next);
              }
            : null,
      ),
    );
  }
}
