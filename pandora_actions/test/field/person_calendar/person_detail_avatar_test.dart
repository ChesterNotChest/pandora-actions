import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/core/avatar/user_avatar.dart';
import 'package:pandora_actions/field/features/calendar/calendar_metrics.dart';

import '../../support/avatar_test_support.dart';
import 'support/person_calendar_support.dart';

class _GatedAvatarRepository extends FakeAvatarRepository {
  Completer<void>? gate;

  @override
  Future<Uint8List?> read(String userId, {bool refresh = false}) async {
    final Completer<void>? pending = gate;
    if (pending != null) await pending.future;
    return super.read(userId, refresh: refresh);
  }
}

void main() {
  testWidgets('人员详情已有头像槽使用统一头像组件并保留文字回退', (tester) async {
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
    );

    final Finder slot = find.byKey(const Key('person-detail-avatar'));
    expect(slot, findsOneWidget);
    expect(tester.widget(slot), isA<UserAvatar>());
    expect(
      find.byKey(const Key('person-detail-avatar-initial')),
      findsOneWidget,
    );
    expect(find.text('张'), findsOneWidget);
    expect(find.byKey(const Key('person-detail-name')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('人员详情从统一认证端口显示真实头像', (tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      data: <String, Uint8List?>{'77': testAvatarPng()},
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      avatarRepository: avatars,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('person-detail-avatar')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('person-detail-avatar-initial')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('详情真实头像加载时姓名与职位保持原数据', (tester) async {
    final FakeAvatarRepository avatars = FakeAvatarRepository(
      data: <String, Uint8List?>{'77': testAvatarPng()},
    );
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      avatarRepository: avatars,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('person-detail-avatar')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-name'))).data,
      '张三',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('person-detail-position'))).data,
      '员工',
    );
    expect(avatars.readIds, contains('77:cached'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('头像加载、成功、失败三态下日历任务与滚动布局不变', (tester) async {
    final _GatedAvatarRepository avatars = _GatedAvatarRepository();
    avatars.gate = Completer<void>();
    await pumpPersonCalendar(
      tester,
      tasks: targetTasks(),
      journals: FakePersonJournalRepository(),
      avatarRepository: avatars,
    );

    final Finder card = find.byKey(const Key('person-calendar-card'));
    final Finder taskBar = find.byKey(
      CalendarKeys.monthTaskBar('t-1', targetToday),
    );
    final ScrollableState scroll = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byKey(CalendarKeys.monthGrid),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final Rect loadingCard = tester.getRect(card);
    final Rect loadingTask = tester.getRect(taskBar);
    final double loadingOffset = scroll.position.pixels;
    expect(
      find.byKey(const Key('person-detail-avatar-initial')),
      findsOneWidget,
    );

    // 读取成功：真实图片替换文字回退，外壳和任务布局不动。
    avatars.data['77'] = testAvatarPng();
    avatars.gate!.complete();
    avatars.gate = null;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('person-detail-avatar')),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );
    expect(tester.getRect(card), loadingCard);
    expect(tester.getRect(taskBar), loadingTask);
    expect(scroll.position.pixels, loadingOffset);

    // 读取失败：回退文字重新出现，布局与滚动位置仍不变。
    avatars.readError = StateError('头像读取失败');
    avatars.invalidate('77');
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('person-detail-avatar-initial')),
      findsOneWidget,
    );
    expect(tester.getRect(card), loadingCard);
    expect(tester.getRect(taskBar), loadingTask);
    expect(scroll.position.pixels, loadingOffset);
    expect(tester.takeException(), isNull);
  });
}
