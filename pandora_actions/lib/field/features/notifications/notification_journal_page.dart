import 'package:flutter/material.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

import '../journal/domain/journal_repository.dart';
import '../journal/domain/journal_entry.dart';
import '../journal/domain/journal_draft.dart';
import '../journal/domain/journal_page.dart';
import '../journal/domain/journal_subordinate.dart';
import '../journal/domain/journal_task_ref.dart';
import '../journal/domain/journal_failure.dart';
import '../journal/ui/journal_read_page.dart';
import 'notification_repository.dart';
import 'notification_pages.dart';

class NotificationJournalRepository extends ChangeNotifier
    implements NotificationBoundJournalRepository {
  NotificationJournalRepository(
    this.delegate,
    this.notifications,
    this.notificationId,
  );
  final JournalRepository delegate;
  final NotificationRepository notifications;
  final int notificationId;
  NotificationItem? notice;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  Future<JournalEntry> loadJournal(String id) async {
    try {
      final fresh = await notifications.detail(notificationId);
      if (!_disposed) {
        notice = fresh;
        notifyListeners();
      }
      if (!fresh.canVisit ||
          fresh.targetType != 'JOURNAL' ||
          fresh.targetId?.toString() != id) {
        throw const JournalFailure(
          JournalFailureKind.permissionDenied,
          '当前无法查看相关日志。',
        );
      }
      return await delegate.loadJournal(id);
    } on JournalFailure catch (failure) {
      if (!_disposed &&
          (failure.isPermissionDenied ||
              failure.kind == JournalFailureKind.notFound)) {
        notice = null;
        notifyListeners();
      }
      rethrow;
    } on AppFailure catch (failure) {
      if (!_disposed) {
        notice = null;
        notifyListeners();
      }
      throw JournalFailure(switch (failure.kind) {
        FailureKind.unauthorized ||
        FailureKind.forbidden => JournalFailureKind.permissionDenied,
        FailureKind.notFound => JournalFailureKind.notFound,
        _ => JournalFailureKind.unexpected,
      }, failure.userMessage);
    }
  }

  @override
  Future<JournalEntry?> loadTodayJournal() => delegate.loadTodayJournal();
  @override
  Future<JournalPage<JournalSummary>> listJournalHistory({
    required int offset,
    required int limit,
  }) => delegate.listJournalHistory(offset: offset, limit: limit);
  @override
  Future<JournalPage<SubordinateJournalSummary>> listSubordinateJournals({
    required int offset,
    required int limit,
    String? creatorKeyword,
    DateTime? start,
    DateTime? end,
  }) => delegate.listSubordinateJournals(
    offset: offset,
    limit: limit,
    creatorKeyword: creatorKeyword,
    start: start,
    end: end,
  );
  @override
  Future<JournalSaveResult> saveTodayJournal(
    JournalDraft draft, {
    List<int>? initialTagIds,
  }) => throw const JournalFailure(
    JournalFailureKind.permissionDenied,
    '请从日志入口修改正文。',
  );
  @override
  Future<JournalPage<JournalTaskRef>> listReferenceableTasks({
    required int offset,
    required int limit,
  }) => delegate.listReferenceableTasks(offset: offset, limit: limit);
}

class NotificationJournalPage extends StatefulWidget {
  const NotificationJournalPage({
    super.key,
    required this.id,
    required this.notificationId,
    required this.notifications,
    required this.journals,
  });
  final String id;
  final int notificationId;
  final NotificationRepository notifications;
  final JournalRepository journals;
  @override
  State<NotificationJournalPage> createState() =>
      _NotificationJournalPageState();
}

class _NotificationJournalPageState extends State<NotificationJournalPage> {
  late final _repo = NotificationJournalRepository(
    widget.journals,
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
    builder: (_, _) => JournalReadPage(
      journalId: widget.id,
      repository: _repo,
      forceReadOnly: true,
      focusCommentId: _repo.notice?.commentId,
      onBack: () =>
          notificationBack(context, '/notifications/${widget.notificationId}'),
      notificationNotice: _repo.notice == null
          ? null
          : Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_repo.notice!.title),
                    Text(_repo.notice!.stateLabel),
                  ],
                ),
              ),
            ),
    ),
  );
}
