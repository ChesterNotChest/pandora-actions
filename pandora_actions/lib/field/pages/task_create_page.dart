import 'dart:convert';

import 'package:chopper/chopper.dart';
import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session.dart';
import '../../core/session/session_scope.dart';

/// 新建任务。入口在日志页任务面右上角那颗 ＋（草图上画在「任务」那一面的
/// 顶部右侧）。
///
/// 表单字段与规格 `task-management` 的「任务的可见属性」逐条对应：
///
/// | 规格里的属性 | 表单里 |
/// |---|---|
/// | 名称 | 「任务名」，必填 |
/// | 详情 | 「详情」 |
/// | 紧急程度 | 「紧急程度」，取值集合来自 `/api/meta/task-priorities` |
/// | 关联人 | 「指定关联人」，多对多，可多选 |
/// | 截止时间 | 「截止时间」 |
/// | （起止时间那条还要开始时间）| 「开始时间」 |
/// | **进度** | **不在表单里** —— 它不是存储列，由挂在这项任务下的日志条解析评估 |
/// | **来源** | **不在表单里** —— 它是相对当前用户的判定，由服务端按创建者算 |
///
/// 三处取舍写在这里，免得后来人以为是漏了：
///
/// - **候选关联人原样用服务端给的**（`/api/users`）。谁能被指派由服务端定，
///   本页不按职位、不按上下级、也不把「我自己」滤掉 —— 客户端再判一次就是
///   第二套口径，与「来源是服务端的判定」是同一条道理。服务端拒绝时照原话
///   摆出来（见 [_save]）。
/// - **两种取值集合（优先级、人员）都取不到时不摆表单**，只摆服务端那句话
///   与一颗重试。这不叫兜底失败：优先级是必填项，没有取值集合就填不出一个
///   合法的请求；而人员名单若缺，界面会看着像「一个可选的人都没有」——
///   那是比报错更坏的一种谎。
/// - **本地校验只挡明显填错的**（空任务名、截止早于开始）。语义上的判定一律
///   留给服务端：客户端不抢在服务端前面宣布这件事行不行。
class FieldTaskCreatePage extends StatefulWidget {
  const FieldTaskCreatePage({super.key});

  @override
  State<FieldTaskCreatePage> createState() => _FieldTaskCreatePageState();
}

class _FieldTaskCreatePageState extends State<FieldTaskCreatePage> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _detail = TextEditingController();

  /// 优先级取值集合与候选关联人。两份都从服务端取 —— 客户端不写死「高 / 低」，
  /// 服务端改字面量时这里跟着变。
  List<String> _priorities = const [];
  List<UserSummary> _users = const [];

  bool _loading = true;

  /// 取值集合取不到时的那句话（服务端原话）。非空即整页停在错误态。
  String? _loadError;

  String _priority = '';
  final Set<int> _assigneeIds = <int>{};
  DateTime? _startTime;
  DateTime? _endTime;

  bool _busy = false;

  /// 提交失败时的那句话（服务端原话），或本地校验挡下来的那一句。
  String? _error;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首帧才取得到 SessionScope（initState 阶段 InheritedWidget 还没挂上）。
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _loadError = null;
    });

    // 两份取值集合互不依赖，一起发出去，等两边都回来再定这一页的样子。
    final prioritiesRes = _dispatch(session, session.api.apiMetaTaskPrioritiesGet);
    final usersRes = _dispatch(session, session.api.apiUsersGet);
    final priorities = await prioritiesRes;
    final users = await usersRes;
    if (!mounted) return;

    setState(() {
      _loading = false;
      // 会话已交回登录页，这一页不必再摆出任何东西。
      if (priorities == null || users == null) return;

      final prioritiesOk = priorities.body?.success == true;
      final usersOk = users.body?.success == true;

      if (prioritiesOk) {
        _priorities = priorities.body?.data ?? const [];
        // 默认取集合里最后一档（meta 接口按枚举声明次序给出，「低」在后）。
        // 写死字符串会把枚举字面量抄第二遍。
        if (_priority.isEmpty) {
          _priority = _priorities.isEmpty ? '' : _priorities.last;
        }
      }
      if (usersOk) _users = users.body?.data ?? const [];

      // 两个都没取到时只报前一个：一句话总比两句挤在一起清楚。
      if (!prioritiesOk) {
        _loadError = _failureOf(priorities, priorities.body?.error);
      } else if (!usersOk) {
        _loadError = _failureOf(users, users.body?.error);
      }
    });
  }

  /// 日期 + 时刻两步取一个时间点。
  ///
  /// 不用「只取日期再补一个零点或当日末尾」那种凑法：那等于替用户把一个没
  /// 说出口的取整规则定下来，截止时间尤其经不起这个 —— 补零点会让当天一
  /// 开始就算逾期。多一次点击换语义准确。不要时刻的直接点「确定」走默认值。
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
    final scheme = Theme.of(context).colorScheme;
    final picked = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      // 渐隐要融进所在那一层底色，故底色由这里给定而不是各写各的猜测。
      backgroundColor: scheme.surface,
      builder: (_) => _MemberPickerSheet(
        candidates: _users,
        selected: _assigneeIds,
        fadeColor: scheme.surface,
      ),
    );
    // null 表示「这次什么都不做」（收起弹层），空集合表示「一个都不留」——
    // 两者不同，故不能拿 isEmpty 一并处理。
    if (picked == null || !mounted) return;
    setState(() {
      _assigneeIds
        ..clear()
        ..addAll(picked);
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '任务名不能为空');
      return;
    }
    if (_priority.isEmpty) {
      setState(() => _error = '请选择紧急程度');
      return;
    }
    final start = _startTime;
    final end = _endTime;
    if (start != null && end != null && end.isBefore(start)) {
      setState(() => _error = '截止时间早于开始时间');
      return;
    }

    final session = SessionScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });

    final res = await _dispatch(
      session,
      () => session.api.apiTasksPost(
        body: CreateTaskRequest(
          name: name,
          priority: _priority,
          detail: _detail.text.trim().isEmpty ? null : _detail.text.trim(),
          assigneeIds: _assigneeIds.toList(growable: false),
          startTime: start,
          endTime: end,
        ),
      ),
    );
    if (!mounted) return;

    if (res == null) {
      setState(() => _busy = false);
      return;
    }
    if (res.body?.success != true) {
      // 服务端拒绝（权限、参数、下游故障都算）时照原话上屏：不本地兜底，
      // 也不假装存下来了。填好的字留在框里，照着那句话改了重试。
      setState(() {
        _busy = false;
        _error = _failureOf(res, res.body?.error);
      });
      return;
    }
    // 存下来了：退回任务面，由那一面重新取一次列表。
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('新建任务')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final loadError = _loadError;
    if (loadError != null) {
      return _LoadErrorView(message: loadError, onRetry: _load);
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final assigneeNames = <String>[
      for (final user in _users)
        if (user.id != null && _assigneeIds.contains(user.id)) user.name ?? '',
    ].where((name) => name.isNotEmpty).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          '公司成员都能创建任务。关联人可多选 —— 上级派发给下级不需要下级确认，'
          '这一点由服务端判定。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          enabled: !_busy,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '任务名',
            hintText: '这条任务叫什么',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _detail,
          enabled: !_busy,
          minLines: 3,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: '详情',
            hintText: '要做什么、做到什么程度',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _priority.isEmpty ? null : _priority,
          decoration: const InputDecoration(
            labelText: '紧急程度',
            border: OutlineInputBorder(),
          ),
          items: [
            for (final priority in _priorities)
              DropdownMenuItem<String>(value: priority, child: Text(priority)),
          ],
          // value 不在 items 里时下拉框会直接断言失败，故 _priority 落空时
          // 上面传的是 null（框里显示提示语，不假装选中了哪一档）。
          onChanged: (value) {
            if (_busy) return;
            setState(() => _priority = value ?? _priority);
          },
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _busy ? null : _pickAssignees,
          icon: const Icon(Icons.group_add_outlined, size: 18),
          label: Text(
            _assigneeIds.isEmpty ? '指定关联人' : '关联人 ${_assigneeIds.length} 人',
          ),
        ),
        if (assigneeNames.isNotEmpty) ...[
          const SizedBox(height: 6),
          // 一行摆不下就按住横向拖。与主页的任务名、日志页的引用任务是同一套
          // 手势与同一套提示（见 openspec/specs/design-language）。
          _DragText(
            text: assigneeNames.join('、'),
            style: theme.textTheme.bodySmall,
            fadeColor: scheme.surface,
          ),
        ],
        const SizedBox(height: 16),
        _timeField(
          label: '开始时间',
          value: _startTime,
          onPick: () async {
            final picked = await _pick(_startTime);
            if (picked != null && mounted) setState(() => _startTime = picked);
          },
          onClear: () => setState(() => _startTime = null),
        ),
        const SizedBox(height: 12),
        _timeField(
          label: '截止时间',
          value: _endTime,
          onPick: () async {
            final picked = await _pick(_endTime);
            if (picked != null && mounted) setState(() => _endTime = picked);
          },
          onClear: () => setState(() => _endTime = null),
        ),
        const SizedBox(height: 12),
        Text(
          '进度不进表单：它由挂在这项任务下的日志条解析评估，日志写进去才有。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          '来源也不进表单：它由服务端按创建者判定，同一条任务对不同人可不同。',
          style: theme.textTheme.bodySmall,
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Card(
            color: scheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ),
        ],
        if (_busy) ...[
          const SizedBox(height: 16),
          Text('创建中……', style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('保存'),
        ),
      ],
    );
  }

  /// 一格「时间」。日期与时刻各由系统选择器取（见 [_pick]）。
  ///
  /// 没用 `DateTime` 的文本框而用只读的 `InputDecorator` + 两个小方块：
  /// 手打时间戳在手机上既慢又容易错，而两个方块各有一个明确的名字 ——
  /// 清除只在真有值时才摆出来（没有值可清时不摆一颗点了没反应的按钮）。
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
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              value == null ? '未设置' : _stamp(value),
              style: TextStyle(
                color: value == null ? scheme.outline : null,
              ),
            ),
          ),
          if (value != null)
            InkWell(
              onTap: _busy ? null : onClear,
              child: Icon(Icons.close, size: 18, color: scheme.outline),
            ),
          const SizedBox(width: 8),
          InkWell(
            onTap: _busy ? null : onPick,
            child: Icon(Icons.event, size: 20, color: scheme.primary),
          ),
        ],
      ),
    );
  }
}

// ── 挑关联人 ────────────────────────────────────────────────────

/// 从服务端给的候选人里挑若干个。返回选中的 id 集合。
///
/// 与任务管理端那颗「指定关联人」是同一件事（多对多），只是那一端是桌面
/// 弹窗、这一端是手机上的底部弹层 —— 与同一页里挑引用任务的那个弹层同一
/// 形态。候选人一个都不筛：谁能被指派由服务端定。
class _MemberPickerSheet extends StatefulWidget {
  const _MemberPickerSheet({
    required this.candidates,
    required this.selected,
    required this.fadeColor,
  });

  final List<UserSummary> candidates;

  /// 打开时已经选中的那些。
  final Set<int> selected;

  /// 渐隐要融进的那一层底色。
  final Color fadeColor;

  @override
  State<_MemberPickerSheet> createState() => _MemberPickerSheetState();
}

class _MemberPickerSheetState extends State<_MemberPickerSheet> {
  late final Set<int> _picked = <int>{...widget.selected};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.6,
      child: Column(
        children: [
          ListTile(
            title: const Text('关联人（多对多）'),
            subtitle: Text(
              '已选 ${_picked.length} 人 / 共 ${widget.candidates.length} 人',
            ),
            trailing: TextButton(
              onPressed: () => Navigator.of(context).pop(_picked),
              child: const Text('完成'),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: widget.candidates.isEmpty
                ? const Center(child: _Hint('没有可选的人员。'))
                : ListView.builder(
                    itemCount: widget.candidates.length,
                    itemBuilder: (context, index) {
                      final user = widget.candidates[index];
                      final id = user.id;
                      if (id == null) return const SizedBox.shrink();
                      return CheckboxListTile(
                        value: _picked.contains(id),
                        title: _DragText(
                          text: user.name ?? '未命名',
                          style: theme.textTheme.bodyLarge,
                          fadeColor: widget.fadeColor,
                        ),
                        subtitle: _DragText(
                          text: _subtitleOf(user),
                          style: theme.textTheme.bodySmall,
                          fadeColor: widget.fadeColor,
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
    );
  }

  /// 一行小字：职位与部门。都没有就写「—」，不留空白 —— 那与「取不到」
  /// 看起来一样。
  String _subtitleOf(UserSummary user) {
    final departments = <String>[
      for (final department in user.departments ?? const <NamedRef>[])
        if ((department.name ?? '').isNotEmpty) department.name!,
    ];
    final parts = <String>[
      if ((user.position ?? '').isNotEmpty) user.position!,
      if (departments.isNotEmpty) departments.join('、'),
    ];
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}

// ── 共用的小件 ──────────────────────────────────────────────────

/// 一行放不下的文本：保持单行，**按住左右拖**看全部。
///
/// 与员工端主页的任务名（home_page.dart 的 `_TaskName`）是同一套：单行不换行、
/// 钳住回弹、还有内容时右缘渐隐。design-language 要求「同一种内容放不下的
/// 情形在各页面用同一种手势与同一套视觉提示」，故这里是照着那一份写的第二
/// 份，而不是另发明一种（比如打省略号 —— 那正是那条要求禁掉的）。
///
/// 渐隐只在**真的还有内容**时出现（拖到底就消失）：常挂的提示会把末尾几个
/// 字永远盖住，恰好破坏本条要保障的东西。而「还有内容」按拖动位置的剩余量
/// 算，不按颜色 —— 提示不靠颜色单独表意。
class _DragText extends StatefulWidget {
  const _DragText({
    required this.text,
    required this.style,
    required this.fadeColor,
  });

  final String text;
  final TextStyle? style;

  /// 渐隐要融进的那一层底色 —— 它盖在文字上，颜色必须与文字背后的底色一致。
  final Color fadeColor;

  @override
  State<_DragText> createState() => _DragTextState();
}

class _DragTextState extends State<_DragText> {
  final ScrollController _controller = ScrollController();
  bool _more = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sync);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _sync() {
    final more = _hasMore();
    if (more != _more && mounted) setState(() => _more = more);
  }

  bool _hasMore() {
    if (!_controller.hasClients) return false;
    final position = _controller.position;
    return position.maxScrollExtent - position.pixels > 0.5;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
    return SizedBox(
      // 撑满整行：渐隐要贴在这一行的右边缘，而不是文字自己的右边缘。
      width: double.infinity,
      child: Stack(
        children: [
          SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            child: Text(
              widget.text,
              maxLines: 1,
              softWrap: false,
              style: widget.style,
            ),
          ),
          if (_more)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  width: 20,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        widget.fadeColor.withValues(alpha: 0),
                        widget.fadeColor,
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 一句说明性的小字。空态与解释都走它，免得每处各写一套样式。
class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
    );
  }
}

/// 取值集合取不到时的样子。给服务端那句话和一个「重试」，不给一张空表单。
class _LoadErrorView extends StatelessWidget {
  const _LoadErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: scheme.outline),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}

// ── 接口与格式的小工具 ──────────────────────────────────────────

/// 发一次请求，并把「没法继续」的两种结局统一收口。
///
/// ⚠️ 这是**第三份**同名实现 —— 另两份在 lib/field/pages/journal_page.dart 与
/// lib/field/pages/ai_page.dart，journal_page 那份的注释写着「若第三处也要用，
/// 就该提到 core 里去了」。这一处没有顺手做那次收口：那要同时改那两页，而它们
/// 不在本次改动范围内（各自刚改过两轮）。留成一模一样的第三份，至少不制造第二
/// 种口径；真要收口时三处一起换，别只换一处。
///
/// 契约客户端对非 2xx **不抛异常** —— 错误照样是一份 ApiResponse 响应体，
/// 故业务错误由调用方读 `res.body?.error`。抛出来的只有链路层失败。
/// 判成功一律看服务端给的 `body.success`，不拿 HTTP 状态码当判据。
///
/// 返回 null 表示会话已经交回登录页：令牌失效（401）与链路失败都走这一步。
Future<Response<T>?> _dispatch<T>(
  Session session,
  Future<Response<T>> Function() send,
) async {
  try {
    final res = await send();
    if (res.statusCode == 401) {
      await session.handleUnauthorized();
      return null;
    }
    return res;
  } catch (_) {
    await session.handleUnauthorized();
    return null;
  }
}

/// 从失败的那次响应里取一句给用户看的话。
///
/// ⚠️ 失败体的位置与直觉不同：**非 2xx 时 `body` 是 null**，响应体在
/// `res.error` 里（chopper 的约定），而本工程的契约客户端没有配
/// `errorConverter`，所以 `error` 里是没解析过的响应体原文 —— 不自己解一次，
/// 用户看到的就是「服务端返回 502」，而不是服务端真正想说的那句。
String _failureOf(Response<dynamic> res, ApiError? apiError) {
  final message = apiError?.message;
  if (message != null && message.isNotEmpty) return message;
  final fromError = _messageIn(res.error);
  if (fromError != null && fromError.isNotEmpty) return fromError;
  return '服务端返回 ${res.statusCode}';
}

/// 从 chopper 的 `error` 里掏出一句话。它可能是已解析的 [ApiError]、Map，
/// 也可能是原文串（本工程就是这一种）。
String? _messageIn(Object? error) {
  if (error == null) return null;
  if (error is ApiError) return error.message;
  if (error is Map) {
    final nested = error['error'];
    if (nested is Map && nested['message'] is String) {
      return nested['message'] as String;
    }
    return error['message'] is String ? error['message'] as String : null;
  }
  if (error is String) {
    final text = error.trim();
    if (text.isEmpty) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      // 不是 JSON（网关的错误页之类）—— 原文比「服务端返回 502」有用。
      return text;
    }
    return _messageIn(decoded);
  }
  return null;
}

/// 日期 + 时刻。契约里的时间戳带时区，显示按本地时间。
String _stamp(DateTime at) =>
    '${at.year}-${_two(at.month)}-${_two(at.day)} '
    '${_two(at.hour)}:${_two(at.minute)}';

String _two(int value) => value < 10 ? '0$value' : '$value';
