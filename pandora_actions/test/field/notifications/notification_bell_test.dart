import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/ui/paper_icon.dart';
import 'package:pandora_actions/field/features/notifications/notification_bell.dart';
import 'package:pandora_actions/field/features/notifications/notification_repository.dart';
import 'package:pandora_actions/field/navigation/field_page_actions.dart';

void main() {
  testWidgets('处理交接返回后重新读取未读计数', (tester) async {
    final repo = _Notifications(1);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FieldPageActionsScope(
            actions: FieldPageActions(
              openTaskDetail: (_) {},
              openJournalDetail: (_) {},
              setJournalFace: (_) {},
              goToBranch: (_) {},
              openNotifications: () async {
                repo.count = 0;
              },
            ),
            child: NotificationBell(repository: repo),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);
    expect(find.bySemanticsLabel('通知，0 条未读'), findsWidgets);
  });
  for (final count in [0, 1, 99, 100, 128]) {
    testWidgets(
      'bell count $count preserves clickability and accessible actual count',
      (tester) async {
        final repo = _Notifications(count);
        addTearDown(repo.dispose);
        int opened = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.fieldLight(),
            home: Scaffold(
              body: FieldPageActionsScope(
                actions: FieldPageActions(
                  openTaskDetail: (_) {},
                  openJournalDetail: (_) {},
                  setJournalFace: (_) {},
                  goToBranch: (_) {},
                  openNotifications: () async {
                    opened++;
                  },
                ),
                child: NotificationBell(repository: repo),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (count == 0) {
          expect(find.text('0'), findsNothing);
        } else {
          expect(find.text(count > 99 ? '99+' : '$count'), findsOneWidget);
        }
        final button = find.byType(IconButton);
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel(RegExp('通知，$count 条未读')), findsWidgets);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(opened, 1);
      },
    );
  }
  testWidgets('默认尺寸56且未传icon时保持共享 PaperIcon 铃铛', (tester) async {
    final repo = _Notifications(0);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: Scaffold(body: NotificationBell(repository: repo)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(NotificationBell)), const Size(56, 56));
    expect(find.byType(PaperIcon), findsOneWidget);
    expect(find.byType(IconButton), findsOneWidget);
  });

  testWidgets('首页48紧凑铃铛在最大字号下容纳图标与小字且不溢出', (tester) async {
    final repo = _Notifications(0);
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.fieldLight(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: NotificationBell(
              repository: repo,
              size: 48,
              icon: const PaperIcon(PaperGlyph.bell, size: 24),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(NotificationBell)), const Size(48, 48));
    expect(find.text('通知'), findsOneWidget);
    expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
    expect(tester.takeException(), isNull);
  });
}

class _Notifications extends NotificationRepository {
  _Notifications(this.count);
  int count;
  @override
  Future<int> unreadCount() async => count;
  @override
  Future<NotificationItem> detail(int id) => throw UnimplementedError();
  @override
  Future<void> markUnread(int id) async {}
  @override
  Future<void> delete(int id) async {}
  @override
  Future<void> markRead(int id) => throw UnimplementedError();
  @override
  Future<NotificationPageData> page(
    int page, {
    NotificationInboxFilter filter = NotificationInboxFilter.all,
    NotificationCategory category = NotificationCategory.all,
    bool conditional = false,
  }) => throw UnimplementedError();
}
