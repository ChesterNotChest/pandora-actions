// 带前缀引入：本文件只借 `chopper.Response` 这一个类型来收口写请求的返回，
// 不加前缀会把 chopper 的全部名字摊进来，与生成物里的同形名字相撞的风险不值得冒。
import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/material.dart';

import '../../core/api/generated/openapi.swagger.dart';
import '../../core/session/session_scope.dart';
import '../widgets/api_result.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/user_picker.dart';

/// 组织架构 —— 树形展示，另配部门与团队的增删改与成员管理。
///
/// 见 openspec/specs/personnel-management：
///
/// - 「组织架构以树形结构呈现」 —— 树的形状不由客户端拼，取 `apiOrgTreeGet`；
///   它由服务端按人员、部门与团队三者的关系构造，客户端只负责画
/// - 「树的构成依据人员、部门与团队三者的关系，SHALL NOT 依据部门包含团队」
///   —— 故这里**没有**「部门下挂团队」这一层手工拼装；团队挂在哪，由该团队
///   负责人的所属部门决定（`TeamView.derivedDepartmentId` 是服务端的推导结果）
/// - 「由上级对下级逐级建立」 —— 创立部门并任命负责人、部门负责人建团队并任命
///   团队负责人、团队负责人把人员加入本团队
/// - 「建立与任命只在本级范围内」 —— 各动作各自判范围，判在服务端
///
/// 页面上哪些按钮摆出来，照着服务端那几个判据（`isTopLevel`、
/// `requireDepartmentEdit`、`canManageDepartment`、`canManageTeam`）来，
/// 免得摆一个必然被拒的按钮。这只是界面便利：真正的判定在服务端，
/// 这里不做第二道关，也不因为「可能无权」就不发请求。
class AdminOrgPage extends StatefulWidget {
  const AdminOrgPage({super.key});

  @override
  State<AdminOrgPage> createState() => _AdminOrgPageState();
}

class _AdminOrgPageState extends State<AdminOrgPage> {
  OrgNode? _tree;
  List<DepartmentView> _departments = const [];
  List<TeamView> _teams = const [];
  List<UserSummary> _users = const [];

  bool _loading = true;
  String? _error;
  bool _started = false;

  /// 树的关键词。只筛展示，不改变树的形状 —— 命中节点的祖先一并保留。
  String _keyword = '';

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

  String get _position => SessionScope.of(context).user?.position ?? '';

  int? get _myId => SessionScope.of(context).user?.id;

  /// 与 `OrgAdminService.isTopLevel` 同义。
  bool get _isTopLevel => _position == '管理员' || _position == '创始人';

  /// 与 `OrgAdminService.canManageTeam` / `canManageDepartment` 同义。
  bool _leads(int? leaderId) => _isTopLevel || (leaderId != null && leaderId == _myId);

  /// 与 `OrgAdminService.requireDepartmentEdit` 同义 —— 比成员管理多一道职位限制：
  /// 部门老总改本部门走矩阵的 dept:edit，其余职位不行。
  bool _canEditDepartment(DepartmentView dept) =>
      _isTopLevel || (_position == '部门老总' && _leads(dept.leaderId));

  Future<void> _load() async {
    final session = SessionScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        session.api.apiOrgTreeGet(),
        session.api.apiOrgDepartmentsGet(),
        session.api.apiOrgTeamsGet(),
        // 任命负责人与挑成员都要有人可选。已离职者不进候选人名单。
        session.api.apiUsersGet(),
      ]);
      if (!mounted) return;
      if (results.any((res) => res.statusCode == 401)) {
        await session.handleUnauthorized();
        return;
      }
      final tree = results[0];
      if (!tree.ok) {
        setState(() {
          _loading = false;
          _error = tree.failure;
        });
        return;
      }
      setState(() {
        _loading = false;
        _error = null;
        _tree = tree.data<OrgNode>();
        _departments = results[1].ok
            ? (results[1].data<List<DepartmentView>>() ?? const [])
            : const [];
        _teams =
            results[2].ok ? (results[2].data<List<TeamView>>() ?? const []) : const [];
        _users =
            results[3].ok ? (results[3].data<List<UserSummary>>() ?? const []) : const [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法连接服务端：$e';
      });
    }
  }

  /// 写操作之后整页重取。
  ///
  /// 树与两张平表都要重取：一次任命会同时改到树的挂法和团队推导出的部门，
  /// 只刷其中一处会留下自相矛盾的两个视图。
  Future<void> _reload() async {
    final session = SessionScope.of(context);
    try {
      final results = await Future.wait([
        session.api.apiOrgTreeGet(),
        session.api.apiOrgDepartmentsGet(),
        session.api.apiOrgTeamsGet(),
        session.api.apiUsersGet(),
      ]);
      if (!mounted) return;
      if (results.any((res) => res.statusCode == 401)) {
        await session.handleUnauthorized();
        return;
      }
      if (!results[0].ok) {
        showNotice(context, results[0].failure, isError: true);
        return;
      }
      setState(() {
        _tree = results[0].data<OrgNode>();
        _departments = results[1].ok
            ? (results[1].data<List<DepartmentView>>() ?? const [])
            : _departments;
        _teams =
            results[2].ok ? (results[2].data<List<TeamView>>() ?? const []) : _teams;
        _users = results[3].ok
            ? (results[3].data<List<UserSummary>>() ?? const [])
            : _users;
      });
    } catch (e) {
      if (!mounted) return;
      showNotice(context, '无法连接服务端：$e', isError: true);
    }
  }

  /// 统一收口一次写请求的结局：401 交回会话，失败弹服务端的话。
  /// 返回是否成功 —— 成功时调用方接着刷新。
  Future<bool> _submit(Future<chopper.Response<dynamic>> Function() call) async {
    final session = SessionScope.of(context);
    try {
      final res = await call();
      if (!mounted) return false;
      if (res.statusCode == 401) {
        await session.handleUnauthorized();
        return false;
      }
      if (!res.ok) {
        showNotice(context, res.failure, isError: true);
        return false;
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      showNotice(context, '无法连接服务端：$e', isError: true);
      return false;
    }
  }

  // ── 部门 ─────────────────────────────────────────────────────

  Future<void> _saveDepartment({DepartmentView? dept}) async {
    final input = await showDialog<_OrgFormResult>(
      context: context,
      builder: (context) => _OrgFormDialog(
        title: dept == null ? '创立部门' : '变更部门',
        nameLabel: '部门名称',
        initialName: dept?.name ?? '',
        initialLeaderId: dept?.leaderId,
        users: _users,
        // 建部门必须点名负责人 —— 规格的「逐级建立」是从任命开始的，
        // 一个没有负责人的部门在这条链上是断的。
        leaderRequired: dept == null,
        leaderHint: dept == null
            ? '创立部门的同时任命负责人，往下这一级才接得上。'
            : '换人会同时改变这个部门在树上的归属。',
      ),
    );
    if (input == null || !mounted) return;

    final ok = await _submit(
      () => dept?.id == null
          ? SessionScope.of(context)
              .api
              .apiOrgDepartmentsPost(body: SaveDepartmentRequest(
                name: input.name,
                leaderId: input.leaderId,
              ))
          : SessionScope.of(context).api.apiOrgDepartmentsIdPut(
              id: dept!.id,
              body: SaveDepartmentRequest(
                name: input.name,
                leaderId: input.leaderId,
              ),
            ),
    );
    if (!ok || !mounted) return;
    showNotice(context, dept == null ? '已创立部门' : '已保存部门');
    await _reload();
  }

  Future<void> _disableDepartment(DepartmentView dept) async {
    final ok = await confirmAction(
      context,
      title: '删除部门',
      message: '${dept.name ?? '该部门'}将被停用（逻辑删除）。'
          '其下人员不会被离职，团队也不会被删除。',
      confirmText: '确认删除',
    );
    if (!ok || !mounted || dept.id == null) return;
    final done = await _submit(
      () => SessionScope.of(context).api.apiOrgDepartmentsIdDelete(id: dept.id),
    );
    if (!done || !mounted) return;
    showNotice(context, '已删除部门：${dept.name ?? dept.id}');
    await _reload();
  }

  Future<void> _manageDepartmentMembers(DepartmentView dept) async {
    if (dept.id == null) return;
    final current = _refIds(dept.members);
    final picked = await UserPicker.show(
      context,
      candidates: _users,
      selected: current,
      title: '${dept.name ?? '部门'} · 成员',
    );
    if (picked == null || !mounted) return;

    final toAdd = picked.where((id) => !current.contains(id)).toList();
    final toRemove = current.where((id) => !picked.contains(id)).toList();
    if (toAdd.isEmpty && toRemove.isEmpty) return;

    // 接口一次只收一个人，故逐个发。失败即止 —— 继续发下去只会堆积同一句错误。
    for (final id in toAdd) {
      final ok = await _submit(
        () => SessionScope.of(context)
            .api
            .apiOrgDepartmentsIdMembersPost(id: dept.id, body: MemberRequest(userId: id)),
      );
      if (!ok) return;
    }
    for (final id in toRemove) {
      final ok = await _submit(
        () => SessionScope.of(context)
            .api
            .apiOrgDepartmentsIdMembersUserIdDelete(id: dept.id, userId: id),
      );
      if (!ok) return;
    }
    if (!mounted) return;
    showNotice(context, '已更新 ${dept.name ?? '部门'} 的成员');
    await _reload();
  }

  // ── 团队 ─────────────────────────────────────────────────────

  /// 可以被任命为团队负责人的候选。
  ///
  /// 服务端对非顶级的要求是「团队负责人必须来自你负责的部门」，故候选人先按
  /// 这条收窄 —— 否则用户只能挨个试，试到服务端回一句才知道谁不行。
  /// 顶级（管理员、创始人）不受这条限制，候选人就是在岗全体。
  ///
  /// 这与「本级范围」是同一件事的两面：可任命的人，正是本级之内的人。
  List<UserSummary> get _teamLeaderCandidates {
    if (_isTopLevel) return _users;
    final withinMyScope = <int>{};
    for (final dept in _departments) {
      if (!_leads(dept.leaderId)) continue;
      // 任命即归属：负责人本人就是本部门的成员（服务端在建部门时就把它连上了）。
      if (dept.leaderId != null) withinMyScope.add(dept.leaderId!);
      for (final member in dept.members ?? const <NamedRef>[]) {
        if (member.id != null) withinMyScope.add(member.id!);
      }
    }
    return _users
        .where((u) => u.id != null && withinMyScope.contains(u.id))
        .toList();
  }

  Future<void> _saveTeam({TeamView? team}) async {
    // 当前负责人即使不在候选范围内也要留在名单里，否则下拉框的初始值会落空。
    // 服务端对「换人」并不限制必须来自本部门，只是「新建」时限制。
    final candidates = List<UserSummary>.of(_teamLeaderCandidates);
    final current = team?.leaderId;
    if (current != null && !candidates.any((u) => u.id == current)) {
      candidates.addAll(_users.where((u) => u.id == current));
    }

    final input = await showDialog<_OrgFormResult>(
      context: context,
      builder: (context) => _OrgFormDialog(
        title: team == null ? '创建团队' : '变更团队',
        nameLabel: '团队名称',
        initialName: team?.name ?? '',
        initialLeaderId: team?.leaderId,
        users: candidates,
        leaderRequired: true,
        // 把「团队归属由负责人决定」这条摆在选人旁边：选谁当负责人，
        // 这个团队就落到谁的部门下，这也是本页不设「所属部门」字段的原因。
        leaderHint: _isTopLevel
            ? '团队不设所属部门 —— 它挂在谁名下，由这位负责人的所属部门决定。'
            : '候选只列你负责的部门里的人：团队负责人必须来自你负责的部门。',
      ),
    );
    if (input == null || !mounted) return;
    if (input.leaderId == null) return;

    final ok = await _submit(
      () => team?.id == null
          ? SessionScope.of(context).api.apiOrgTeamsPost(
              body: SaveTeamRequest(name: input.name, leaderId: input.leaderId),
            )
          : SessionScope.of(context).api.apiOrgTeamsIdPut(
              id: team!.id,
              body: SaveTeamRequest(name: input.name, leaderId: input.leaderId),
            ),
    );
    if (!ok || !mounted) return;
    showNotice(context, team == null ? '已创建团队' : '已保存团队');
    await _reload();
  }

  Future<void> _disableTeam(TeamView team) async {
    final ok = await confirmAction(
      context,
      title: '删除团队',
      message: '${team.name ?? '该团队'}将被停用（逻辑删除）。成员不会被离职。',
      confirmText: '确认删除',
    );
    if (!ok || !mounted || team.id == null) return;
    final done = await _submit(
      () => SessionScope.of(context).api.apiOrgTeamsIdDelete(id: team.id),
    );
    if (!done || !mounted) return;
    showNotice(context, '已删除团队：${team.name ?? team.id}');
    await _reload();
  }

  Future<void> _manageTeamMembers(TeamView team) async {
    if (team.id == null) return;
    final current = _refIds(team.members);
    final picked = await UserPicker.show(
      context,
      candidates: _users,
      selected: current,
      title: '${team.name ?? '团队'} · 成员',
    );
    if (picked == null || !mounted) return;

    final toAdd = picked.where((id) => !current.contains(id)).toList();
    final toRemove = current.where((id) => !picked.contains(id)).toList();
    if (toAdd.isEmpty && toRemove.isEmpty) return;

    for (final id in toAdd) {
      final ok = await _submit(
        () => SessionScope.of(context)
            .api
            .apiOrgTeamsIdMembersPost(id: team.id, body: MemberRequest(userId: id)),
      );
      if (!ok) return;
    }
    for (final id in toRemove) {
      final ok = await _submit(
        () => SessionScope.of(context)
            .api
            .apiOrgTeamsIdMembersUserIdDelete(id: team.id, userId: id),
      );
      if (!ok) return;
    }
    if (!mounted) return;
    showNotice(context, '已更新 ${team.name ?? '团队'} 的成员');
    await _reload();
  }

  static List<int> _refIds(List<NamedRef>? refs) =>
      (refs ?? []).map((r) => r.id).whereType<int>().toList();

  // ── 展示 ─────────────────────────────────────────────────────

  /// 保留命中节点及其全部祖先。
  ///
  /// 父节点自身不命中也要留 —— 否则命中的那个人会从树上消失，
  /// 而「这个人在哪条线上」恰恰是这个页面要回答的。
  OrgNode? _prune(OrgNode node, String keyword) {
    final kept = <OrgNode>[];
    for (final child in node.children ?? const <OrgNode>[]) {
      final pruned = _prune(child, keyword);
      if (pruned != null) kept.add(pruned);
    }
    final selfMatch = (node.label ?? '').toLowerCase().contains(keyword) ||
        (node.subtitle ?? '').toLowerCase().contains(keyword);
    if (!selfMatch && kept.isEmpty) return null;
    return OrgNode(
      id: node.id,
      label: node.label,
      subtitle: node.subtitle,
      type: node.type,
      children: kept,
    );
  }

  OrgNode? get _visibleTree {
    final tree = _tree;
    if (tree == null) return null;
    final keyword = _keyword.trim().toLowerCase();
    if (keyword.isEmpty) return tree;
    return _prune(tree, keyword);
  }

  @override
  Widget build(BuildContext context) {
    final visibleTree = _visibleTree;

    return AdminPageScaffold(
      title: '组织架构',
      description: '树的上下级来自人员、部门与团队三者的关系，不来自「部门包含团队」。',
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('刷新'),
        ),
        if (_isTopLevel)
          FilledButton.icon(
            onPressed: () => _saveDepartment(),
            icon: const Icon(Icons.add_business, size: 18),
            label: const Text('创立部门'),
          ),
      ],
      child: AsyncView(
        loading: _loading,
        error: _error,
        isEmpty: visibleTree == null,
        onRetry: _load,
        emptyIcon: Icons.account_tree_outlined,
        emptyText: _keyword.trim().isEmpty ? '暂无组织数据' : '树上没有匹配的节点',
        emptyHint: _keyword.trim().isEmpty
            ? '先创立部门并任命负责人，再往下建团队。'
            : '换个关键词试试。',
        child: visibleTree == null
            ? const SizedBox.shrink()
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 5, child: _treePanel(context, visibleTree)),
                  const SizedBox(width: 16),
                  Expanded(flex: 6, child: _managePanel(context)),
                ],
              ),
      ),
    );
  }

  Widget _treePanel(BuildContext context, OrgNode tree) {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: '在树上找人或部门、团队',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _keyword = value),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [_OrgTreeNode(node: tree, depth: 0)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _managePanel(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Card(
        margin: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TabBar(
              tabs: [Tab(text: '部门'), Tab(text: '团队')],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _departmentList(context),
                  _teamList(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _departmentList(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_departments.isEmpty) {
      return _emptyHint(context, '还没有部门。创立部门是这条链的第一环。');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _departments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final dept = _departments[index];
        final members = dept.members?.length ?? 0;
        final editable = _canEditDepartment(dept);
        final manageable = _leads(dept.leaderId);
        return _OrgCard(
          icon: Icons.apartment,
          title: dept.name ?? '未命名部门',
          lines: [
            if ((dept.leaderName ?? '').isEmpty)
              '未任命负责人'
            else
              '负责人：${dept.leaderName}',
            '成员 $members 人',
          ],
          actions: [
            if (editable)
              TextButton(
                onPressed: () => _saveDepartment(dept: dept),
                child: const Text('变更'),
              ),
            if (manageable)
              TextButton(
                onPressed: () => _manageDepartmentMembers(dept),
                child: const Text('成员'),
              ),
            if (editable)
              TextButton(
                onPressed: () => _disableDepartment(dept),
                style: TextButton.styleFrom(foregroundColor: scheme.error),
                child: const Text('删除'),
              ),
            if (!editable && !manageable)
              Text(
                '不在本级范围内',
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
          ],
        );
      },
    );
  }

  /// 与 `OrgAdminService.createTeam` 的前置判定同义：顶级，或本人是某个部门的
  /// 负责人。团队只能建在自己负责的部门里，故「有没有负责的部门」就是门槛。
  bool get _canCreateTeam =>
      _isTopLevel || _departments.any((dept) => _leads(dept.leaderId));

  Widget _teamList(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '团队由部门负责人在本部门内创建，创建时就得点名负责人。',
                  style: TextStyle(fontSize: 12, color: scheme.outline),
                ),
              ),
              const SizedBox(width: 8),
              if (_canCreateTeam)
                FilledButton.tonalIcon(
                  onPressed: () => _saveTeam(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('创建团队'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _teams.isEmpty
              ? _emptyHint(context, '还没有团队。部门负责人在本部门内创建团队，并任命团队负责人。')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  itemCount: _teams.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final team = _teams[index];
                    final manageable = _leads(team.leaderId);
                    return _OrgCard(
                      icon: Icons.groups_outlined,
                      title: team.name ?? '未命名团队',
                      lines: [
                        if ((team.leaderName ?? '').isEmpty)
                          '未任命负责人'
                        else
                          '负责人：${team.leaderName}',
                        // 部门是推导出来的，展示上也标出来源，免得被当成一个可编辑字段。
                        (team.derivedDepartmentName ?? '').isEmpty
                            ? '所属部门：未定（由负责人决定）'
                            : '所属部门：${team.derivedDepartmentName}（由负责人推出）',
                        '成员 ${team.members?.length ?? 0} 人',
                      ],
                      actions: [
                        if (manageable)
                          TextButton(
                            onPressed: () => _saveTeam(team: team),
                            child: const Text('变更'),
                          ),
                        if (manageable)
                          TextButton(
                            onPressed: () => _manageTeamMembers(team),
                            child: const Text('成员'),
                          ),
                        if (manageable)
                          TextButton(
                            onPressed: () => _disableTeam(team),
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.error,
                            ),
                            child: const Text('删除'),
                          ),
                        if (!manageable)
                          Text(
                            '不在本级范围内',
                            style: TextStyle(fontSize: 12, color: scheme.outline),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _emptyHint(BuildContext context, String text) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.outline, fontSize: 13),
        ),
      ),
    );
  }
}

/// 树上的一个节点。
///
/// 节点类型由服务端给出（`company` / `department` / `team` / `user` /
/// `unassigned`），这里只决定各画什么图标 —— 类型到图标的映射是展示口径，
/// 不是业务规则，故不放到服务端去。
class _OrgTreeNode extends StatelessWidget {
  const _OrgTreeNode({required this.node, required this.depth});

  final OrgNode node;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final children = node.children ?? const <OrgNode>[];
    final subtitle = node.subtitle;

    final leading = Icon(_iconFor(node.type), size: 18, color: _colorFor(node.type, scheme));
    final title = Text(
      node.label ?? '',
      style: const TextStyle(fontSize: 14),
    );
    final sub = (subtitle == null || subtitle.isEmpty)
        ? null
        : Text(subtitle, style: TextStyle(fontSize: 12, color: scheme.outline));

    if (children.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(left: 8.0 + depth * 14),
        child: ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          leading: leading,
          title: title,
          subtitle: sub,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(left: depth * 14),
      child: ExpansionTile(
        // 组织规模不大，默认展开才看得见全貌；折叠留给节点多的时候用。
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: EdgeInsets.zero,
        leading: leading,
        title: title,
        subtitle: sub,
        children: [
          for (final child in children)
            _OrgTreeNode(node: child, depth: depth + 1),
        ],
      ),
    );
  }

  static IconData _iconFor(String? type) {
    switch (type) {
      case 'company':
        return Icons.corporate_fare;
      case 'department':
        return Icons.apartment;
      case 'team':
        return Icons.groups_outlined;
      case 'user':
        return Icons.person_outline;
      case 'unassigned':
        return Icons.help_outline;
      default:
        return Icons.circle_outlined;
    }
  }

  static Color _colorFor(String? type, ColorScheme scheme) {
    switch (type) {
      case 'company':
        return scheme.primary;
      case 'department':
        return scheme.primary;
      case 'team':
        return scheme.tertiary;
      case 'unassigned':
        return scheme.outline;
      default:
        return scheme.onSurfaceVariant;
    }
  }
}

/// 部门/团队列表里的一张卡片。
class _OrgCard extends StatelessWidget {
  const _OrgCard({
    required this.icon,
    required this.title,
    required this.lines,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final List<String> lines;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 2),
              child: Text(
                line,
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
            ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 4,
            children: actions,
          ),
        ],
      ),
    );
  }
}

class _OrgFormResult {
  const _OrgFormResult({required this.name, required this.leaderId});

  final String name;
  final int? leaderId;
}

/// 部门与团队共用的名称 + 负责人表单。
///
/// 这两者的可填字段本来就是同一对（`SaveDepartmentRequest` 与
/// `SaveTeamRequest` 都是 name + leaderId），故只做一份。
class _OrgFormDialog extends StatefulWidget {
  const _OrgFormDialog({
    required this.title,
    required this.nameLabel,
    required this.initialName,
    required this.initialLeaderId,
    required this.users,
    required this.leaderRequired,
    required this.leaderHint,
  });

  final String title;
  final String nameLabel;
  final String initialName;
  final int? initialLeaderId;
  final List<UserSummary> users;
  final bool leaderRequired;
  final String leaderHint;

  @override
  State<_OrgFormDialog> createState() => _OrgFormDialogState();
}

class _OrgFormDialogState extends State<_OrgFormDialog> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);

  late int? _leaderId;

  String? _error;

  @override
  void initState() {
    super.initState();
    // 名单里没有当前负责人就退回「未选择」：下拉框的 value 必须在 items 里，
    // 落空会直接断言失败。会落空的场合是有的 —— 负责人已离职时不在在岗名单内。
    final initial = widget.initialLeaderId;
    _leaderId = widget.users.any((u) => u.id == initial) ? initial : null;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '名称不能为空');
      return;
    }
    if (widget.leaderRequired && _leaderId == null) {
      setState(() => _error = '请任命一位负责人');
      return;
    }
    Navigator.of(context).pop(_OrgFormResult(name: name, leaderId: _leaderId));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: widget.nameLabel,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _leaderId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: widget.leaderRequired ? '负责人' : '负责人（可后补）',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              items: [
                for (final user in widget.users)
                  if (user.id != null)
                    DropdownMenuItem<int>(
                      value: user.id,
                      child: Text(
                        '${user.name ?? '未命名'}（${user.position ?? '—'}）',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: (value) => setState(() => _leaderId = value),
            ),
            const SizedBox(height: 8),
            Text(
              widget.leaderHint,
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: scheme.error, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('保存')),
      ],
    );
  }
}
