import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/application/background_online_reminders.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/app_shell/application/background_online_poller.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/message_center_page.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_copy.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_navigation.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_page.dart';

import '../../support/deterministic_test_fonts.dart';
import '../threads/thread_detail_page_test_support.dart';
import 'notification_delivery_harness.dart';

const _body = '请于周六晚八点到主题帖报名。';
// 取自 Backend d9c343b 的隔离即时投递，纯文本里含三个换行和两个反斜线。
const _legacyBody = '原文 ![方案](https://example.invalid/a.png)\n\n\nC:\\notes\\*';
const _longBody = '第一行\n第二行\n第三行\n第四行\n第五行\n活动结束时间以主题帖为准。';
const _title = '星海旅团招募';
const _threadId = 'thread-1';
const _copy = Key('notification-copy-n1');
const _toggle = Key('notification-expand-n1');
const _unread = Key('notification-unread-n1');
const _more = Key('notification-more-n1');

void main() {
  setUpAll(loadDeterministicTestFonts);

  test('管理通知经生成客户端、仓库与文案投影后保留标题、正文和主题目标', () async {
    final inbox = NotificationDeliveryInbox([
      _notification(title: '  $_title  ', threadId: _threadId),
      _notification(id: 'n2', title: {'bad': '脏数据'}),
      _notification(id: 'n3', title: null),
      _notification(id: 'n4', title: _body),
      _notification(id: 'n5', title: ' \t '),
      _notification(id: 'n6', type: 'level_up'),
      _notification(id: 'n7', payload: {'schemaVersion': 1}),
      _notification(
        id: 'n8',
        payload: {'schemaVersion': 1, 'title': _title, 'campaignId': false},
      ),
    ]);
    final items = (await inbox.repository.fetchPage()).items;
    expect(items, hasLength(8));
    expect(notificationTargetLocation(items.first.target), '/threads/thread-1');
    expect(formatNotificationCopy(items.first).plainText, '$_title\n$_body');
    for (final item in items.skip(1).take(6)) {
      expect(formatNotificationCopy(item).plainText, _body);
    }
    expect(formatNotificationCopy(items.last).plainText, '$_title\n$_body');
    expect(inbox.requests, hasLength(1));
  });

  test('未识别的目标、失效旧坐标或不合法主题编号都不能拼成可跳转地址', () async {
    final inbox = NotificationDeliveryInbox([
      _notification(threadId: 'old-id', targetState: 'NO_TARGET'),
      _notification(threadId: 'old-id', targetState: 'CONTENT_DELETED'),
      _notification(threadId: ''),
      _notification(threadId: '  '),
      _notification(threadId: '..'),
      _notification(threadId: 'https://example.invalid/'),
      _notification(payload: {'schemaVersion': 1, 'threadId': 'bad-id'})
        ..['threadId'] = 'legacy',
    ]);
    final items = (await inbox.repository.fetchPage()).items;
    for (final item in items) {
      expect(notificationTargetLocation(item.target), isNull);
    }
  });

  test('清空坐标的失效站务通知提示主题帖不可用，未知来源不从事件键猜测', () async {
    const deleted = 'CONTENT_DELETED';
    final inbox = NotificationDeliveryInbox([
      _notification(targetState: deleted, title: null),
      _notification(
        targetState: deleted,
        payload: {'schemaVersion': 1, 'title': _title},
      ),
      _notification(targetState: deleted, payload: {'schemaVersion': 1}),
      _notification(targetState: deleted, type: 'reply'),
      _notification(targetState: deleted)..['postId'] = 'p1',
    ]);
    final items = (await inbox.repository.fetchPage()).items;
    expect(items.map((item) => item.target.deletedHint), [
      '主题帖不可用',
      '主题帖不可用',
      '该内容已删除或不可访问',
      '该内容已删除或不可访问',
      '该内容已删除',
    ]);
    expect(items.every((item) => item.isRead && !item.target.canOpen), isTrue);
  });

  test('异常标题降级不掩盖其余必填字段错误', () async {
    final inbox = NotificationDeliveryInbox([
      _notification(title: 12)..remove('target'),
    ]);
    await expectLater(inbox.repository.fetchPage(), throwsA(isA<ApiFailure>()));
    expect(inbox.requests, hasLength(1));
  });

  test('站务标题和正文按纯文本保留路径、标点和换行，不把正文地址作为目标', () async {
    const title = r'维护说明 [资料] \_ 目录';
    const body = '第一步\\_\\*\n\n\n第二步 ![截图](https://example.invalid/a.png)';
    final inbox = NotificationDeliveryInbox([
      _notification(title: title, content: body),
    ]);
    final item = (await inbox.repository.fetchPage()).items.single;
    expect(formatNotificationCopy(item).plainText, '$title\n$body');
    expect(notificationTargetLocation(item.target), isNull);
  });

  testWidgets('无标题旧站务保留图片语法、连续空行和路径，只标记已读', (tester) async {
    final inbox = NotificationDeliveryInbox([
      _notification(content: _legacyBody, payload: {'schemaVersion': 1}),
    ]);
    await inbox.open(tester, size: const Size(320, 720), textScale: 2);
    expect(find.text(_legacyBody), findsOneWidget);
    expect(find.text('查看主题帖'), findsNothing);
    await tester.tap(find.byKey(_copy));
    await tester.pumpAndSettle();
    final body = tester.widget<Text>(find.byKey(_copy));
    expect(body.data, _legacyBody);
    expect(body.maxLines, isNull);
    expect(find.byType(MessageCenterPage), findsOneWidget);
    expect(inbox.writes.single.data, {'isRead': true});
  });

  test('标题为空、空白或损坏也不把站务正文当图片摘要', () async {
    const body = '![方案](https://example.invalid/a.png)';
    final inbox = NotificationDeliveryInbox([
      _notification(title: null, content: body),
      _notification(id: 'n2', title: '  ', content: body),
      _notification(id: 'n3', title: ['坏数据'], content: body),
    ]);
    final page = await inbox.repository.fetchPage();
    expect(page.items, hasLength(3));
    for (final item in page.items) {
      expect(formatNotificationCopy(item).plainText, body);
    }
    expect(inbox.requests, hasLength(1));
  });

  test('Android 单条提醒各自显示标题和摘要，私有文案不写入点击载荷', () async {
    final inbox = NotificationDeliveryInbox([]);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final poller = BackgroundOnlinePoller(
      inbox.repository,
      container.read(directMessageRepositoryProvider),
    );
    await poller.ensureBaseline(includeDirectMessages: false);
    inbox.items.add(_notification(threadId: _threadId));
    final delivery = await poller.poll(includeDirectMessages: false);
    final alert = delivery!.alerts.single;
    expect(alert.title, _title);
    expect(alert.body, _body);
    expect(alert.payload, isNot(contains(_title)));
    expect(alert.payload, isNot(contains(_body)));
    final target = BackgroundNotificationPayload.tryParse(alert.payload)!;
    expect(target.location, '/threads/thread-1');
    expect(target.notificationId, 'n1');
    expect(target.recipientId, 'viewer-1');
    expect(delivery.commit(), isTrue);
    inbox.items[0] = _notification(title: '更正', threadId: _threadId);
    final changed = await poller.poll(includeDirectMessages: false);
    expect(changed!.alerts.single.title, '更正');
    expect(changed.commit(), isTrue);

    inbox.items
      ..clear()
      ..add(_notification(id: 'n2', title: _body))
      ..add(_notification(id: 'n3', title: null))
      ..add(_notification(id: 'n4', targetState: 'CONTENT_DELETED'));
    final more = await poller.poll(includeDirectMessages: false);
    expect(more!.alerts, hasLength(2));
    expect(more.alerts.first.title, _body);
    expect(more.alerts.first.body, isEmpty);
    expect(more.alerts.last.title, '温油站');
    expect(more.alerts.last.body, _body);
    expect(
      BackgroundNotificationPayload.tryParse(
        more.alerts.first.payload,
      )!.location,
      '/notifications',
    );
    expect(more.commit(), isTrue);
    inbox.items
      ..clear()
      ..add(_notification(id: 'n5', title: null, content: _legacyBody))
      ..add(
        _notification(
          id: 'n6',
          title: '注意 ![图](https://example.invalid/b.png)',
          content: _legacyBody,
        ),
      );
    final privateAlerts = (await poller.poll(
      includeDirectMessages: false,
    ))!.alerts;
    expect(privateAlerts.map((item) => item.title), ['温油站', '注意']);
    for (final item in privateAlerts) {
      expect(item.body, contains('原文'));
      expect(item.body, isNot(contains('example.invalid')));
      expect(item.payload, isNot(contains('原文')));
    }
  });

  testWidgets('停留在空通知页时未读轮询发现新消息，保留筛选并直达主题帖', (tester) async {
    final inbox = NotificationDeliveryInbox([])..unread = 0;
    final router = await inbox.open(tester, useAppShell: true);
    expect(find.text('暂无通知'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notification-filter-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-filter-system')));
    await tester.pumpAndSettle();
    expect(find.text('这个分类暂无通知'), findsOneWidget);
    final before = inbox.listReads.length;
    inbox.items.add(_notification(threadId: _threadId));
    inbox.unread = 1;
    // 直接走应用壳的前台节拍，不由测试触发列表加载或手动发送已读。
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsOneWidget);
    expect(find.text(_body), findsOneWidget);
    expect(inbox.listReads, hasLength(before + 1));
    expect(inbox.listReads.last.queryParameters['type'], contains('system'));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(inbox.listReads, hasLength(before + 1));
    inbox.unread = 0;
    await tester.tap(find.text('查看主题帖'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ThreadDetailPage>(find.byType(ThreadDetailPage)).threadId,
      _threadId,
    );
    expect(inbox.writes.single.method, 'PATCH');
    inbox.items.single['isRead'] = true;
    inbox.items.insert(0, _notification(id: 'n2', title: '看帖时收到的消息'));
    inbox.unread = 1;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(inbox.listReads, hasLength(before + 1));
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(_unread), findsNothing);
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('看帖时收到的消息'), findsOneWidget);
    expect(find.byKey(_unread), findsNothing);
    expect(inbox.listReads, hasLength(before + 2));
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(inbox.listReads, hasLength(before + 2));
  });

  testWidgets('前台新通知回读不清空旧内容，切号后拒绝迟到的上一账号列表', (tester) async {
    final inbox = NotificationDeliveryInbox([_notification(title: '原有通知')]);
    await inbox.open(tester);
    final gate = Completer<void>();
    inbox.holdNextList = gate.future;
    inbox.items.insert(0, _notification(id: 'new', title: '上个账号的新通知'));
    inbox.unread = 2;
    await inbox.pollUnread(tester);
    expect(inbox.holdNextList, isNull);
    expect(find.text('原有通知'), findsOneWidget);
    expect(find.text('上个账号的新通知'), findsNothing);
    inbox.items
      ..clear()
      ..add(
        _notification(id: 'other', title: '新账号的通知')..['userId'] = 'viewer-2',
      );
    inbox.unread = 1;
    await inbox.container
        .read(sessionControllerProvider.notifier)
        .authenticate(threadDetailPageTestTokensFor('viewer-2'));
    await tester.pump();
    expect(find.text('原有通知'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('新账号的通知'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('新账号的通知'), findsOneWidget);
    expect(find.text('上个账号的新通知'), findsNothing);
    expect(find.text('原有通知'), findsNothing);
    expect(inbox.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('列表滚动、切入后台或已进入详情时不因角标增加而重载', (tester) async {
    final inbox = NotificationDeliveryInbox([
      for (var i = 0; i < 15; i++)
        _notification(id: 'item-$i', title: '原通知$i', threadId: _threadId),
    ])..unread = 15;
    await inbox.open(tester);
    final before = inbox.listReads.length;
    final scroll = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    scroll.jumpTo(300);
    await tester.pumpAndSettle();
    inbox.unread = 16;
    await inbox.pollUnread(tester);
    expect(scroll.pixels, 300);
    expect(inbox.listReads, hasLength(before));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    await inbox.pollUnread(tester);
    expect(inbox.listReads, hasLength(before + 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    try {
      inbox.unread = 17;
      await inbox.pollUnread(tester);
      expect(inbox.listReads, hasLength(before + 1));
    } finally {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
    await tester.pumpAndSettle();
    inbox.unread = 16;
    await tester.tap(find.text('原通知0'));
    await tester.pumpAndSettle();
    expect(find.byType(ThreadDetailPage), findsOneWidget);
    inbox.unread = 17;
    await inbox.pollUnread(tester);
    expect(inbox.listReads, hasLength(before + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('隔离投递原样经消息中心直达主题，返回已读并可独立删除', (tester) async {
    const id = 'c000000000000000000000001';
    const viewer = 'c000000000000000000000002';
    const destination = 'c000000000000000000000004';
    const title = '维护安排';
    const body = '评论与私聊将在维护结束后恢复。\n请保存尚未提交的内容。';
    final fixture =
        jsonDecode(
              File(
                'test/fixtures/admin-delivery-consumer.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final inbox = NotificationDeliveryInbox([
      fixture['notification']! as Map<String, Object?>,
    ]);
    final item = (await tester.runAsync(
      () => inbox.repository.fetchPage(),
    ))!.items.single;
    expect(item.recipientUserId, viewer);
    expect(item.content, body);
    expect(notificationTargetLocation(item.target), '/threads/$destination');
    final router = await inbox.open(
      tester,
      accountId: viewer,
      detail: ThreadDetailModel(
        id: destination,
        title: '站点维护进度',
        owner: threadDetailPageTestAuthor,
        status: ThreadDetailStatus.recruiting,
        isPrivate: false,
        isPinned: true,
        viewCount: 1,
        likeCount: 0,
        tipTotal: '0',
        memberCount: 1,
        playerCount: 0,
        postCount: 1,
        tags: const [],
        subthreads: threadDetailPageTestDetail.subthreads,
        defaultSubthreadId: 'subthread-1',
        createdAt: DateTime.utc(2026, 12, 15),
        updatedAt: DateTime.utc(2026, 12, 15),
      ),
    );
    final unread = find.byKey(const Key('notification-unread-$id'));
    expect(unread, findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(find.text(body), findsOneWidget);
    expect(find.text('站点维护进度'), findsNothing);
    expect(find.text('查看主题帖'), findsOneWidget);
    final reader = tester.getSemantics(
      find.byKey(const Key('notification-$id')),
    );
    expect(reader.hint, '查看主题帖');
    expect(reader.label, startsWith('未读通知：$title\n$body'));
    expect(title.allMatches(reader.label), hasLength(1));
    expect(body.allMatches(reader.label), hasLength(1));
    expect(find.byTooltip('更多通知操作'), findsOneWidget);
    expect(find.byKey(const Key('notification-expand-$id')), findsNothing);
    await tester.tap(find.text(body));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ThreadDetailPage>(find.byType(ThreadDetailPage)).threadId,
      destination,
    );
    expect(find.text('站点维护进度'), findsWidgets);
    expect(inbox.writes.single.method, 'PATCH');
    expect(inbox.writes.single.path, '/api/v1/notifications/$id');
    expect(inbox.writes.single.data, {'isRead': true});
    router.pop();
    await tester.pumpAndSettle();
    expect(unread, findsNothing);
    expect(
      tester.getSemantics(find.byKey(const Key('notification-$id'))).label,
      startsWith('已读通知：$title'),
    );
    expect(find.text(title), findsOneWidget);
    expect(find.text(body), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-more-$id')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('删除通知'), findsOneWidget);
    await tester.tap(find.byKey(const Key('notification-remove-$id')));
    await tester.pumpAndSettle();
    expect(inbox.writes, hasLength(1));
    await tester.tap(find.byKey(const Key('notification-remove-confirm')));
    await tester.pumpAndSettle();
    expect(inbox.writes.last.method, 'DELETE');
    expect(inbox.writes.last.path, '/api/v1/notifications/$id');
    expect(inbox.writes, hasLength(2));
    expect(find.text(title), findsNothing);
    expect(find.byType(ThreadDetailPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('全部和系统分类都有标题，原地展开长通知后仍可直达主题且只标记一次', (tester) async {
    final inbox = NotificationDeliveryInbox([
      _notification(threadId: _threadId, content: _longBody),
    ]);
    await inbox.open(tester);
    expect(find.text(_title), findsOneWidget);
    await tester.tap(find.byKey(const Key('notification-filter-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-filter-system')));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsOneWidget);
    expect(
      inbox.requests
          .where((e) => e.path == '/api/v1/notifications')
          .last
          .queryParameters['type'],
      contains('system'),
    );
    await tester.tap(find.byKey(_toggle));
    await tester.pumpAndSettle();
    expect(find.byType(MessageCenterPage), findsOneWidget);
    expect(find.text(_longBody), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(_copy)).maxLines, isNull);
    expect(find.byKey(_unread), findsNothing);
    expect(inbox.writes.single.method, 'PATCH');
    await tester.tap(find.text('查看主题帖'));
    await tester.pumpAndSettle();
    expect(find.byType(ThreadDetailPage), findsOneWidget);
    expect(inbox.writes, hasLength(1));
  });

  testWidgets('无目标旧通知可展开全文，已失效通知保留标题和正文且无跳转', (tester) async {
    final inbox = NotificationDeliveryInbox([
      _notification(title: null, content: _longBody),
      _notification(id: 'n2', targetState: 'CONTENT_DELETED'),
    ]);
    await inbox.open(tester);
    expect(find.text(_title), findsOneWidget);
    expect(find.text('主题帖不可用'), findsOneWidget);
    expect(find.text('查看主题帖'), findsNothing);
    await tester.tap(find.text(_title));
    await tester.pumpAndSettle();
    expect(find.byType(ThreadDetailPage), findsNothing);
    expect(find.text('主题帖不可用'), findsOneWidget);
    expect(inbox.writes, isEmpty);
    await tester.tap(find.byKey(_copy));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(_copy)).maxLines, isNull);
    expect(find.byType(MessageCenterPage), findsOneWidget);
    expect(inbox.writes.single.path, '/api/v1/notifications/n1');
    await tester.tap(find.byKey(_toggle));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(_copy)).maxLines, 4);
    expect(inbox.writes, hasLength(1));
  });

  for (final status in [403, 404]) {
    testWidgets('收到后主题变为不可访问 $status 时，详情不泄露缓存且能返回通知', (tester) async {
      final inbox = NotificationDeliveryInbox([
        _notification(threadId: _threadId),
      ]);
      final router = await inbox.open(
        tester,
        threadFailure: ApiFailure(userMessage: '不可访问', httpStatus: status),
      );
      await tester.tap(find.byKey(_copy));
      await tester.pumpAndSettle();
      expect(
        find.text(status == 404 ? '这个主题暂时不可见' : '主题详情加载失败'),
        findsOneWidget,
      );
      expect(find.text('星海旅团'), findsNothing);
      expect(find.byKey(const Key('thread-floor-compose')), findsNothing);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(_unread), findsNothing);
      expect(inbox.writes.single.method, 'PATCH');
      expect(tester.takeException(), isNull);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('窄屏两倍字号可读长标题全文、正文，展开收起和删除热区独立 dark=$dark', (tester) async {
      final maxTitle = '🧭新资料' * 15;
      final maxBody = '🌸12345678\n' * 99 + '0123456789';
      expect(maxTitle.runes, hasLength(60));
      expect(maxBody.runes, hasLength(1000));
      final inbox = NotificationDeliveryInbox([
        _notification(title: maxTitle, content: maxBody, threadId: _threadId),
      ]);
      final router = await inbox.open(
        tester,
        dark: dark,
        size: const Size(320, 720),
        textScale: 2,
      );
      final toggle = find.byKey(_toggle);
      expect(
        tester.getSize(find.byKey(_more)).shortestSide,
        greaterThanOrEqualTo(WenyouFoundationMobile.minimumTouchTarget),
      );
      expect(
        tester.getSize(toggle).shortestSide,
        greaterThanOrEqualTo(WenyouFoundationMobile.minimumTouchTarget),
      );
      expect(find.byTooltip('更多通知操作'), findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(_copy)).maxLines, isNull);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('notification-title-n1')))
            .maxLines,
        isNull,
      );
      expect(find.byType(ThreadDetailPage), findsNothing);
      final target = find.text('查看主题帖');
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      expect(target.hitTestable(), findsOneWidget);
      expect(find.text(maxBody), findsOneWidget);
      expect(find.text(maxTitle), findsOneWidget);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ThreadDetailPage>(find.byType(ThreadDetailPage)).threadId,
        _threadId,
      );
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(_unread), findsNothing);
      expect(tester.widget<Text>(find.byKey(_copy)).maxLines, isNull);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.byKey(_copy)).maxLines, isNotNull);
      expect(inbox.writes, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('同文案和仅有标题的系统通知不会再显示重复正文或图片占位', (tester) async {
    final inbox = NotificationDeliveryInbox([
      _notification(title: '  $_title  ', content: _title),
      _notification(id: 'n2', title: '新活动', content: null),
    ]);
    await inbox.open(tester);
    expect(find.text(_title), findsOneWidget);
    expect(find.text('新活动'), findsOneWidget);
    expect(find.text('（图片内容）'), findsNothing);
    expect(find.text('查看主题帖'), findsNothing);
    expect(find.byKey(_toggle), findsNothing);
  });
}

Map<String, Object?> _notification({
  String id = 'n1',
  String type = 'system',
  Object? title = _title,
  String? content = _body,
  String? threadId,
  String? targetState,
  Map<String, Object?>? payload,
}) => {
  'id': id,
  'userId': 'viewer-1',
  'type': type,
  'content': content,
  'payload':
      payload ??
      {'schemaVersion': 1, 'title': title, 'campaignId': 'campaign-1'},
  'eventKey': 'campaign:$id',
  'isRead': false,
  'createdAt': DateTime.now().toUtc().toIso8601String(),
  'threadId': threadId,
  'target': {
    'kind': threadId == null ? 'none' : 'thread',
    'state': targetState ?? (threadId == null ? 'NO_TARGET' : 'ACTIVE'),
    'threadId': threadId,
  },
};
