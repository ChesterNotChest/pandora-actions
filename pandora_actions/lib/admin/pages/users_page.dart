import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';
import '../widgets/api_result.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/job_title_select.dart';
import '../widgets/page_scaffold.dart';

/// 人员管理 —— 列表形式，覆盖录入、变更、离职与复职。
///
/// 见 openspec/specs/personnel-management：
///
/// - 「人员管理以列表形式呈现」 —— 故用表格而不是卡片墙
/// - 「完整的人员生命周期」 —— 录入（新增）、变更（编辑）、离职（停用）、
///   复职（启用）四个动作都在这里，不是只有一个添加按钮
/// - 「离职以 DISABLED 表达，不从存储中移除」 —— 离职走 `apiUsersIdDelete`，
///   服务端把它落成逻辑删除；已离职的人仍在列表里（勾「含离职」可见），
///   其「复职」也才有对象
/// - 「职称只由管理员逐人编辑，以下拉框形式提供选择」 —— 职称下拉框就地长在
///   每一行里（见 [JobTitleSelect]）
///
/// 增删与职称编辑都**仅限管理员**，这是规格单列的要求，服务端在
/// `UserService.requireAdmin` 与 `update` 里执行。客户端只按它决定摆不摆按钮 ——
/// 判定者是服务端，这里不是第二道关。
class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  List<UserSummary> _users = const [];
  List<Labeled> _positions = const [];
  List<JobTitleItem> _jobTitles = const [];
  List<DepartmentView> _departments = const [];
  List<TeamView> _teams = const [];

  bool _loading = true;
  String? _error;
  bool _started = false;

  /// 是否连同已离职者一并列出。默认只列在职 —— 日常看的是花名册，不是档案。
  bool _includeDisabled = false;

  String _keyword = '';
  String _positionFilter = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首屏取数不能放在 initState：SessionScope.of 是一次依赖登记
    // （dependOnInheritedWidgetOfExactType），在 initState 里查会直接抛错。
    // 放在这里并用 _started 挡住后续重复触发 —— 会话变化也会走到这里。
    if (_started) return;
    _started = true;
    // 再推迟到本帧结束：didChangeDependencies 处在构建期，此刻发起只会让
    // 加载态和数据在同一帧里打架。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  bool get _isAdmin =>
      SessionScope.of(context).user?.position == '管理员';

  int? get _myId => SessionScope.of(context).user?.id;

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // 取值集合与组织归属一次取齐：新增/变更的弹窗里要拿它们当下拉与选项。
      final results = await Future.wait([
        session.api.apiUsersGet(includeDisabled: _includeDisabled),
        session.api.apiMetaPositionsGet(),
        session.api.apiMetaJobTitlesGet(),
        session.api.apiOrgDepartmentsGet(),
        session.api.apiOrgTeamsGet(),
      ]);
      if (!mounted) return;
      if (results.any((res) => res.statusCode == 401)) {
        await session.handleUnauthorized();
        return;
      }

      final users = results[0];
      if (!users.ok) {
        setState(() {
          _loading = false;
          _error = users.failure;
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = null;
        _users = users.data<List<UserSummary>>() ?? const [];
        // 取值集合取不到不阻断列表 —— 列表本身仍然可看，只是某些下拉会空着。
        _positions = results[1].ok ? (results[1].data<List<Labeled>>() ?? const []) : const [];
        _jobTitles = results[2].ok
            ? (results[2].data<List<JobTitleItem>>() ?? const [])
            : const [];
        _departments = results[3].ok
            ? (results[3].data<List<DepartmentView>>() ?? const [])
            : const [];
        _teams =
            results[4].ok ? (results[4].data<List<TeamView>>() ?? const []) : const [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  /// 写操作之后刷新列表。
  ///
  /// 不置 loading，也不清 _error —— 页面已经在展示内容，此时整屏转圈是倒退。
  /// 重新拉列表而不是就地改内存里的那一条：归属（部门、团队）也是刚改过的东西，
  /// 而列表项里的归属是服务端拼出来的。
  Future<void> _reload() async {
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiUsersGet(includeDisabled: _includeDisabled);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      setState(() => _users = res.data<List<UserSummary>>() ?? const []);
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  /// 逐人改职称。
  ///
  /// 只送 jobTitle 一个字段 —— `UpdateUserRequest` 里 null 表示不改动，故这条
  /// 请求不会顺手动到别人的姓名或归属。
  Future<void> _setJobTitle(UserSummary user, String jobTitle) async {
    final id = user.id;
    if (id == null) return;
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiUsersIdPut(
        id: id,
        body: UpdateUserRequest(jobTitle: jobTitle),
      );
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(
        context,
        '${user.name ?? '该人员'}的职称已改为'
        '${jobTitle.isEmpty ? '未设置' : jobTitle}',
      );
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  /// 离职。落在服务端是一次逻辑删除 —— 记录被置 DISABLED 并保留。
  Future<void> _disable(UserSummary user) async {
    final id = user.id;
    if (id == null) return;
    final ok = await confirmAction(
      context,
      title: '办理离职',
      message: '${user.name ?? '该人员'}将被标记为已离职（DISABLED），'
          '记录保留、可随时复职。',
      confirmText: '确认离职',
    );
    if (!ok || !mounted) return;

    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiUsersIdDelete(id: id);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, '已办理离职：${user.name ?? id}');
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  /// 复职。
  Future<void> _enable(UserSummary user) async {
    final id = user.id;
    if (id == null) return;
    final session = SessionScope.of(context);
    try {
      final res = await session.api.apiUsersIdEnablePost(id: id);
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return;
      }
      showNotice(context, '已复职：${user.name ?? id}');
      await _reload();
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  Future<void> _openForm({UserSummary? user}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _UserFormDialog(
        user: user,
        isSelf: user?.id != null && user!.id == _myId,
        positions: _positions,
        jobTitles: _jobTitles,
        departments: _departments,
        teams: _teams,
      ),
    );
    if (saved != true || !mounted) return;
    showNotice(context, user == null ? '已录入人员' : '已保存变更');
    await _reload();
  }

  /// 本页的可见行。
  ///
  /// 搜索与筛选落在客户端：列表接口没有查询参数，且一次能拿到全量。
  /// 之所以必须有 —— 浏览器原生 Ctrl+F 对 Flutter Web 无效，页面文字不在
  /// DOM 里，不给搜索就等于没有搜索。见 README 的「已知约束」。
  List<UserSummary> get _visible {
    final keyword = _keyword.trim().toLowerCase();
    return _users.where((user) {
      if (_positionFilter.isNotEmpty && user.position != _positionFilter) {
        return false;
      }
      if (keyword.isEmpty) return true;
      final departments =
          (user.departments ?? []).map((d) => d.name ?? '').join(' ');
      final teams = (user.teams ?? []).map((t) => t.name ?? '').join(' ');
      final haystack = [
        user.name ?? '',
        user.username ?? '',
        user.position ?? '',
        user.jobTitle ?? '',
        departments,
        teams,
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final filtered = _keyword.trim().isNotEmpty || _positionFilter.isNotEmpty;

    return AdminPageScaffold(
      title: '人员管理',
      description: '录入、变更、离职与复职。离职以 DISABLED 表达，记录不删除。',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('刷新'),
        ),
        if (_isAdmin)
          FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.person_add_alt, size: 18),
            label: const Text('录入人员'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _toolbar(context),
          const SizedBox(height: 12),
          Expanded(
            child: AsyncView(
              loading: _loading,
              error: _error,
              isEmpty: visible.isEmpty,
              onRetry: _load,
              emptyIcon: Icons.badge_outlined,
              emptyText: filtered ? '没有匹配的人员' : '还没有录入任何人员',
              emptyHint: filtered
                  ? '换个关键词，或把「职位名」筛选还原为全部。'
                  : '录下第一个人之后，组织架构那边才有可任命的负责人。',
              child: _table(context, visible),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search, size: 20),
              hintText: '按姓名、登录名、职位、职称或归属筛选',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) => setState(() => _keyword = value),
          ),
        ),
        SizedBox(
          width: 160,
          child: DropdownButtonFormField<String>(
            initialValue: _positionFilter,
            decoration: const InputDecoration(
              labelText: '职位名',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String>(value: '', child: Text('全部')),
              for (final position in _positions)
                if (position.label != null)
                  DropdownMenuItem<String>(
                    value: position.label,
                    child: Text(position.label!),
                  ),
            ],
            onChanged: (value) =>
                setState(() => _positionFilter = value ?? ''),
          ),
        ),
        // 离职者默认不出现：日常看的是花名册。但「离职不删除记录」要能被看见，
        // 故给一个开关把它调出来。
        FilterChip(
          label: const Text('含离职'),
          selected: _includeDisabled,
          onSelected: (selected) {
            setState(() => _includeDisabled = selected);
            _load();
          },
        ),
        Text(
          '共 ${_users.length} 人，当前显示 ${_visible.length} 人',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
      ],
    );
  }

  Widget _table(BuildContext context, List<UserSummary> users) {
    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          showCheckboxColumn: false,
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('姓名')),
            DataColumn(label: Text('登录名')),
            DataColumn(label: Text('职位名')),
            DataColumn(label: Text('职称')),
            DataColumn(label: Text('年龄')),
            DataColumn(label: Text('MBTI')),
            DataColumn(label: Text('部门')),
            DataColumn(label: Text('团队')),
            DataColumn(label: Text('状态')),
            DataColumn(label: Text('操作')),
          ],
          rows: [
            for (final user in users) _row(context, user),
          ],
        ),
      ),
    );
  }

  DataRow _row(BuildContext context, UserSummary user) {
    final scheme = Theme.of(context).colorScheme;
    final id = user.id;
    final left = user.recordStatus == 'DISABLED';

    // 职称下拉框：规格把「逐人编辑」的入口定在这里。本人的那一格不放下拉框 ——
    // 服务端对「改自己」走的是另一条分支，职位名与职称都不在可改字段内，
    // 摆一个必然不生效的下拉框只会让人以为改成功了。
    final canEditJobTitle = _isAdmin && id != null && id != _myId;

    return DataRow(
      cells: [
        DataCell(
          Text(
            user.name ?? '未命名',
            style: TextStyle(
              color: left ? scheme.outline : null,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        DataCell(Text(user.username ?? '')),
        DataCell(Text(user.position ?? '')),
        DataCell(
          canEditJobTitle
              ? JobTitleSelect(
                  items: _jobTitles,
                  value: user.jobTitle ?? kNoJobTitle,
                  onChanged: (value) => _setJobTitle(user, value),
                )
              : Text(
                  (user.jobTitle == null || user.jobTitle!.isEmpty)
                      ? '未设置'
                      : user.jobTitle!,
                  style: TextStyle(
                    color: (user.jobTitle ?? '').isEmpty ? scheme.outline : null,
                  ),
                ),
        ),
        DataCell(Text(user.age?.toString() ?? '-')),
        DataCell(Text(user.mbti ?? '-')),
        DataCell(Text(_names(user.departments))),
        DataCell(Text(_names(user.teams))),
        DataCell(
          left
              ? Chip(
                  label: const Text('已离职', style: TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: scheme.outlineVariant),
                )
              : const Text('在职'),
        ),
        DataCell(
          _isAdmin
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => _openForm(user: user),
                      child: const Text('变更'),
                    ),
                    if (left)
                      TextButton(
                        onPressed: () => _enable(user),
                        child: const Text('复职'),
                      )
                    else if (id == _myId)
                      // 服务端对「停用自己」是明令拒绝的，故本人的那一行不摆按钮，
                      // 免得点下去换来一句必然的报错。判定仍在服务端。
                      Text(
                        '本人账号不可离职',
                        style: TextStyle(fontSize: 12, color: scheme.outline),
                      )
                    else
                      TextButton(
                        onPressed: () => _disable(user),
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.error,
                        ),
                        child: const Text('离职'),
                      ),
                  ],
                )
              : Text(
                  '仅管理员可操作',
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
        ),
      ],
    );
  }

  static String _names(List<NamedRef>? refs) {
    if (refs == null || refs.isEmpty) return '-';
    return refs.map((r) => r.name ?? '').where((n) => n.isNotEmpty).join('、');
  }
}

/// 录入与变更共用的表单。
///
/// 两者的字段集合几乎一样，差别只在两处：新增时登录名与口令必填；变更时口令留空
/// 表示不改 —— 服务端据此避免「编辑资料顺手清空了登录口令」。
///
/// **不含职称**：规格把职称的编辑入口定为人员列表里那个下拉框，且要求
/// 「无其它入口」。新增时要给初值，故这里放一个职称下拉，变更时不放。
class _UserFormDialog extends StatefulWidget {
  const _UserFormDialog({
    required this.user,
    required this.isSelf,
    required this.positions,
    required this.jobTitles,
    required this.departments,
    required this.teams,
  });

  /// null 表示新增。
  final UserSummary? user;

  /// 改的是不是自己。是的话职位名与职称都不在可改范围内。
  final bool isSelf;

  final List<Labeled> positions;
  final List<JobTitleItem> jobTitles;
  final List<DepartmentView> departments;
  final List<TeamView> teams;

  @override
  State<_UserFormDialog> createState() => _UserFormDialogState();
}

class _UserFormDialogState extends State<_UserFormDialog> {
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final TextEditingController _name;
  late final TextEditingController _age;
  late final TextEditingController _mbti;
  late final TextEditingController _avatarUrl;

  late String _position;
  late String _jobTitle;
  late Set<int> _departmentIds;
  late Set<int> _teamIds;

  bool _busy = false;
  String? _error;

  bool get _isCreate => widget.user == null;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    _username = TextEditingController(text: user?.username ?? '');
    _password = TextEditingController();
    _name = TextEditingController(text: user?.name ?? '');
    _age = TextEditingController(text: user?.age?.toString() ?? '');
    _mbti = TextEditingController(text: user?.mbti ?? '');
    _avatarUrl = TextEditingController(text: user?.avatarUrl ?? '');
    // 新增时的默认职位名取集合里的最后一档，即最低的「员工」——
    // 服务端给出的次序是层级升序，故末尾就是最低。
    //
    // 变更时若本人的职位名不在集合里（取值集合没取到，或服务端改了字面量），
    // 退回「未选择」：下拉框的 value 必须在 items 里，落空会直接断言失败。
    final fromUser = user?.position;
    _position = (fromUser != null &&
            widget.positions.any((p) => p.label == fromUser))
        ? fromUser
        : (user != null
            ? ''
            : (widget.positions.isEmpty
                ? ''
                : widget.positions.last.label ?? ''));
    _jobTitle = user?.jobTitle ?? kNoJobTitle;
    _departmentIds = _idsOf(user?.departments);
    _teamIds = _idsOf(user?.teams);
  }

  static Set<int> _idsOf(List<NamedRef>? refs) =>
      (refs ?? []).map((r) => r.id).whereType<int>().toSet();

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _name.dispose();
    _age.dispose();
    _mbti.dispose();
    _avatarUrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;

    final name = _name.text.trim();
    final username = _username.text.trim();
    final password = _password.text;
    final ageText = _age.text.trim();
    final age = ageText.isEmpty ? null : int.tryParse(ageText);

    if (_isCreate && (username.isEmpty || password.isEmpty)) {
      setState(() => _error = '登录名与口令都不能为空');
      return;
    }
    if (_isCreate && _position.isEmpty) {
      // 职位名的取值集合没取到时会走到这里。不送空串：那会让服务端拿到一个
      // 不在枚举里的值。
      setState(() => _error = '职位名取值集合未取到，请先刷新页面');
      return;
    }
    if (name.isEmpty) {
      setState(() => _error = '姓名不能为空');
      return;
    }
    if (ageText.isNotEmpty && age == null) {
      setState(() => _error = '年龄要填数字');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final session = SessionScope.of(context);
    try {
      final res = _isCreate
          ? await session.api.apiUsersPost(
              body: CreateUserRequest(
                username: username,
                password: password,
                name: name,
                age: age,
                position: _position,
                jobTitle: _jobTitle.isEmpty ? null : _jobTitle,
                mbti: _mbti.text.trim().isEmpty ? null : _mbti.text.trim(),
                avatarUrl:
                    _avatarUrl.text.trim().isEmpty ? null : _avatarUrl.text.trim(),
                departmentIds: _departmentIds.toList(),
                teamIds: _teamIds.toList(),
              ),
            )
          : await session.api.apiUsersIdPut(
              id: widget.user!.id!,
              body: UpdateUserRequest(
                // 留空即不改口令。服务端对空串的处理正是这个语义。
                password: password.isEmpty ? null : password,
                name: name,
                age: age,
                // 改自己时服务端不采纳职位名与职称，故这两项不发。
                position: (widget.isSelf || _position.isEmpty) ? null : _position,
                mbti: _mbti.text.trim().isEmpty ? null : _mbti.text.trim(),
                avatarUrl:
                    _avatarUrl.text.trim().isEmpty ? null : _avatarUrl.text.trim(),
                departmentIds: _departmentIds.toList(),
                teamIds: _teamIds.toList(),
              ),
            );
      if (!mounted) return;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return;
      }
      if (!res.ok) {
        setState(() {
          _busy = false;
          _error = res.failure;
        });
        return;
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(_isCreate ? '录入人员' : '变更人员：${widget.user?.name ?? ''}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _username,
                      enabled: _isCreate,
                      decoration: const InputDecoration(
                        labelText: '登录名',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _password,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: _isCreate ? '口令' : '新口令（留空不改）',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: '姓名',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _age,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '年龄',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _mbti,
                      decoration: const InputDecoration(
                        labelText: 'MBTI',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: widget.isSelf
                        ? InputDecorator(
                            decoration: const InputDecoration(
                              labelText: '职位名',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            child: Text(
                              '$_position（本人不可改）',
                              style:
                                  TextStyle(fontSize: 13, color: scheme.outline),
                            ),
                          )
                        : DropdownButtonFormField<String>(
                            initialValue: _position.isEmpty ? null : _position,
                            hint: const Text('未选择'),
                            decoration: const InputDecoration(
                              labelText: '职位名',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              for (final position in widget.positions)
                                if (position.label != null)
                                  DropdownMenuItem<String>(
                                    value: position.label,
                                    child: Text(position.label!),
                                  ),
                            ],
                            onChanged: (value) =>
                                setState(() => _position = value ?? _position),
                          ),
                  ),
                  if (_isCreate) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: '职称',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        child: JobTitleSelect(
                          width: double.infinity,
                          items: widget.jobTitles,
                          value: _jobTitle,
                          onChanged: (value) => setState(() => _jobTitle = value),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _avatarUrl,
                decoration: const InputDecoration(
                  labelText: '头像 URL',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 16),
              _affiliation(
                context,
                label: '部门（可多选，归属为多对多）',
                options: [
                  for (final d in widget.departments)
                    if (d.id != null) (d.id!, d.name ?? '未命名部门'),
                ],
                selected: _departmentIds,
                onToggle: (id, picked) => setState(() {
                  if (picked) {
                    _departmentIds.add(id);
                  } else {
                    _departmentIds.remove(id);
                  }
                }),
              ),
              const SizedBox(height: 12),
              _affiliation(
                context,
                label: '团队（可多选，归属为多对多）',
                options: [
                  for (final t in widget.teams)
                    if (t.id != null) (t.id!, t.name ?? '未命名团队'),
                ],
                selected: _teamIds,
                onToggle: (id, picked) => setState(() {
                  if (picked) {
                    _teamIds.add(id);
                  } else {
                    _teamIds.remove(id);
                  }
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('保存'),
        ),
      ],
    );
  }

  Widget _affiliation(
    BuildContext context, {
    required String label,
    required List<(int, String)> options,
    required Set<int> selected,
    required void Function(int id, bool picked) onToggle,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: scheme.outline)),
        const SizedBox(height: 6),
        if (options.isEmpty)
          Text(
            '还没有可选的目标，先到「组织架构」里建一个。',
            style: TextStyle(fontSize: 12, color: scheme.outline),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final (id, name) in options)
                FilterChip(
                  label: Text(name, style: const TextStyle(fontSize: 13)),
                  selected: selected.contains(id),
                  onSelected: (picked) => onToggle(id, picked),
                ),
            ],
          ),
      ],
    );
  }
}
