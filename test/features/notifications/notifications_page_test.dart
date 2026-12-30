import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_remote.dart';
import 'package:wenyousite_mobile/core/storage/token_store.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/message_center_page.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/data/direct_message_repository.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_filters.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/notifications/domain/notification_models.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  testWidgets('未读筛选沿用当前分类并能恢复查看已读', (tester) async {
    final repository = _FakeRepository(items: [_item('first')]);
    final container = await _authenticatedContainer(
      repository,
      readingAndMessages: true,
    );
    final router = _router();
    addTearDown(container.dispose);
    addTearDown(router.dispose);
    await _pumpAuthenticated(tester, container, router);
    for (final selection in ['unread-only', 'subscription', 'unread-only']) {
      await tester.tap(find.byKey(const Key('notification-filter-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('notification-filter-$selection')));
      await tester.pumpAndSettle();
    }
    expect(repository.filters.sublist(repository.filters.length - 3), [
      NotificationFilters.all.withUnreadOnly(true),
      NotificationFilters.byId('subscription').withUnreadOnly(true),
      NotificationFilters.byId('subscription'),
    ]);
  });

  testWidgets('下拉刷新期间保留通知卡、滚动位置和刷新指示器', (tester) async {
    final repository = _FakeRepository(items: [_item('stable')]);
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    final card = find.byKey(const ValueKey('notification-stable'));
    final before = tester.getRect(card);
    final previous = tester.element(card);
    final refresh = find.ancestor(
      of: card,
      matching: find.byType(RefreshIndicator),
    );
    final gate = Completer<void>();
    repository.fetchGate = gate.future;
    final count = repository.filters.length;
    final done = tester.state<RefreshIndicatorState>(refresh).show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.pump();
    expect(repository.filters.length, count + 1);
    expect(card, findsOneWidget);
    expect(tester.getRect(card), before);
    expect(tester.element(card), same(previous));
    expect(refresh, findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    await done;
    expect(tester.getRect(card), before);
  });

  testWidgets('消息栏窄屏分行显示筛选或全部已读，首条通知紧接操作栏', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    final repository = _FakeRepository(items: [_item('first')]);
    final router = _router();
    final container = await _authenticatedContainer(
      repository,
      directMessagesEnabled: true,
      directUnread: 2,
    );
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    final tabs = find.byKey(const Key('message-section-tabs'));
    expect(find.text('全部已读'), findsOneWidget);
    for (final key in [
      'notification-filter-menu',
      'notification-mark-all-read',
    ]) {
      final rect = tester.getRect(find.byKey(Key(key)).hitTestable());
      expect(rect.shortestSide, greaterThanOrEqualTo(48));
      expect(rect.top, greaterThanOrEqualTo(tester.getBottomLeft(tabs).dy));
    }
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('notification-first'))).dy,
      lessThanOrEqualTo(104),
    );
    final position = tester.getRect(tabs);
    await tester.tap(find.text('私聊 2'));
    await tester.pumpAndSettle();
    expect(tester.getRect(tabs), position);
    expect(
      find.byKey(const Key('direct-message-view-menu')).hitTestable(),
      findsOneWidget,
    );
    expect(find.byKey(const Key('notification-mark-all-read')), findsNothing);
  });

  testWidgets('同一会话切回私聊保留筛选，新会话重新从会话列表开始', (tester) async {
    final router = _router(
      initialLocation: '/notifications?section=directMessages',
    );
    final container = await _authenticatedContainer(
      _FakeRepository(),
      directMessagesEnabled: true,
    );
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    await tester.tap(find.byKey(const Key('direct-message-view-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('归档').last);
    await tester.pumpAndSettle();
    expect(find.text('暂无归档会话'), findsOneWidget);
    await tester.tap(find.text('通知'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('私聊'));
    await tester.pumpAndSettle();
    expect(find.text('暂无归档会话'), findsOneWidget);

    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(_tokens);
    await tester.pumpAndSettle();
    expect(find.text('暂无私聊会话'), findsOneWidget);
    expect(find.text('暂无归档会话'), findsNothing);
  });

  testWidgets('删空当前页但还有下一页时保留加载更多入口', (tester) async {
    final repository = _FakeRepository(items: [_item('only')], hasMore: true);
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    await _openDelete(tester, 'only');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-remove-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-only')), findsNothing);
    expect(
      find.byKey(const Key('notification-load-more')).hitTestable(),
      findsOneWidget,
    );
    expect(container.read(notificationListControllerProvider).cursor, 'opaque');
  });

  testWidgets('千条通知只构建视口附近行，末项可滚动到达', (tester) async {
    final repository = _FakeRepository(
      items: List.generate(1000, (index) => _item('lazy-$index')),
    );
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    Finder rows() => find.byWidgetPredicate(
      (widget) =>
          widget is Material &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith(
            'notification-lazy-',
          ),
    );
    expect(rows().evaluate().length, lessThan(20));
    expect(find.byKey(const ValueKey('notification-lazy-999')), findsNothing);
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
    for (var attempt = 0; attempt < 5; attempt++) {
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('notification-lazy-999')), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-lazy-0')), findsNothing);
    expect(rows().evaluate().length, lessThan(20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('游客看到安全登录引导且保留通知回跳', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [directMessagesEnabledProvider.overrideWithValue(false)],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await precacheAuthBrandMark(tester);
    expect(find.text('登录'), findsOneWidget);
    expect(find.text('注册账号'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/message_guest_320_2x.png'),
    );
    expect(find.text('消息'), findsNothing);
    expect(find.bySemanticsLabel('消息'), findsOneWidget);
    final login = find.byKey(const Key('notification-login')).hitTestable();
    expect(tester.getSize(login).shortestSide, greaterThanOrEqualTo(48));
    expect(tester.getBottomLeft(login).dy, lessThanOrEqualTo(568 - 16));
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.text('登录回跳=/notifications'), findsOneWidget);
  });

  testWidgets('游客从主题另行进入消息仍可点按返回上一级', (tester) async {
    final router = _router(initialLocation: '/threads/guest');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [directMessagesEnabledProvider.overrideWithValue(false)],
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(router.push<void>('/notifications'));
    await tester.pumpAndSettle();
    expect(find.text('登录'), findsOneWidget);
    expect(find.text('注册账号'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('主题=guest'), findsOneWidget);
  });

  testWidgets('Foundation 分类和结构化层级生效，并精确进入主楼层', (tester) async {
    final repository = _FakeRepository(items: [_item('notification-1')]);
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    expect(find.text('全部'), findsOneWidget);
    expect(find.text('互动'), findsNothing);
    expect(find.text('订阅'), findsNothing);
    expect(find.text('系统'), findsNothing);
    expect(find.byKey(const Key('notification-filter-menu')), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('回复与提及'), findsNothing);
    expect(find.textContaining('骰子猫 回复了你', findRichText: true), findsOneWidget);
    expect(find.textContaining('雾港见', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('notification-unread-summary')), findsNothing);
    final unreadDecoration =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byKey(
                      const ValueKey('notification-unread-notification-1'),
                    ),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(unreadDecoration.color, WenyouFoundationPalette.destructive);

    await tester.tap(find.byKey(const ValueKey('notification-notification-1')));
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1，帖子=post-7'), findsOneWidget);
    expect(repository.readIds, ['notification-1']);
  });

  testWidgets('结构化与普通通知正文总计最多显示四行', (tester) async {
    final repository = _FakeRepository(
      items: [
        _item('structured-long', preview: '第一行\n第二行\n第三行\n第四行\n第五行'),
        _fallbackItem('fallback-long'),
      ],
    );
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    for (final id in ['structured-long', 'fallback-long']) {
      final copy = tester.widget<Text>(
        find.byKey(ValueKey('notification-copy-$id')),
      );
      expect(copy.maxLines, 4);
      expect(copy.overflow, TextOverflow.ellipsis);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('已删除通知显示历史态且不导航、不重复标记已读', (tester) async {
    final repository = _FakeRepository(
      items: [
        _item(
          'deleted-target',
          isRead: true,
          target: const NotificationTarget(
            kind: NotificationTargetKind.none,
            state: NotificationTargetState.contentDeleted,
            deletedHint: '该评论已删除',
          ),
        ),
      ],
    );
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    expect(find.text('该评论已删除'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('notification-unread-deleted-target')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('notification-deleted-target')));
    await tester.pumpAndSettle();

    expect(find.text('该评论已删除'), findsNWidgets(2));
    expect(repository.readIds, isEmpty);
    expect(find.byKey(const Key('notification-filter-menu')), findsOneWidget);
  });

  testWidgets('消息中心主栏目与紧凑通知筛选无布局溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _FakeRepository(items: [_item('notification-1')]);
    final container = await _authenticatedContainer(
      repository,
      directMessagesEnabled: true,
      directUnread: 2,
    );
    addTearDown(container.dispose);
    const visualKey = Key('notification-tabs-visual');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const RepaintBoundary(
            key: visualKey,
            child: MessageCenterPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChoiceChip), findsNothing);
    await expectLater(
      find.byKey(visualKey),
      matchesGoldenFile('goldens/notification_tabs_360.png'),
    );
  });

  testWidgets('楼中楼通知直接进入父楼层回复页', (tester) async {
    final repository = _FakeRepository(
      items: [
        _item(
          'nested-reply',
          recipientUserId: 'subscriber-user',
          replyTargetUserId: 'target-user',
          replyTargetName: '阿忠',
          target: const NotificationTarget(
            kind: NotificationTargetKind.post,
            threadId: 'thread-1',
            postId: 'reply-9',
            parentPostId: 'floor-2',
          ),
        ),
      ],
    );
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    expect(
      find.textContaining('骰子猫 回复了阿忠', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('notification-nested-reply')));
    await tester.pumpAndSettle();
    expect(find.text('回复页=thread-1/floor-2/reply-9'), findsOneWidget);
  });

  testWidgets('私聊页签写入 URL，消息内容区可左右滑动切栏', (tester) async {
    final repository = _FakeRepository();
    final router = _router(initialLocation: '/messages');
    final container = await _authenticatedContainer(
      repository,
      directMessagesEnabled: true,
      directUnread: 4,
    );
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/notifications?section=directMessages',
    );
    expect(find.text('私聊 4'), findsOneWidget);
    expect(find.text('暂无私聊会话'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('message-section-swipe')),
      const Offset(100, 0),
    );
    await tester.pump();
    final sectionSlide = find.descendant(
      of: find.byKey(const Key('message-section-swipe')),
      matching: find.byType(SlideTransition),
    );
    expect(
      tester.widget<SlideTransition>(sectionSlide).position.value.dx,
      isNegative,
    );
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/notifications',
    );
    expect(repository.filters, [NotificationFilters.all]);

    await tester.drag(
      find.byKey(const Key('message-section-swipe')),
      const Offset(-100, 0),
    );
    await tester.pump();
    expect(
      tester.widget<SlideTransition>(sectionSlide).position.value.dx,
      isPositive,
    );
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/notifications?section=directMessages',
    );
    repository.unreadCount = 1;
    await container
        .read(notificationUnreadControllerProvider.notifier)
        .refresh();
    await tester.pumpAndSettle();
    expect(repository.filters, [NotificationFilters.all]);
  });

  testWidgets('能力关闭时非法私聊 section 回退并规范化 URL', (tester) async {
    final repository = _FakeRepository();
    final router = _router(
      initialLocation: '/notifications?section=directMessages',
    );
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    expect(
      router.routeInformationProvider.value.uri.toString(),
      '/notifications',
    );
    expect(find.text('私聊'), findsNothing);
    expect(find.text('暂无通知'), findsOneWidget);
  });

  testWidgets('更多菜单内删除通知打开确认，取消不已读或跳转', (tester) async {
    final repository = _FakeRepository(items: [_item('direct-delete')]);
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    final more = find.byKey(const Key('notification-more-direct-delete'));
    expect(more.hitTestable(), findsOneWidget);
    expect(find.text('删除通知'), findsNothing);
    expect(find.byTooltip('更多通知操作'), findsOneWidget);
    await _openDelete(tester, 'direct-delete');
    await tester.pumpAndSettle();
    expect(find.text('删除这条通知？'), findsOneWidget);
    expect(repository.removedIds, isEmpty);
    expect(repository.readIds, isEmpty);
    expect(router.routeInformationProvider.value.uri.path, '/notifications');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repository.removedIds, isEmpty);
    expect(repository.readIds, isEmpty);
    expect(more.hitTestable(), findsOneWidget);
  });

  testWidgets('通知删除在途时禁用其他行删除，结算后恢复', (tester) async {
    final removal = Completer<void>();
    final repository = _FakeRepository(
      items: [_item('pending'), _item('remaining')],
    )..removeResult = removal.future;
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    await _openDelete(tester, 'pending');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-remove-confirm')));
    await tester.pumpAndSettle();
    final remaining = find.byKey(const Key('notification-more-remaining'));
    InkWell button() => tester.widget<InkWell>(
      find.descendant(of: remaining, matching: find.byType(InkWell)),
    );
    expect(repository.removedIds, ['pending']);
    expect(button().onTap, isNull);
    expect(repository.readIds, isEmpty);
    removal.complete();
    await tester.pumpAndSettle();
    expect(button().onTap, isNotNull);
    expect(repository.removedIds, ['pending']);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark_320_2x' : 'light_360';
    testWidgets('消息候选画面 全部已读先确认全分组范围，私聊计数不变 $suffix', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(dark ? 320 : 360, 800);
      addTearDown(tester.view.reset);
      final repository = _FakeRepository(items: [_item('notice')]);
      final container = await _authenticatedContainer(
        repository,
        directMessagesEnabled: true,
        directUnread: 3,
      );
      addTearDown(container.dispose);
      const surface = Key('confirm-read-surface');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(
            key: surface,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark : AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(dark ? 2 : 1),
                  disableAnimations: dark,
                ),
                child: child!,
              ),
              home: const MessageCenterPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('notification-mark-all-read')));
      await tester.pumpAndSettle();
      expect(repository.markAllCalls, 0);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(surface),
        matchesGoldenFile('goldens/notification_read_$suffix.png'),
      );
      await tester.tap(
        find.byKey(const Key('notification-mark-all-confirm')).hitTestable(),
      );
      await tester.pumpAndSettle();
      expect(repository.markAllCalls, 1);
      expect(
        container.read(directUnreadControllerProvider).counts.unreadMessages,
        3,
      );
      expect(container.read(notificationUnreadControllerProvider).count, 0);
    });

    testWidgets('通知更多操作在窄屏两倍字号下可达 dark=$dark', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _FakeRepository(
        items: [
          _item(
            'direct-long',
            preview: '这是一条较长的通知摘要，用于核对窄屏与大字号下正文、未读标记和删除按钮互不遮挡。',
          ),
          _item('direct-read', isRead: true),
        ],
      );
      final container = await _authenticatedContainer(repository);
      addTearDown(container.dispose);
      const visualKey = Key('notification-direct-delete-visual');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const RepaintBoundary(
              key: visualKey,
              child: MessageCenterPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final remove = find.byKey(const Key('notification-more-direct-long'));
      expect(remove.hitTestable(), findsOneWidget);
      expect(tester.getSize(remove).shortestSide, greaterThanOrEqualTo(44));
      expect(
        find.descendant(of: remove, matching: find.byTooltip('更多通知操作')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      final tone = dark ? 'dark' : 'light';
      await expectLater(
        find.byKey(visualKey),
        matchesGoldenFile('goldens/notification_delete_${tone}_320_2x.png'),
      );
      await _openDelete(tester, 'direct-long');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('notification-remove-confirm')).hitTestable(),
        findsOneWidget,
      );
      expect(repository.removedIds, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('确认全部已读时登录会话改变，旧对话框不能写入新账号', (tester) async {
    final repository = _FakeRepository(items: [_item('notice')]);
    final container = await _authenticatedContainer(repository);
    final router = _router();
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);
    await tester.tap(find.byKey(const Key('notification-mark-all-read')));
    await tester.pumpAndSettle();
    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(_tokens);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-mark-all-confirm')));
    await tester.pumpAndSettle();
    expect(repository.markAllCalls, 0);
    expect(container.read(notificationUnreadControllerProvider).count, 1);
  });

  testWidgets('分类切换、全局全部已读和删除确认均可操作', (tester) async {
    final repository = _FakeRepository(
      items: [_item('notification-1', isRead: true)],
      unreadCount: 3,
    );
    final router = _router();
    final container = await _authenticatedContainer(repository);
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await _pumpAuthenticated(tester, container, router);

    await tester.tap(find.byKey(const Key('notification-filter-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-filter-subscription')));
    await tester.pumpAndSettle();
    expect(repository.filters.last, NotificationFilters.byId('subscription'));

    expect(find.byKey(const Key('notification-mark-all-read')), findsOneWidget);
    await tester.tap(find.byKey(const Key('notification-mark-all-read')));
    await tester.pumpAndSettle();
    expect(repository.markAllCalls, 0);
    expect(find.text('所有通知标为已读？'), findsOneWidget);
    expect(find.text('含所有分组，不影响私聊和消息请求。'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repository.markAllCalls, 0);
    await tester.tap(find.byKey(const Key('notification-mark-all-read')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notification-mark-all-confirm')));
    await tester.pumpAndSettle();
    expect(repository.markAllCalls, 1);

    await _openDelete(tester, 'notification-1');
    await tester.pumpAndSettle();
    expect(find.text('删除这条通知？'), findsOneWidget);
    expect(find.text('删除后无法恢复。'), findsOneWidget);
    expect(repository.removedIds, isEmpty);
    await tester.tap(find.byKey(const Key('notification-remove-confirm')));
    await tester.pumpAndSettle();
    expect(repository.removedIds, ['notification-1']);
  });
}

Future<void> _openDelete(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(Key('notification-more-$id')));
  await tester.pumpAndSettle();
  expect(find.text('删除通知').hitTestable(), findsOneWidget);
  await tester.tap(find.byKey(Key('notification-remove-$id')));
}

Future<void> _pumpAuthenticated(
  WidgetTester tester,
  ProviderContainer container,
  GoRouter router,
) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

GoRouter _router({String initialLocation = '/notifications'}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/notifications',
        builder: (_, state) => MessageCenterPage(
          requestedSection: state.uri.queryParameters['section'],
        ),
      ),
      GoRoute(
        path: '/messages',
        redirect: (_, _) => '/notifications?section=directMessages',
      ),
      GoRoute(
        path: '/auth/login',
        name: 'login',
        builder: (_, state) => Scaffold(
          body: Text('登录回跳=${state.uri.queryParameters['returnTo']}'),
        ),
      ),
      GoRoute(
        path: '/threads/:threadId',
        builder: (_, state) => Scaffold(
          body: Text(
            '主题=${state.pathParameters['threadId']}，帖子=${state.uri.queryParameters['post']}',
          ),
        ),
      ),
      GoRoute(
        path: '/threads/:threadId/posts/:postId/replies',
        builder: (_, state) => Scaffold(
          body: Text(
            '回复页=${state.pathParameters['threadId']}/${state.pathParameters['postId']}/${state.uri.queryParameters['post']}',
          ),
        ),
      ),
    ],
  );
}

Future<ProviderContainer> _authenticatedContainer(
  NotificationRepository repository, {
  bool directMessagesEnabled = false,
  bool readingAndMessages = false,
  int directUnread = 0,
}) async {
  final directRepository = _FakeDirectMessageRepository(directUnread);
  final container = ProviderContainer(
    overrides: [
      appCapabilitiesProvider.overrideWithValue(
        AppCapabilities(readingAndMessages: readingAndMessages),
      ),
      directMessagesEnabledProvider.overrideWithValue(directMessagesEnabled),
      directMessageRepositoryProvider.overrideWithValue(directRepository),
      directUnreadControllerProvider.overrideWith((ref) {
        final controller = DirectUnreadController(
          directRepository,
          autoStart: false,
        );
        controller.refresh();
        return controller;
      }),
      tokenStoreProvider.overrideWithValue(_MemoryTokenStore()),
      sessionRemoteProvider.overrideWithValue(_FakeSessionRemote()),
      notificationRepositoryProvider.overrideWithValue(repository),
      notificationUnreadControllerProvider.overrideWith((ref) {
        final controller = NotificationUnreadController(
          repository,
          autoStart: false,
        );
        controller.refresh();
        return controller;
      }),
    ],
  );
  await container
      .read(sessionControllerProvider.notifier)
      .authenticate(_tokens);
  return container;
}

class _FakeRepository implements NotificationRepository {
  _FakeRepository({
    this.items = const [],
    int? unreadCount,
    this.hasMore = false,
  }) : unreadCount = unreadCount ?? items.where((item) => !item.isRead).length;

  final List<NotificationListItem> items;
  final bool hasMore;
  int unreadCount;
  final List<NotificationFilter> filters = [];
  final List<String> readIds = [];
  final List<String> removedIds = [];
  int markAllCalls = 0;
  Future<void>? removeResult;
  Future<void>? fetchGate;

  @override
  Future<CursorPage<NotificationListItem>> fetchPage({
    NotificationFilter filter = NotificationFilters.all,
    String? cursor,
  }) async {
    filters.add(filter);
    if (fetchGate != null) await fetchGate;
    return CursorPage(
      items: items,
      hasMore: hasMore,
      cursor: hasMore ? 'opaque' : null,
    );
  }

  @override
  Future<int> fetchUnreadCount() async => unreadCount;

  @override
  Future<void> markAllRead() async {
    markAllCalls += 1;
    unreadCount = 0;
  }

  @override
  Future<void> remove(String id) async {
    removedIds.add(id);
    await removeResult;
    if (items.any((item) => item.id == id && !item.isRead) && unreadCount > 0) {
      unreadCount--;
    }
  }

  @override
  Future<void> setReadStatus(String id, {required bool isRead}) async {
    readIds.add(id);
    if (isRead && unreadCount > 0) unreadCount--;
  }
}

NotificationListItem _item(
  String id, {
  bool isRead = false,
  String recipientUserId = 'viewer-user',
  String replyTargetUserId = 'viewer-user',
  String replyTargetName = '当前用户',
  NotificationTarget target = const NotificationTarget(
    kind: NotificationTargetKind.post,
    threadId: 'thread-1',
    postId: 'post-7',
  ),
  String preview = '雾港见',
}) {
  return NotificationListItem(
    id: id,
    recipientUserId: recipientUserId,
    kind: NotificationKind.reply,
    content: '旧文案',
    payload: NotificationPayload(
      action: 'reply',
      actorName: '骰子猫',
      replyTargetUserId: replyTargetUserId,
      replyTargetName: replyTargetName,
      preview: preview,
    ),
    target: target,
    actor: const NotificationActor(id: 'actor-1', username: '骰子猫', level: 4),
    isRead: isRead,
    createdAt: DateTime.now(),
  );
}

NotificationListItem _fallbackItem(String id) {
  return NotificationListItem(
    id: id,
    recipientUserId: 'viewer-user',
    kind: NotificationKind.system,
    content: '第一行\n第二行\n第三行\n第四行\n第五行',
    target: const NotificationTarget(kind: NotificationTargetKind.none),
    isRead: false,
    createdAt: DateTime.now(),
  );
}

class _FakeDirectMessageRepository implements DirectMessageRepository {
  const _FakeDirectMessageRepository(this.unread);

  final int unread;

  @override
  Future<DirectUnreadCounts> fetchUnreadCounts() async =>
      DirectUnreadCounts(unreadMessages: unread, pendingRequests: 0);

  @override
  Future<CursorPage<DirectConversation>> fetchConversations({
    required DirectConversationView view,
    String? cursor,
    int limit = 20,
  }) async => const CursorPage(items: [], hasMore: false);

  @override
  Future<DirectConversationStart> createConversation({
    required String recipientId,
    required DirectMessageDraft draft,
  }) => throw UnimplementedError();

  @override
  Future<DirectConversation> fetchConversation(String conversationId) =>
      throw UnimplementedError();

  @override
  Future<CursorPage<DirectMessage>> fetchMessages({
    required String conversationId,
    String? cursor,
    String? after,
    String? fromMessageId,
    int limit = 30,
  }) => throw UnimplementedError();

  @override
  Future<DirectConversationLookup> findByUser(String userId) =>
      throw UnimplementedError();

  @override
  Future<DirectConversation> handleRequest({
    required String conversationId,
    required bool accept,
  }) => throw UnimplementedError();

  @override
  Future<void> markRead({
    required String conversationId,
    required String throughMessageId,
  }) => throw UnimplementedError();

  @override
  Future<DirectRecallResult> recall(String messageId) =>
      throw UnimplementedError();

  @override
  Future<DirectMessage> sendMessage({
    required String conversationId,
    required DirectMessageDraft draft,
  }) => throw UnimplementedError();

  @override
  Future<DirectConversation> setArchived({
    required String conversationId,
    required bool archived,
  }) => throw UnimplementedError();
}

const _tokens = SessionTokens(
  accessToken: 'access-token',
  refreshToken: 'refresh-token',
);

class _MemoryTokenStore implements TokenStore {
  SessionTokens? value;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<SessionTokens?> read() async => value;

  @override
  Future<void> write(SessionTokens tokens) async => value = tokens;
}

class _FakeSessionRemote implements SessionRemote {
  @override
  Future<void> logout(SessionTokens tokens) async {}

  @override
  Future<SessionTokens> refresh(String refreshToken) async => _tokens;
}
