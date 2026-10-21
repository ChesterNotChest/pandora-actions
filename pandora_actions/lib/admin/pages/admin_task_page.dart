import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pandora_actions/core/time/business_time.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_ui.dart';

import '../features/task/admin_task_detail_page.dart';
import '../features/task/admin_task_form_panel.dart';
import '../features/task/admin_task_list_panel.dart';
import '../features/task/task_failures.dart';
import '../features/task/task_form_controller.dart';
import '../features/task/task_list_controller.dart';
import '../features/task/task_models.dart';
import '../features/task/task_repository.dart';
import '../features/task/task_rules.dart';

/// 管理端任务管理页。
///
/// `frontend--admin-task`：
/// - 完整的任务增删改查（新增、查看、修改、逻辑删除），来源判定与员工端一致
///   （由创建者与查看者的关系决定，不由「在哪一端创建」决定）；
/// - 审核严格由更高职位的上级执行；创建者只能修改重提与终止；一般编辑不能改写
///   状态，关键内容变更按后端重新判定审核，仅关联人变化只保存关系、不重审；
/// - 不再提供公司十大任务的独立配置、排序、显示开关、保存或预览入口：员工端右上
///   的自动任务由 `backend--task-user` 按本人关联与截止日期查询，管理员无需手选。
///
/// 数据边界：默认（未注入 [repository]）使用显式失败的应用层实现 —— 不猜端点、
/// 不返回假数据、不假成功；真实适配等待服务端派生契约。
class AdminTaskPage extends StatefulWidget {
  const AdminTaskPage({
    super.key,
    this.repository,
    this.actor,
    this.businessTime,
    this.onOpenTaskDetail,
  });

  /// 应用层任务 repository；`null` → 未连接默认实现（显式 `BackendUnavailable`）。
  final AdminTaskRepository? repository;

  /// 当前登录身份；`null` → 只读（写操作全部禁用并说明原因，`core/auth` 未发布）。
  final TaskActor? actor;

  /// 业务时区；省略时读取构建配置。
  final BusinessTime? businessTime;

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
  AdminTaskFormController? _form;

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
    _createControllers();
  }

  @override
  void didUpdateWidget(AdminTaskPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.actor != widget.actor) {
      // 外壳在会话就绪后注入真实 repository/身份：重建控制器并重新读取。
      _disposeControllers();
      _createControllers();
    }
  }

  void _createControllers() {
    _list = AdminTaskListController(repository: _repository);
  }

  void _disposeControllers() {
    _form?.dispose();
    _form = null;
    _list.dispose();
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
        businessTime: widget.businessTime,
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
        message: '确认删除「${task.name}」？删除后将不再出现在任务列表和主页。',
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
        _notice = '已删除「${task.name}」。';
      });
      await _list.reload();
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
              businessTime: widget.businessTime,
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
            // 工作区的 24 边距由外壳统一提供；本页第一行与人员、目标、
            // 组织页的正文左边线/上边线对齐，不再叠加页内 padding。
            // 公司十大任务配置已退役：这里只剩任务管理本身，不再有分区 chip。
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
        deniedTitle: '无法使用管理端',
        deniedMessage: _policy.adminEndBlockReason(widget.actor),
        minHeight: 280,
      );
    }

    // 外层 `AdminWorkArea` 已提供 24 边距：本页内容直接使用同一工作区宽度，
    // 不再叠加第二层 padding，否则会和人员、目标、组织页的左边线错开 24。
    final AdminTaskFormController? form = _form;
    if (form != null) {
      return AdminTaskFormPanel(
        controller: form,
        // 取消本身可能弹「放弃未保存修改」确认：用同步壳包住，别让按钮等待对话。
        onCancel: () {
          unawaited(_cancelForm());
        },
        onSubmitted: _handleSubmitted,
      );
    }

    return AdminTaskListPanel(
      controller: _list,
      actor: widget.actor,
      viewerId: widget.actor?.userId,
      onCreate: () => _openForm(null),
      onEdit: _openForm,
      onOpenDetail: _openDetail,
      onDelete: _deleteTask,
      notice: _notice,
      failureMessage: _failure,
    );
  }
}
