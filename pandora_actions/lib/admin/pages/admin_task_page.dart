import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/task/admin_company_top_tasks_panel.dart';
import '../features/task/admin_task_detail_page.dart';
import '../features/task/admin_task_form_panel.dart';
import '../features/task/admin_task_list_panel.dart';
import '../features/task/admin_task_widgets.dart';
import '../features/task/company_top_tasks_controller.dart';
import '../features/task/task_failures.dart';
import '../features/task/task_form_controller.dart';
import '../features/task/task_list_controller.dart';
import '../features/task/task_models.dart';
import '../features/task/task_repository.dart';
import '../features/task/task_rules.dart';

/// 管理端任务页面的两个区（左侧导航的两个入口都指向本页）。
enum AdminTaskSection {
  /// 任务的完整增删改查。
  management,

  /// 公司十大任务设置（既有「公司十大任务」入口）。
  companyTopTasks,
}

/// 管理端任务管理页。
///
/// `frontend--admin-task`：
/// - 完整的任务增删改查（新增、查看、修改、逻辑删除），来源判定与员工端一致
///   （由创建者与查看者的关系决定，不由「在哪一端创建」决定）；
/// - 为员工端主页设置「公司十大任务」：管理员与创始人从全公司范围手动选择最多
///   十条互不重复的任务、指定展示顺序、逐条设置显示开关；配置独立保存任务标识、
///   顺序与显示开关，不向任务表增加字段；
/// - 已关闭任务在显示开关开启时保留并如实展示状态；被删除或移出的条目从主页
///   展示消失，后续条目整体前移、不留空位，也不自动补位；
/// - 审核严格由更高职位的上级执行；创建者只能修改重提与终止；一般编辑不能改写
///   状态，关键内容变更按后端重新判定审核。
///
/// 数据边界：默认（未注入 [repository]）使用显式失败的应用层实现 —— 不猜端点、
/// 不返回假数据、不假成功；真实适配等待服务端派生契约。
class AdminTaskPage extends StatefulWidget {
  const AdminTaskPage({
    super.key,
    this.repository,
    this.actor,
    this.initialSection = AdminTaskSection.management,
    this.onOpenTaskDetail,
  });

  /// 应用层任务 repository；`null` → 未连接默认实现（显式 `BackendUnavailable`）。
  final AdminTaskRepository? repository;

  /// 当前登录身份；`null` → 只读（写操作全部禁用并说明原因，`core/auth` 未发布）。
  final TaskActor? actor;

  final AdminTaskSection initialSection;

  /// 打开任务详情。为空时页面内部用 `Navigator.push` 打开（路由归 admin-shell owner）。
  final void Function(String taskId)? onOpenTaskDetail;

  /// 管理端路由参考路径（路由字符串由 `frontend--admin-shell` owner 定义）。
  static const String managementPath = '/tasks';

  @override
  State<AdminTaskPage> createState() => _AdminTaskPageState();
}

class _AdminTaskPageState extends State<AdminTaskPage> {
  static const AdminTaskPolicy _policy = AdminTaskPolicy.instance;

  late AdminTaskListController _list;
  late CompanyTopTasksController _topTasks;
  AdminTaskFormController? _form;
  late AdminTaskSection _section;

  String? _notice;
  String? _failure;

  /// 正在等待确认对话（避免叠开第二个对话；对话期间按钮给出「正在等待确认…」）。
  bool _dialogOpen = false;

  AdminTaskRepository get _repository =>
      widget.repository ?? const UnavailableAdminTaskRepository();

  /// 员工没有管理端准入资格：页面直接如实拒绝，且不发起请求。
  bool get _admissionDenied =>
      widget.actor != null && !widget.actor!.position.hasAdminEndAdmission;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _createControllers();
  }

  @override
  void didUpdateWidget(AdminTaskPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      _section = widget.initialSection;
    }
    if (oldWidget.repository != widget.repository ||
        oldWidget.actor != widget.actor) {
      // 外壳在会话就绪后注入真实 repository/身份：重建控制器并重新读取。
      _disposeControllers();
      _createControllers();
    }
  }

  void _createControllers() {
    _list = AdminTaskListController(repository: _repository);
    _topTasks = CompanyTopTasksController(
      repository: _repository,
      actor: widget.actor,
    );
  }

  void _disposeControllers() {
    _form?.dispose();
    _form = null;
    _list.dispose();
    _topTasks.dispose();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _openForm(TaskView? task) {
    setState(() {
      _notice = null;
      _failure = null;
      _form = AdminTaskFormController(
        repository: _repository,
        actor: widget.actor,
        task: task,
      );
    });
  }

  Future<void> _cancelForm() async {
    final AdminTaskFormController? form = _form;
    if (form != null && form.isDirty) {
      if (_dialogOpen) return;
      _dialogOpen = true;
      final bool confirmed;
      try {
        confirmed = await showPaperConfirmDialog(
          context,
          title: '放弃未保存的修改？',
          message: '任务表单中有未保存的修改，取消后不会保存。',
          confirmLabel: '放弃修改',
          cancelLabel: '继续编辑',
          danger: true,
        );
      } finally {
        _dialogOpen = false;
      }
      if (!confirmed || !mounted) return;
    }
    form?.dispose();
    setState(() {
      _form = null;
    });
  }

  void _handleSubmitted(TaskMutationResult result) {
    _form?.dispose();
    setState(() {
      _form = null;
      _failure = null;
      _notice =
          '已提交「${result.task.name}」，当前状态：${result.task.status.label}。'
          '${result.notice ?? ''}';
    });
    unawaited(_list.reload());
    if (_topTasks.saved != null) unawaited(_topTasks.load());
  }

  /// 删除确认 + 逻辑删除。
  ///
  /// 由列表行的删除动作以**同步**方式触发（见 `AdminTaskListPanel`）：确认对话
  /// 期间按钮不进入「提交中」，页面也不会一直有帧在动；`_dialogOpen` 保证不叠开
  /// 第二个对话，写入中互斥由按钮禁用与这里的守卫共同保证。
  Future<void> _deleteTask(TaskView task) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    final bool confirmed;
    try {
      confirmed = await showPaperConfirmDialog(
        context,
        title: '删除任务',
        message:
            '将逻辑删除「${task.name}」：资源被标记为已删除而不是从存储中移除。'
            '若该任务在公司十大任务名单中，它会从主页展示中消失，后续条目整体前移且不自动补位。',
        confirmLabel: '删除',
        danger: true,
      );
    } finally {
      _dialogOpen = false;
    }
    if (!confirmed || !mounted) return;
    setState(() {
      _failure = null;
      _notice = null;
    });
    try {
      await _repository.deleteTask(task.id);
      if (!mounted) return;
      setState(() {
        _notice = '已逻辑删除「${task.name}」。';
      });
      await _list.reload();
      if (_topTasks.saved != null) await _topTasks.load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failure = '删除失败：${describeTaskError(error)}';
      });
    }
  }

  void _openDetail(String taskId) {
    final void Function(String taskId)? handler = widget.onOpenTaskDetail;
    if (handler != null) {
      handler(taskId);
      return;
    }
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => AdminTaskDetailPage(
              taskId: taskId,
              repository: _repository,
              actor: widget.actor,
            ),
          ),
        )
        .whenComplete(() {
          if (mounted) unawaited(_list.reload());
        });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);

    return Scaffold(
      backgroundColor: colors.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpace.adminWork,
                right: AppSpace.adminWork,
                top: AppSpace.md,
              ),
              child: Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: <Widget>[
                  AdminFilterChip(
                    label: '任务管理',
                    selected: _section == AdminTaskSection.management,
                    onSelected: () =>
                        setState(() => _section = AdminTaskSection.management),
                  ),
                  AdminFilterChip(
                    label: '公司十大任务',
                    selected: _section == AdminTaskSection.companyTopTasks,
                    onSelected: () => setState(
                      () => _section = AdminTaskSection.companyTopTasks,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_admissionDenied) {
      return AsyncRegion(
        phase: AsyncPhase.denied,
        deniedTitle: '没有管理端准入资格',
        deniedMessage: _policy.adminEndBlockReason(widget.actor),
        minHeight: 280,
      );
    }

    const EdgeInsets padding = EdgeInsets.all(AppSpace.adminWork);

    if (_section == AdminTaskSection.companyTopTasks) {
      return Padding(
        padding: padding,
        child: AdminCompanyTopTasksPanel(
          controller: _topTasks,
          viewerId: widget.actor?.userId,
        ),
      );
    }

    final AdminTaskFormController? form = _form;
    if (form != null) {
      return Padding(
        padding: padding,
        child: AdminTaskFormPanel(
          controller: form,
          // 取消本身可能弹「放弃未保存修改」确认：用同步壳包住，别让按钮等待对话。
          onCancel: () {
            unawaited(_cancelForm());
          },
          onSubmitted: _handleSubmitted,
        ),
      );
    }

    return Padding(
      padding: padding,
      child: AdminTaskListPanel(
        controller: _list,
        actor: widget.actor,
        viewerId: widget.actor?.userId,
        onCreate: () => _openForm(null),
        onEdit: _openForm,
        onOpenDetail: _openDetail,
        onDelete: _deleteTask,
        notice: _notice,
        failureMessage: _failure,
      ),
    );
  }
}
