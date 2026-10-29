import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/ui/task_status.dart';
import 'package:pandora_actions/field/features/task_detail/task_detail_models.dart';

import 'fakes.dart';

void main() {
  group('任务可见属性与状态型进度', () {
    test('四种状态都能如实呈现，且不产生百分比字段', () {
      for (final TaskStatus status in TaskStatus.values) {
        final TaskDetailView view = buildView(status: status);
        expect(view.status, status);
        expect(view.status.label.isNotEmpty, isTrue);
      }
      // 视图模型里没有任何「百分比/完成度」字段可被页面误用。
      final TaskDetailView view = buildView();
      expect(view.toString().contains('%'), isFalse);
    });

    test('详情为空表示未填写，不被编造成内容', () {
      expect(buildView(detail: '   ').hasDetail, isFalse);
      expect(buildView(detail: '有内容').hasDetail, isTrue);
    });

    test('关联人为空与有关联人是两种可区分的事实', () {
      expect(buildView(assignees: const <TaskPerson>[]).hasAssignees, isFalse);
      expect(buildView().hasAssignees, isTrue);
    });
  });

  group('动作矩阵（状态 × 关系事实）', () {
    test('待关闭只允许严格上级接受或驳回', () {
      expect(TaskStatus.tryParse('TO_BE_CLOSED'), TaskStatus.toBeClosed);
      for (final role in TaskViewerRole.values) {
        expect(
          buildView(
            status: TaskStatus.toBeClosed,
            viewerRole: role,
          ).availableActions,
          role == TaskViewerRole.strictSuperior
              ? <TaskDetailAction>{
                  TaskDetailAction.accept,
                  TaskDetailAction.reject,
                }
              : <TaskDetailAction>{},
        );
      }
    });

    test('待审核只由严格上级审核', () {
      expect(
        buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.strictSuperior,
        ).availableActions,
        <TaskDetailAction>{TaskDetailAction.accept, TaskDetailAction.reject},
      );
      expect(
        buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.creator,
        ).availableActions,
        <TaskDetailAction>{TaskDetailAction.edit},
        reason: '待审核仍在审核流转中，创建者没有删除入口',
      );
      expect(
        buildView(
          status: TaskStatus.pendingReview,
          viewerRole: TaskViewerRole.other,
        ).availableActions,
        isEmpty,
      );
    });

    test('已驳回只由创建者修改并重新提交', () {
      expect(
        buildView(
          status: TaskStatus.rejected,
          viewerRole: TaskViewerRole.creator,
        ).availableActions,
        <TaskDetailAction>{TaskDetailAction.editAndResubmit},
        reason: '已驳回要先修改并重新提交，不能绕过审核直接删除',
      );
      expect(
        buildView(
          status: TaskStatus.rejected,
          viewerRole: TaskViewerRole.other,
        ).availableActions,
        isEmpty,
      );
      // 严格上级也不能替创建者重提。
      expect(
        buildView(
          status: TaskStatus.rejected,
          viewerRole: TaskViewerRole.strictSuperior,
        ).availableActions,
        isEmpty,
      );
    });

    test('进行中只由创建者终止', () {
      expect(
        buildView(
          status: TaskStatus.ongoing,
          viewerRole: TaskViewerRole.creator,
        ).availableActions,
        <TaskDetailAction>{
          TaskDetailAction.edit,
          TaskDetailAction.terminate,
          TaskDetailAction.delete,
        },
      );
      expect(
        buildView(
          status: TaskStatus.ongoing,
          viewerRole: TaskViewerRole.strictSuperior,
        ).availableActions,
        isEmpty,
      );
    });

    test('已关闭不能重提或终止，创建者仍可逻辑删除', () {
      for (final TaskViewerRole role in TaskViewerRole.values) {
        final Set<TaskDetailAction> actions = buildView(
          status: TaskStatus.closed,
          viewerRole: role,
        ).availableActions;
        expect(
          actions.intersection(<TaskDetailAction>{
            TaskDetailAction.edit,
            TaskDetailAction.editAndResubmit,
            TaskDetailAction.terminate,
          }),
          isEmpty,
          reason: '已关闭任务对 $role 不能编辑、重提或终止',
        );
        expect(
          actions.contains(TaskDetailAction.delete),
          role == TaskViewerRole.creator,
        );
      }
    });

    test('动作不跨状态出现（编辑不是审核，也不改写状态）', () {
      for (final TaskStatus status in TaskStatus.values) {
        for (final TaskViewerRole role in TaskViewerRole.values) {
          final Set<TaskDetailAction> actions = buildView(
            status: status,
            viewerRole: role,
          ).availableActions;
          if (status != TaskStatus.pendingReview &&
              status != TaskStatus.toBeClosed) {
            expect(
              actions.intersection(<TaskDetailAction>{
                TaskDetailAction.accept,
                TaskDetailAction.reject,
              }),
              isEmpty,
              reason: '$status 不应出现审核动作',
            );
          }
          if (status != TaskStatus.rejected) {
            expect(actions, isNot(contains(TaskDetailAction.editAndResubmit)));
          }
          if (status != TaskStatus.ongoing) {
            expect(actions, isNot(contains(TaskDetailAction.terminate)));
          }
          expect(actions.length, lessThanOrEqualTo(3));
        }
      }
    });
  });

  group('草稿校验与日期输入', () {
    test('名称必填', () {
      final TaskDetailDraft draft = TaskDetailDraft.fromView(
        buildView(name: '  '),
      );
      expect(draft.validate()[TaskDraftField.name], isNotNull);
    });

    test('截止时间不得早于开始时间', () {
      final TaskDetailDraft draft = TaskDetailDraft.fromView(buildView())
          .copyWith(
            startAt: DateTime(2026, 9, 20),
            deadline: DateTime(2026, 9, 10),
          );
      expect(draft.validate()[TaskDraftField.deadline], '截止时间不能早于开始时间');
    });

    test('合法草稿没有错误', () {
      expect(TaskDetailDraft.fromView(buildView()).validate(), isEmpty);
    });

    test('日期解析接受统一写法，拒绝不存在或格式错误的日期', () {
      expect(TaskDetailDraft.parseDate('2026.09.01'), DateTime.utc(2026, 9, 1));
      expect(TaskDetailDraft.parseDate('2026-09-01'), DateTime.utc(2026, 9, 1));
      expect(TaskDetailDraft.parseDate('2026.9.1'), DateTime.utc(2026, 9, 1));
      expect(TaskDetailDraft.parseDate('2026.02.31'), isNull);
      expect(TaskDetailDraft.parseDate('2026.13.01'), isNull);
      expect(TaskDetailDraft.parseDate('明天'), isNull);
      expect(TaskDetailDraft.parseDate(''), isNull);
    });

    test('日期展示统一为 YYYY.MM.DD', () {
      expect(TaskDetailDraft.formatDate(DateTime(2026, 9, 1)), '2026.09.01');
      expect(TaskDetailDraft.formatDate(DateTime(2026, 12, 31)), '2026.12.31');
    });

    test('草稿相等性按内容比较（用于「是否有未保存修改」）', () {
      final TaskDetailView view = buildView();
      expect(TaskDetailDraft.fromView(view), TaskDetailDraft.fromView(view));
      expect(
        TaskDetailDraft.fromView(view).copyWith(name: '改过的名字'),
        isNot(TaskDetailDraft.fromView(view)),
      );
    });

    test('仅关联人变化不是关键内容变化，也不被当成没有修改', () {
      final TaskDetailView view = buildView();
      final TaskDetailDraft original = TaskDetailDraft.fromView(view);

      expect(original.hasKeyContentChangesComparedTo(view), isFalse);
      expect(original.hasAnyChangesComparedTo(view), isFalse);

      final TaskDetailDraft assigneeOnly = original.copyWith(
        assignees: const <TaskPerson>[TaskPerson(id: 'u2', name: '李二')],
      );
      expect(assigneeOnly.hasKeyContentChangesComparedTo(view), isFalse);
      expect(assigneeOnly.hasAssigneeChangesComparedTo(view), isTrue);
      expect(assigneeOnly.hasAnyChangesComparedTo(view), isTrue);
      expect(assigneeOnly.hasOnlyAssigneeChangesComparedTo(view), isTrue);

      final TaskDetailDraft reordered = original.copyWith(
        assignees: original.assignees.reversed.toList(growable: false),
      );
      expect(reordered.hasAnyChangesComparedTo(view), isFalse);

      final TaskDetailDraft contentOnly = original.copyWith(detail: '补充后的详情');
      expect(contentOnly.hasKeyContentChangesComparedTo(view), isTrue);
      expect(contentOnly.hasOnlyAssigneeChangesComparedTo(view), isFalse);
    });
  });

  group('失败类型', () {
    test('后端稳定错误码映射到页面失败种类', () {
      expect(
        TaskDetailFailure.kindOfCode('NOT_FOUND'),
        TaskDetailFailureKind.notFound,
      );
      expect(
        TaskDetailFailure.kindOfCode('FORBIDDEN'),
        TaskDetailFailureKind.forbidden,
      );
      expect(
        TaskDetailFailure.kindOfCode('UNAUTHENTICATED'),
        TaskDetailFailureKind.unauthenticated,
      );
      expect(
        TaskDetailFailure.kindOfCode('STATE_CONFLICT'),
        TaskDetailFailureKind.stateConflict,
      );
      expect(
        TaskDetailFailure.kindOfCode('VALIDATION_FAILED'),
        TaskDetailFailureKind.validation,
      );
      expect(
        TaskDetailFailure.kindOfCode('INTERNAL_ERROR'),
        TaskDetailFailureKind.serverError,
      );
      expect(
        TaskDetailFailure.kindOfCode('SOMETHING_ELSE'),
        TaskDetailFailureKind.unknown,
      );
      expect(TaskDetailFailure.kindOfCode(null), TaskDetailFailureKind.unknown);
    });

    test('默认失败是可读的普通文字，不是内部术语', () {
      expect(TaskDetailFailure.unavailable.userMessage, '当前服务暂不可用，请稍后再试。');
      expect(TaskDetailFailure.notFound.userMessage, contains('不存在'));
      expect(TaskDetailFailure.timeout.userMessage, contains('超时'));
      for (final TaskDetailFailureKind kind in TaskDetailFailureKind.values) {
        final String message = TaskDetailFailure.messageOf(kind);
        expect(message, isNotEmpty);
        expect(message, isNot(contains('DTO')));
        expect(message, isNot(contains('OpenAPI')));
        expect(message, isNot(contains('Exception')));
      }
    });

    test('区分无权限与不存在，并给出可重试判定', () {
      expect(TaskDetailFailure.forbidden.isDenied, isTrue);
      expect(TaskDetailFailure.forbidden.canRetry, isFalse);
      expect(TaskDetailFailure.notFound.isNotFound, isTrue);
      expect(TaskDetailFailure.notFound.canRetry, isFalse);
      expect(TaskDetailFailure.unavailable.canRetry, isTrue);
      expect(TaskDetailFailure.timeout.canRetry, isTrue);
    });

    test('可携带服务端字段错误', () {
      final TaskDetailFailure failure = TaskDetailFailure.fromCode(
        'VALIDATION_FAILED',
        message: '名称不符合要求',
        fieldErrors: const <TaskDraftField, String>{
          TaskDraftField.name: '名称过长',
        },
      );
      expect(failure.kind, TaskDetailFailureKind.validation);
      expect(failure.userMessage, '名称不符合要求');
      expect(failure.fieldErrors[TaskDraftField.name], '名称过长');
    });
  });

  group('来源与视图相等性', () {
    test('unknown 来源不臆测落点', () {
      expect(TaskDetailSource.values, contains(TaskDetailSource.unknown));
    });

    test('同一任务两份相同事实相等（避免无意义重建）', () {
      expect(buildView(), buildView());
      expect(buildView(name: 'A'), isNot(buildView(name: 'B')));
    });
  });
}
