import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';
import 'package:flutter/material.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../task_detail/task_detail_body.dart';
import '../task_detail/task_detail_models.dart';
import '../task_detail/task_detail_repository.dart';
import 'notification_repository.dart';
import 'notification_pages.dart';

class NotificationTaskRepository extends ChangeNotifier
    implements NotificationBoundTaskRepository {
  NotificationTaskRepository(
    this.delegate,
    this.notifications,
    this.notificationId,
  );
  final TaskDetailRepository delegate;
  final NotificationRepository notifications;
  final int notificationId;
  NotificationItem? notice;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<NotificationItem> _context(String taskId) async {
    late NotificationItem fresh;
    try {
      fresh = await notifications.detail(notificationId);
    } on AppFailure catch (failure) {
      if (!_disposed) {
        notice = null;
        notifyListeners();
      }
      throw TaskDetailFailure(switch (failure.kind) {
        FailureKind.unauthorized => TaskDetailFailureKind.unauthenticated,
        FailureKind.forbidden => TaskDetailFailureKind.forbidden,
        FailureKind.notFound => TaskDetailFailureKind.notFound,
        FailureKind.timeout => TaskDetailFailureKind.timeout,
        FailureKind.conflict => TaskDetailFailureKind.stateConflict,
        _ => TaskDetailFailureKind.unknown,
      }, message: failure.userMessage);
    }
    if (!_disposed) {
      notice = fresh;
      notifyListeners();
    }
    if (!fresh.canVisit ||
        fresh.targetType != 'TASK' ||
        fresh.targetId?.toString() != taskId) {
      throw const TaskDetailFailure(
        TaskDetailFailureKind.forbidden,
        message: '当前无法查看相关任务。',
      );
    }
    return fresh;
  }

  @override
  Future<TaskDetailView> loadTask(String id) async {
    final context = await _context(id);
    late TaskDetailView view;
    try {
      view = await delegate.loadTask(id);
    } on TaskDetailFailure catch (failure) {
      if (!_disposed && (failure.isDenied || failure.isNotFound)) {
        notice = null;
        notifyListeners();
      }
      rethrow;
    }
    if (context.request || view.viewerRole == TaskViewerRole.strictSuperior) {
      return view.copyWith(
        viewerRole: context.canProcess
            ? TaskViewerRole.strictSuperior
            : TaskViewerRole.other,
      );
    }
    return view;
  }

  Future<TaskDetailView> _review(String id, bool accept) async {
    final context = await _context(id);
    if (!context.canProcess || context.requestId == null) {
      throw const TaskDetailFailure(
        TaskDetailFailureKind.stateConflict,
        message: '该申请已处理或失效，请查看最新结果。',
      );
    }
    final reviewer = delegate;
    if (reviewer is! TaskRequestReviewRepository) {
      throw TaskDetailFailure.unavailable;
    }
    await (reviewer as TaskRequestReviewRepository).reviewRequest(
      id,
      context.requestId!,
      accept,
    );
    return loadTask(id);
  }

  @override
  Future<TaskDetailView> acceptTask(String id) => _review(id, true);
  @override
  Future<TaskDetailView> rejectTask(String id) => _review(id, false);
  @override
  Future<TaskDetailView> createTask(TaskDetailDraft d) =>
      delegate.createTask(d);
  @override
  Future<TaskDetailView> editTask(String id, TaskDetailDraft d) =>
      delegate.editTask(id, d);
  @override
  Future<TaskDetailView> resubmitTask(String id, TaskDetailDraft d) =>
      delegate.resubmitTask(id, d);
  @override
  Future<TaskDetailView> terminateTask(String id) => delegate.terminateTask(id);
  @override
  Future<TaskDetailView> replaceAssignees(String id, List<TaskPerson> people) =>
      delegate.replaceAssignees(id, people);
  @override
  Future<void> deleteTask(String id) => delegate.deleteTask(id);
}

class NotificationTaskPage extends StatefulWidget {
  const NotificationTaskPage({
    super.key,
    required this.taskId,
    required this.notificationId,
    required this.notifications,
    required this.tasks,
    required this.directory,
  });
  final String taskId;
  final int notificationId;
  final NotificationRepository notifications;
  final TaskDetailRepository tasks;
  final PeopleLookupRepository directory;
  @override
  State<NotificationTaskPage> createState() => _TaskPageState();
}

class _TaskPageState extends State<NotificationTaskPage> {
  late final NotificationTaskRepository _repo = NotificationTaskRepository(
    widget.tasks,
    widget.notifications,
    widget.notificationId,
  );
  @override
  void dispose() {
    _repo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _repo,
    builder: (_, _) {
      final n = _repo.notice;
      return TaskDetailBody(
        taskId: widget.taskId,
        focusCommentId: n?.commentId,
        repository: _repo,
        assigneeDirectory: widget.directory,
        onBack: () => notificationBack(
          context,
          '/notifications/${widget.notificationId}',
        ),
        notificationNotice: n == null
            ? null
            : Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(n.stateLabel),
                      if (n.processorName != null)
                        Text('处理人：${n.processorName}'),
                      if (n.processedAt != null)
                        Text('处理时间：${notificationTime(n.processedAt!)}'),
                      if (n.reason != null) Text('处理结果：${n.reason}'),
                    ],
                  ),
                ),
              ),
      );
    },
  );
}
