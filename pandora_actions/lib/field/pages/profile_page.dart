import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';

/// 员工端「我的」页。
///
/// 统计一口径到底：**以日志条为准**，不用任务完成率 —— 任务没有独立于
/// 「已关闭」的完成态，拿完成率说话会失真。
///
/// - 活跃度：日志条数量的贡献热力图（需求方称之为「绿墙」）
/// - 工作量：挂有日志条的任务数量，不是已完成任务数
///
/// 见 openspec/specs/profile。
class FieldProfilePage extends StatefulWidget {
  const FieldProfilePage({super.key});

  @override
  State<FieldProfilePage> createState() => _FieldProfilePageState();
}

class _FieldProfilePageState extends State<FieldProfilePage> {
  ProfileView? _profile;
  ProfileStats? _stats;
  bool _loading = true;
  String? _error;

  /// 统计不得是过期数值，故每次进入本页都重取 —— 本页被 IndexedStack
  /// 保活，切走再切回不会重走 initState，用「重新可见」当进入时机。
  bool _visible = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = Visibility.of(context);
    final cameBack = visible && !_visible;
    _visible = visible;
    if (!visible) return;
    if (_started) {
      if (cameBack) _load(silent: true);
      return;
    }
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load({bool silent = false}) async {
    final session = SessionScope.of(context);
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final profileRes = await session.api.apiProfileGet();
      if (!mounted) return;
      if (profileRes.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!profileRes.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(profileRes.statusCode, profileRes.error);
        });
        return;
      }

      final statsRes = await session.api.apiProfileStatsGet();
      if (!mounted) return;
      if (statsRes.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!statsRes.isSuccessful) {
        setState(() {
          _loading = false;
          _error = _failureText(statsRes.statusCode, statsRes.error);
        });
        return;
      }

      setState(() {
        _loading = false;
        _error = null;
        _profile = profileRes.body?.data;
        _stats = statsRes.body?.data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  Future<void> _openEdit() async {
    final profile = _profile;
    if (profile == null) return;
    final updated = await Navigator.push<ProfileView>(
      context,
      MaterialPageRoute<ProfileView>(
        builder: (_) => _ProfileEditPage(profile: profile),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => _profile = updated);
    // 会话里也存着当前用户，此刻它的姓名与头像已经旧了，一并换掉。
    // 统计与资料无关，不重取。
    SessionScope.of(context).updateUser(_asCurrentUser(updated));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('我的'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _loading ? null : () => _load(silent: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(silent: true),
        child: _content(),
      ),
    );
  }

  Widget _content() {
    final profile = _profile;
    if (profile == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return _RetryView(
        message: _error ?? '没有取到个人信息',
        onRetry: () => _load(),
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        if (_error != null) _ErrorBanner(message: _error!),
        _headerCard(profile),
        const SizedBox(height: 12),
        _editEntry(),
        const SizedBox(height: 12),
        _statsCard(),
      ],
    );
  }

  Widget _headerCard(ProfileView profile) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final departments = _names(profile.departments);
    final teams = _names(profile.teams);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _avatar(profile, scheme),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _orDash(profile.name),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${_orDash(profile.username)} · ID ${profile.id ?? '—'}',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: scheme.outline),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      // 职称与职位名是两回事：职称管展示，职位名管权限。
                      _Tag(text: '职称：${_orDash(profile.jobTitle)}'),
                      _Tag(text: '职位：${_orDash(profile.position)}'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (departments.isNotEmpty)
                    Text(
                      '部门：${departments.join('、')}',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  if (teams.isNotEmpty)
                    Text(
                      '团队：${teams.join('、')}',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  Text(
                    '年龄：${profile.age?.toString() ?? '—'} · '
                    'MBTI：${_orDash(profile.mbti)}',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatar(ProfileView profile, ColorScheme scheme) {
    final name = profile.name?.trim();
    final username = profile.username?.trim();
    final source = (name != null && name.isNotEmpty)
        ? name
        : (username != null && username.isNotEmpty ? username : '');
    final initial = source.isEmpty ? '?' : source.characters.first;
    final url = profile.avatarUrl?.trim();
    return CircleAvatar(
      radius: 32,
      backgroundColor: scheme.primaryContainer,
      foregroundColor: scheme.onPrimaryContainer,
      // 用 backgroundImage 而不是 foregroundImage：取不到图时它会自动落到
      // 下面的 child（名字首字），不必自己接错误回调去切状态。
      backgroundImage: (url == null || url.isEmpty)
          ? null
          : NetworkImage(url),
      onBackgroundImageError: (url == null || url.isEmpty)
          ? null
          : (_, _) {},
      child: Text(initial, style: const TextStyle(fontSize: 24)),
    );
  }

  Widget _editEntry() {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.edit_outlined),
        title: const Text('修改个人信息'),
        subtitle: const Text('姓名、年龄、MBTI、头像'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _openEdit,
      ),
    );
  }

  Widget _statsCard() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stats = _stats;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('统计', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatTile(
                    label: '工作量',
                    value: '${stats?.workTaskCount ?? 0}',
                    hint: '挂有日志条的任务',
                  ),
                ),
                Expanded(
                  child: _StatTile(
                    label: '日志条',
                    value: '${stats?.entryCount ?? 0}',
                    hint: '累计条数',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('活跃度', style: theme.textTheme.titleSmall),
                const SizedBox(width: 8),
                Text(
                  '按日志条数量 · 近一年',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: scheme.outline),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _Heatmap(cells: stats?.heatmap ?? const <HeatCell>[]),
          ],
        ),
      ),
    );
  }
}

/// 贡献热力图 —— 需求方嘴里的「绿墙」。
///
/// 一格一天，一列一周：起点对齐到所在周的周一，故每列恰为一周。色深按格内
/// 的日志条数量分档，档位以这批数据里的最大值为标尺 —— 按绝对值分档，在日志
/// 稀疏的人身上会整墙同色，看不出起伏。
class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.cells});

  final List<HeatCell> cells;

  /// 四档绿。这里刻意不用主题色：主题色是靛蓝，一墙靛蓝就不叫绿墙了。
  static const List<Color> _greens = [
    Color(0xFF9BE9A8),
    Color(0xFF40C463),
    Color(0xFF30A14E),
    Color(0xFF216E39),
  ];

  static const double _size = 11;
  static const double _gap = 3;
  static const double _gutter = 18; // 左侧星期标签的宽度

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final byDate = <DateTime, int>{};
    for (final cell in cells) {
      final date = DateTime.tryParse(cell.date ?? '');
      if (date == null) continue;
      byDate[DateTime(date.year, date.month, date.day)] = cell.count ?? 0;
    }
    if (byDate.isEmpty) {
      return Text(
        '暂无活跃度数据',
        style: theme.textTheme.bodySmall?.copyWith(color: scheme.outline),
      );
    }

    final dates = byDate.keys.toList()..sort();
    final first = dates.first;
    final last = dates.last;
    // 一律用「构造新日期」而不是 add(Duration)：跨夏令时加一天可能退回前一天，
    // 而构造法由构造函数自己规范化。
    var cursor = DateTime(
      first.year,
      first.month,
      first.day - (first.weekday - 1),
    );
    final weeks = <List<_HeatDay?>>[];
    final monthAt = <int, int>{}; // 列号 -> 该列里出现的「1 号」的月份
    while (!cursor.isAfter(last)) {
      final row = cursor.weekday - 1; // 周一为第一行
      if (row == 0 || weeks.isEmpty) weeks.add(List<_HeatDay?>.filled(7, null));
      final day = DateTime(cursor.year, cursor.month, cursor.day);
      weeks.last[row] = _HeatDay(day, byDate[day] ?? 0);
      if (cursor.day == 1) monthAt[weeks.length - 1] = cursor.month;
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }

    final maxCount = byDate.values.fold<int>(1, (a, b) => b > a ? b : a);
    const step = _size + _gap;
    final width = _gutter + weeks.length * step;

    // 月份标签至少隔四列才落一个，否则会挤成一团。
    final labels = <MapEntry<int, int>>[];
    var lastLabeled = -4;
    for (var w = 0; w < weeks.length; w++) {
      final month = monthAt[w];
      if (month == null || w - lastLabeled < 4) continue;
      lastLabeled = w;
      labels.add(MapEntry(w, month));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: width,
            height: 14,
            child: Stack(
              children: [
                for (final label in labels)
                  Positioned(
                    left: _gutter + label.key * step,
                    top: 0,
                    child: Text(
                      '${label.value}月',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: scheme.outline, fontSize: 10),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  for (var row = 0; row < 7; row++)
                    SizedBox(
                      width: _gutter,
                      height: step,
                      child: (row.isEven)
                          ? Text(
                              _rowLabels[row],
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.outline,
                                fontSize: 9,
                              ),
                            )
                          : null,
                    ),
                ],
              ),
              for (final week in weeks)
                Column(
                  children: [
                    for (final day in week) _cell(theme, day, maxCount),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '少',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: scheme.outline),
              ),
              for (final color in [
                scheme.surfaceContainerHighest,
                ..._greens,
              ])
                Container(
                  width: _size,
                  height: _size,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              Text(
                '多',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: scheme.outline),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(ThemeData theme, _HeatDay? day, int maxCount) {
    if (day == null) {
      // 首尾不足整周的空位，不画格子，免得看着像「那天没有日志」。
      return const SizedBox(width: _size, height: _size + _gap);
    }
    return Tooltip(
      message: '${_dateKey(day.date)}：${day.count} 条',
      child: Container(
        width: _size,
        height: _size,
        margin: const EdgeInsets.only(right: _gap, bottom: _gap),
        decoration: BoxDecoration(
          color: _heatColor(day.count, maxCount, theme.colorScheme),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  static const List<String> _rowLabels = ['一', '', '三', '', '五', '', ''];

  static String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static Color _heatColor(int count, int max, ColorScheme scheme) {
    if (count <= 0) return scheme.surfaceContainerHighest;
    var level = ((count / max) * _greens.length).ceil();
    if (level < 1) level = 1;
    if (level > _greens.length) level = _greens.length;
    return _greens[level - 1];
  }
}

/// 热力图的一格。多带一个日期，好让长按时说得清是哪天。
class _HeatDay {
  const _HeatDay(this.date, this.count);

  final DateTime date;
  final int count;
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.hint,
  });

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall
              ?.copyWith(color: theme.colorScheme.primary),
        ),
        Text(label, style: theme.textTheme.labelLarge),
        Text(
          hint,
          style: theme.textTheme.labelSmall
              ?.copyWith(color: theme.colorScheme.outline),
        ),
      ],
    );
  }
}

/// 个人信息修改页。
///
/// 可改的只有姓名、年龄、MBTI、头像 —— 这与服务端一侧的可改字段一致：职位名
/// 与职称只由管理员在管理端逐人编辑，不在这里改。
class _ProfileEditPage extends StatefulWidget {
  const _ProfileEditPage({required this.profile});

  final ProfileView profile;

  @override
  State<_ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<_ProfileEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _mbti;
  late final TextEditingController _avatar;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name = TextEditingController(text: profile.name ?? '');
    _age = TextEditingController(text: profile.age?.toString() ?? '');
    _mbti = TextEditingController(text: profile.mbti ?? '');
    _avatar = TextEditingController(text: profile.avatarUrl ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _mbti.dispose();
    _avatar.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final session = SessionScope.of(context);
    // 先取好 navigator：等回来之后本页可能已经不在树上。
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await session.api.apiProfilePut(
        body: UpdateProfileRequest(
          name: _name.text.trim(),
          age: int.tryParse(_age.text.trim()),
          mbti: _mbti.text.trim(),
          avatarUrl: _avatar.text.trim(),
        ),
      );
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.isSuccessful) {
        setState(() {
          _saving = false;
          _error = _failureText(res.statusCode, res.error);
        });
        return;
      }
      setState(() => _saving = false);
      // 把改好的资料交回「我的」，省掉一次重取。
      navigator.pop(res.body?.data);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('修改个人信息'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: '姓名',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
              validator: (value) =>
                  (value == null || value.trim().isEmpty) ? '姓名不能为空' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _age,
              decoration: const InputDecoration(
                labelText: '年龄',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return null;
                final age = int.tryParse(text);
                if (age == null) return '年龄请填数字';
                if (age < 0 || age > 200) return '年龄超出范围';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mbti,
              decoration: const InputDecoration(
                labelText: 'MBTI',
                hintText: '如 INTJ，可留空',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _avatar,
              decoration: const InputDecoration(
                labelText: '头像地址',
                hintText: '可留空',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            Text(
              '职位名与职称由管理员在管理端设置，这里改不了。',
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: scheme.outline),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: TextStyle(color: scheme.onErrorContainer, fontSize: 12),
      ),
    );
  }
}

class _RetryView extends StatelessWidget {
  const _RetryView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 48, color: scheme.outline),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 界面上的「我的」来源于 ProfileView，会话里那份 CurrentUser 是同一件事的
/// 另一个形状。改完资料把它一并换掉，省得别的页面拿着旧的姓名或头像。
CurrentUser _asCurrentUser(ProfileView profile) => CurrentUser(
      id: profile.id,
      username: profile.username,
      name: profile.name,
      position: profile.position,
      jobTitle: profile.jobTitle,
      age: profile.age,
      mbti: profile.mbti,
      avatarUrl: profile.avatarUrl,
      departments: _names(profile.departments),
      teams: _names(profile.teams),
    );

List<String> _names(List<NamedRef>? refs) => [
      for (final ref in refs ?? const <NamedRef>[])
        if ((ref.name ?? '').isNotEmpty) ref.name!,
    ];

String _orDash(String? value) =>
    (value == null || value.isEmpty) ? '—' : value;

/// 把非 2xx 的响应翻成一句给人看的话。见 home_page.dart 里同一处说明。
String _failureText(int statusCode, Object? error) {
  if (error is String && error.isNotEmpty) {
    try {
      final body = jsonDecode(error);
      if (body is Map) {
        final detail = body['error'];
        if (detail is Map) {
          final message = detail['message'];
          if (message is String && message.isNotEmpty) return message;
        }
      }
    } catch (_) {
      // 不是 JSON 就当作纯文本，例如网关回的错误页。
    }
  }
  return '请求失败（HTTP $statusCode）';
}
