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
            _ActivitySection(cells: stats?.heatmap ?? const <HeatCell>[]),
          ],
        ),
      ),
    );
  }
}

/// 活跃度 —— 需求方嘴里的「绿墙」。
///
/// 一格一天，一列一周：最右一列是本周（今天就在那一列里），向左回溯整数周。
/// **显示多少天由可用宽度算出来**，不写死天数：窄屏少几周，横屏与大屏机多几周，
/// 格子始终停在看得清的大小上。原先铺满一整年的做法（53 列塞进手机宽度）每格
/// 小到读不出，故只呈现放得下的「最新那一段」；也不给它横向拖动 —— 放不下的
/// 部分不是「拖着看」，而是本来就不该塞进来。
///
/// 色深按格内的日志条数量分档，档位以**当前可见这批**的最大值为标尺 —— 按绝对
/// 值分档，在日志稀疏的人身上会整墙同色，看不出起伏。
class _ActivitySection extends StatelessWidget {
  const _ActivitySection({required this.cells});

  final List<HeatCell> cells;

  /// 四档绿。这里刻意不用主题色：主题色是靛蓝，一墙靛蓝就不叫绿墙了。
  static const List<Color> _greens = [
    Color(0xFF9BE9A8),
    Color(0xFF40C463),
    Color(0xFF30A14E),
    Color(0xFF216E39),
  ];

  static const double _gap = 3;
  static const double _minCell = 11; // 再小就数不清了
  static const double _maxCell = 16; // 再大就不像热力图了
  static const double _gutter = 18; // 左侧星期标签的宽度
  static const double _labelRoom = 30; // 「12月」这类刻度大约占的宽度

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final byDate = _byDate(cells);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 「放得下多少」得先知道放的地方有多宽。真遇上宽度不受限的宿主
        // （横向列表一类），退回屏宽估一个，总好过拿无穷去算列数。
        final avail = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final today = _today();

        if (byDate.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(theme, scheme, null),
              const SizedBox(height: 8),
              Text(
                '暂无活跃度数据',
                style:
                    theme.textTheme.bodySmall?.copyWith(color: scheme.outline),
              ),
            ],
          );
        }

        final first = byDate.keys.reduce((a, b) => a.isBefore(b) ? a : b);
        final lastMonday = _mondayOf(today);
        // 墙最多回溯到「数据最早那天所在的那一周」：再往左没有数据，铺出来
        // 只会让人把「没数据」看成「那天没写日志」。
        final weeksByData = _daysBetween(_mondayOf(first), lastMonday) ~/ 7 + 1;

        var weeks = _fittedWeeks(avail, _minCell, weeksByData);
        var cell = (avail - _gutter) / weeks - _gap;
        if (cell > _maxCell) {
          // 宽屏：格子不再长胖，改回多铺几周（仍以数据覆盖的周数为限）。
          cell = _maxCell;
          weeks = _fittedWeeks(avail, _maxCell, weeksByData);
        }
        if (cell < 4) cell = 4; // 极窄兜底：宁可挤几像素，也不要零或负的宽度

        // 左端落在周一、右端落在今天：左边若留半截列，七行星期标签就整体
        // 错位；右边那半列是「本周还没过完」，本该空着。
        final start = DateTime(
          lastMonday.year,
          lastMonday.month,
          lastMonday.day - (weeks - 1) * 7,
        );
        final columns = <List<_HeatDay?>>[];
        var maxCount = 1;
        for (var w = 0; w < weeks; w++) {
          final monday = DateTime(start.year, start.month, start.day + w * 7);
          final column = List<_HeatDay?>.filled(7, null);
          for (var row = 0; row < 7; row++) {
            final day = DateTime(monday.year, monday.month, monday.day + row);
            // 今天之后的日子（本周还没到的几天）、数据没覆盖到的日子，都空着
            // 不画：画成灰格会被读成「那天没写日志」，那是另一回事。
            if (day.isAfter(today) || day.isBefore(first)) continue;
            final count = byDate[day] ?? 0;
            column[row] = _HeatDay(day, count);
            if (count > maxCount) maxCount = count;
          }
          columns.add(column);
        }

        final step = cell + _gap;
        final wallWidth = _gutter + weeks * step;
        final labels = _monthLabels(start, weeks, step, wallWidth);

        return Column(
          key: const ValueKey<String>('heatmap'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(theme, scheme, weeks),
            const SizedBox(height: 8),
            SizedBox(
              width: wallWidth,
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
                for (final column in columns)
                  Column(
                    children: [
                      for (final day in column)
                        _cell(theme, day, maxCount, cell),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _legend(theme, scheme, cell),
          ],
        );
      },
    );
  }

  /// 标题行。「近 N 周」与墙身列数同源，不会出现「说 20 周、画 12 列」
  /// 这种对不上的情况；没有数据时只说口径。
  Widget _title(ThemeData theme, ColorScheme scheme, int? weeks) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('活跃度', style: theme.textTheme.titleSmall),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            weeks == null ? '按日志条数量' : '按日志条数量 · 近 $weeks 周',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
          ),
        ),
      ],
    );
  }

  /// 图例：少 → 多。方块跟着格子大小走，看着才是同一套东西。
  Widget _legend(ThemeData theme, ColorScheme scheme, double size) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '少',
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
        ),
        for (final color in [scheme.surfaceContainerHighest, ..._greens])
          Container(
            width: size,
            height: size,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        Text(
          '多',
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
        ),
      ],
    );
  }

  /// 这么宽的地方摆得下几周：格子越宽摆得越少，故先按最小格子算，再以数据
  /// 覆盖的周数封顶。
  static int _fittedWeeks(double avail, double cell, int weeksByData) {
    var weeks = ((avail - _gutter) / (cell + _gap)).floor();
    if (weeks < 1) weeks = 1;
    if (weeks > weeksByData) weeks = weeksByData;
    return weeks;
  }

  /// 月份刻度：落在「这一列里有某月 1 号」的列上，且至少隔四列才落一个，
  /// 否则会挤成一团；贴到右缘放不下的那个也不落。
  ///
  /// 只剩一个刻度时索性全不画 —— 孤零零挂在那儿，反倒像别的月份出了错；
  /// 范围在标题那句「近 N 周」里说了。
  static List<MapEntry<int, int>> _monthLabels(
    DateTime start,
    int weeks,
    double step,
    double wallWidth,
  ) {
    final labels = <MapEntry<int, int>>[];
    var lastLabeled = -4;
    for (var w = 0; w < weeks; w++) {
      final monday = DateTime(start.year, start.month, start.day + w * 7);
      final month = _monthStartingAt(monday);
      if (month == null || w - lastLabeled < 4) continue;
      if (_gutter + w * step + _labelRoom > wallWidth) continue;
      lastLabeled = w;
      labels.add(MapEntry(w, month));
    }
    return labels.length < 2 ? const <MapEntry<int, int>>[] : labels;
  }

  /// 这一列（周一到周日）里若出现某月 1 号，返回那个月；没有则 null。
  static int? _monthStartingAt(DateTime monday) {
    for (var row = 0; row < 7; row++) {
      final day = DateTime(monday.year, monday.month, monday.day + row);
      if (day.day == 1) return day.month;
    }
    return null;
  }

  static Map<DateTime, int> _byDate(List<HeatCell> cells) {
    final byDate = <DateTime, int>{};
    for (final cell in cells) {
      final date = DateTime.tryParse(cell.date ?? '');
      if (date == null) continue;
      byDate[DateTime(date.year, date.month, date.day)] = cell.count ?? 0;
    }
    return byDate;
  }

  /// 今天零点。墙的右端止于今天，取真实当天。
  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// 含 [date] 的那一周的周一。
  static DateTime _mondayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday - 1));

  /// 差几天。一律走 UTC 构造：本地时区若逢夏令时切换，[DateTime.difference]
  /// 会差出几小时，[Duration.inDays] 一截断就少一天。
  static int _daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  Widget _cell(ThemeData theme, _HeatDay? day, int maxCount, double size) {
    if (day == null) {
      // 空位（数据没覆盖、或本周还没到）不画格子，免得看着像「那天没有
      // 日志」；但宽高要占满一格，否则这一列会被撑得比别列窄。
      return SizedBox(width: size + _gap, height: size + _gap);
    }
    return Tooltip(
      message: '${_dateKey(day.date)}：${day.count} 条',
      child: Container(
        width: size,
        height: size,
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
