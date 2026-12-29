import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/wenyou_app.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/app_shell/application/mobile_update_notice_ports.dart';
import 'package:wenyousite_mobile/features/app_shell/application/startup_controller.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/data/direct_message_repository.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_repository_ports.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_filters.dart';
import 'package:wenyousite_mobile/features/notifications/data/notification_repository.dart';
import 'package:wenyousite_mobile/features/notifications/domain/notification_models.dart';
import 'package:wenyousite_mobile/features/social/data/thread_interaction_repository.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_detail_repository.dart';
import 'package:wenyousite_mobile/features/users/application/user_repository_ports.dart';
import 'package:wenyousite_mobile/features/wallet/data/wallet_repository.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';

import '../../app_shell_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../direct_messages/direct_conversation_page_test_support.dart';
import '../moments/moment_pages_test_support.dart';
import '../threads/thread_detail_page_test_support.dart';
import '../users/me_page_test_support.dart';
import 'mobile_update_notice_test_support.dart';

const _surface = Key('main-tabs-surface');
Widget _testApp({_Notifications? notifications, _Inbox? inbox}) =>
    ProviderScope(
      overrides: [
        threadDetailRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadDetailRepository(),
        ),
        threadInteractionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadInteractionRepository(),
        ),
        threadSubscriptionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadSubscriptionRepository(),
        ),
        mobileUpdateNoticeStoreProvider.overrideWithValue(MemoryNoticeStore()),
        metaRepositoryProvider.overrideWithValue(
          AppShellTestCompatibleMetaRepository(),
        ),
        tokenStoreProvider.overrideWithValue(
          AppShellTestMemoryTokenStore(appShellTestTokens),
        ),
        sessionRemoteProvider.overrideWithValue(
          AppShellTestFakeSessionRemote(),
        ),
        homeRepositoryProvider.overrideWithValue(_Home()),
        momentRepositoryProvider.overrideWithValue(_Moments()),
        notificationRepositoryProvider.overrideWithValue(
          notifications ?? _Notifications(),
        ),
        directMessagesEnabledProvider.overrideWithValue(true),
        directMessageRepositoryProvider.overrideWithValue(inbox ?? _Inbox()),
        directConversationControllerProvider.overrideWith(
          (ref, id) => DirectConversationController(
            id,
            ref.read(directMessageRepositoryProvider),
            pollInterval: Duration.zero,
          ),
        ),
        meProfileRepositoryProvider.overrideWithValue(
          AppShellTestFakeMeProfileRepository(),
        ),
        publicUserRepositoryProvider.overrideWithValue(
          MePageTestFakePublicUserRepository(),
        ),
        walletRepositoryProvider.overrideWithValue(_Wallet()),
        stickersEnabledProvider.overrideWithValue(true),
      ],
      child: const RepaintBoundary(key: _surface, child: WenyouApp()),
    );

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final (notices, messages, requests, expected) in [
    (0, 0, 0, null),
    (2, 0, 0, null),
    (2, 1, 1, null),
    (0, 1, 0, DirectConversationView.inbox),
    (0, 1, 2, DirectConversationView.inbox),
    (0, 0, 2, DirectConversationView.requests),
  ]) {
    testWidgets('底栏首次进入消息按通知 $notices、私聊 $messages、请求 $requests 落位', (
      tester,
    ) async {
      final inbox = _Inbox()
        ..counts = DirectUnreadCounts(
          unreadMessages: messages,
          pendingRequests: requests,
        );
      final noticesRepo = _Notifications(unreadCount: notices);
      await tester.pumpWidget(
        _testApp(notifications: noticesRepo, inbox: inbox),
      );
      await tester.pumpAndSettle();
      await _selectTab(tester, '消息');
      expect(inbox.lastView, expected);
      expect(noticesRepo.reads, expected == null ? 1 : 0);
      if (expected == DirectConversationView.requests) {
        expect(find.text('请求 2'), findsOneWidget);
        expect(find.text('请求 · 请求 2'), findsNothing);
      }
    });
  }

  testWidgets('私聊通知深链和明确选择优先于相反的未读计数', (tester) async {
    final inbox = _Inbox()
      ..counts = const DirectUnreadCounts(
        unreadMessages: 0,
        pendingRequests: 0,
      );
    await tester.pumpWidget(_testApp(inbox: inbox));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
    router.go('/notifications?section=directMessages');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('direct-message-view-menu')), findsOneWidget);
    await _selectTab(tester, '首页');
    await _selectTab(tester, '消息');
    expect(find.byKey(const Key('direct-message-view-menu')), findsOneWidget);
    expect(router.state.uri.queryParameters['section'], 'directMessages');
  });

  testWidgets('通知未读查询尚未完成时按默认进入，迟到的零不会改栏', (tester) async {
    final notices = _Notifications(unreadCount: 0);
    final gate = notices.holdUnread = Completer<void>();
    await tester.pumpWidget(_testApp(notifications: notices));
    await tester.pumpAndSettle();
    await _selectTab(tester, '消息');
    expect(find.byKey(const Key('notification-filter-menu')), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification-filter-menu')), findsOneWidget);
    await _selectTab(tester, '首页');
    await _selectTab(tester, '消息');
    expect(find.byKey(const Key('notification-filter-menu')), findsOneWidget);
  });

  testWidgets('明确选择后重按底栏、轮询和跨分支返回都保留请求列表', (tester) async {
    final inbox = _Inbox();
    await tester.pumpWidget(_testApp(inbox: inbox));
    await tester.pumpAndSettle();
    await _selectTab(tester, '消息');
    await tester.tap(find.textContaining('私聊').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('direct-message-view-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('direct-message-view-requests')));
    await tester.pumpAndSettle();
    inbox.counts = const DirectUnreadCounts(
      unreadMessages: 0,
      pendingRequests: 0,
    );
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('请求'), findsOneWidget);
    await _selectTab(tester, '消息');
    expect(find.text('请求'), findsOneWidget);
    await _selectTab(tester, '首页');
    await _selectTab(tester, '消息');
    expect(find.text('请求'), findsOneWidget);
  });

  testWidgets('先访问动态和消息再切夜间，前台和缓存列表都不残留浅色底', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();
    Future<void> select(String name) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(name),
        ),
      );
      await tester.pumpAndSettle();
    }

    void check(String key, Color color) {
      final surface = find
          .descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(ColoredBox),
          )
          .first;
      expect(tester.widget<ColoredBox>(surface).color, color, reason: key);
    }

    await select('动态');
    check('moment-feed-swipe', WenyouThemeTokens.light.softPanel);
    await select('消息');
    check('message-section-swipe', WenyouThemeTokens.light.softPanel);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    check('message-section-swipe', WenyouThemeTokens.dark.background);
    await select('动态');
    check('moment-feed-swipe', WenyouThemeTokens.dark.background);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    check('moment-feed-swipe', WenyouThemeTokens.light.softPanel);
    await select('消息');
    check('message-section-swipe', WenyouThemeTokens.light.softPanel);
  });

  testWidgets('切回底栏消息和回前台时保留通知卡片，慢请求之间不闪回占位', (tester) async {
    final notifications = _Notifications();
    await tester.pumpWidget(_testApp(notifications: notifications));
    await tester.pumpAndSettle();
    final nav = find.byType(NavigationBar);
    Future<void> select(String name) async {
      await tester.tap(find.descendant(of: nav, matching: find.text(name)));
      await tester.pumpAndSettle();
    }

    await select('消息');
    final card = find.byKey(const ValueKey('notification-晚风'));
    final row = tester.element(card);
    await select('首页');
    final slow = notifications.hold = Completer<void>();
    final before = notifications.reads;
    await select('消息');
    expect(notifications.reads, before + 1);
    expect(tester.element(card), same(row));
    expect(TickerMode.valuesOf(row).enabled, isTrue);
    slow.complete();
    await tester.pumpAndSettle();
    final resumed = notifications.hold = Completer<void>();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(notifications.reads, before + 2);
    expect(tester.element(card), same(row));
    resumed.complete();
    await tester.pumpAndSettle();
    expect(tester.element(card), same(row));
    expect(tester.takeException(), isNull);
  });

  testWidgets('从其他底栏切回私聊，角标和列表合并一轮回读', (tester) async {
    final inbox = _Inbox();
    await tester.pumpWidget(_testApp(inbox: inbox));
    await tester.pumpAndSettle();
    Future<void> select(String name) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(name),
        ),
      );
      await tester.pumpAndSettle();
    }

    await select('消息');
    await tester.tap(find.textContaining('私聊').first);
    await tester.pumpAndSettle();
    await select('首页');
    final reads = inbox.reads;
    await select('消息');
    expect(
      find.byKey(const ValueKey('direct-conversation-conversation-1')),
      findsOneWidget,
    );
    expect(inbox.reads, reads + 1);
  });

  testWidgets('主栏里的帖子、动态、通知和私聊都从各自卡片打开，返回保留列表', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_testApp());
    await tester.pumpAndSettle();
    final nav = find.byType(NavigationBar);
    Future<void> openTab(String label) async {
      await tester.tap(find.descendant(of: nav, matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    Future<void> checkCard(String key, {String? tap}) async {
      final card = find.byKey(ValueKey(key));
      expect(card, findsOneWidget);
      final bounds = tester.getRect(card);

      await tester.tap(tap == null ? card : find.byKey(ValueKey(tap)));
      await tester.pump();
      await tester.pump();
      expect(find.byType(WenyouCardTransition), findsOneWidget, reason: key);
      final transition = tester.widget<WenyouCardTransition>(
        find.byType(WenyouCardTransition),
      );
      expect(transition.origin.bounds, bounds, reason: key);

      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pump();

      await tester.pumpAndSettle();
      expect(tester.getRect(card), bounds);
      expect(find.byType(WenyouCardTransition), findsNothing);
      expect(tester.takeException(), isNull);
    }

    await checkCard('home-thread-thread-1');
    await openTab('动态');
    await checkCard('moment-card-moment-1', tap: 'moment-open-moment-1');
    await openTab('消息');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    await checkCard('notification-晚风');
    final original = tester.element(
      find.byKey(const ValueKey('notification-晚风')),
    );
    expect(TickerMode.valuesOf(original).enabled, isTrue);
    await tester.tap(find.textContaining('私聊').first);
    await tester.pumpAndSettle();
    expect(original.mounted, isTrue);
    expect(TickerMode.valuesOf(original).enabled, isFalse);
    await checkCard('direct-conversation-conversation-1');
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('message-section-tabs')),
        matching: find.textContaining('通知'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.element(find.byKey(const ValueKey('notification-晚风'))),
      same(original),
    );
    expect(TickerMode.valuesOf(original).enabled, isTrue);
  });

  for (final largeText in [false, true]) {
    final width = largeText ? 320.0 : 360.0;
    testWidgets('四个主栏切换保留安全区、筛选和发布入口 ${width.toInt()}dp', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      const safe = FakeViewPadding(top: 24, bottom: 16);
      tester.view.viewPadding = safe;
      tester.view.padding = safe;
      tester.platformDispatcher.textScaleFactorTestValue = largeText ? 2 : 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(_testApp());
      await tester.pumpAndSettle();
      final mark = find.byKey(const Key('home-brand-mark'));
      final image = tester.widget<Image>(
        find.descendant(of: mark, matching: find.byType(Image)),
      );
      await tester.runAsync(
        () => precacheImage(image.image, tester.element(mark)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final nav = find.byType(NavigationBar);
      final bottom = tester.getRect(nav);
      Future<void> checkPage(String page, String control) async {
        final action = find.byKey(Key(control));
        expect(action.hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(action).dy, greaterThanOrEqualTo(safe.top));
        expect(tester.getRect(nav), bottom);
        expect(
          find.descendant(of: nav, matching: find.text('发布')).hitTestable(),
          findsOneWidget,
        );
        final size = largeText ? '320_2x' : '360';
        await expectLater(
          find.byKey(_surface),
          matchesGoldenFile('goldens/main_tabs_${page}_$size.png'),
        );
      }

      Future<void> openTab(String label) async {
        await tester.tap(find.descendant(of: nav, matching: find.text(label)));
        await tester.pumpAndSettle();
      }

      await checkPage('home', 'home-open-search');
      for (final name in ['全部', '演绎', '国策', '安科']) {
        expect(find.text(name).hitTestable(), findsOneWidget);
      }
      await tester.tap(find.text('国策'));
      await tester.pumpAndSettle();
      await openTab('动态');
      await checkPage('moments', 'moment-open-search');
      await openTab('消息');
      await checkPage('messages', 'notification-filter-menu');
      await openTab('我的');
      await checkPage('me', 'me-open-settings');
      await openTab('首页');
      expect(find.text('海上的来信'), findsOneWidget);
      expect(find.text('星海旅团'), findsNothing);
    });
  }
}

Future<void> _selectTab(WidgetTester tester, String name) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(name)),
  );
  await tester.pumpAndSettle();
}

class _Home extends AppShellTestEmptyHomeRepository {
  @override
  Future<List<ThreadCategory>> fetchCategories({bool refresh = false}) async =>
      const [
        ThreadCategory(id: '1', slug: 'DEDUCTION', name: '演绎', sortOrder: 1),
        ThreadCategory(id: '2', slug: 'NATION', name: '国策', sortOrder: 2),
        ThreadCategory(id: '3', slug: 'ANKE', name: '安科', sortOrder: 3),
      ];

  @override
  Future<CursorPage<ThreadFeedCardModel>> fetchThreads({
    required HomeFeedQuery query,
    String? cursor,
    int limit = 20,
  }) async {
    final items = [
      for (final (slug, title, author, preview, tag, count) in [
        (
          'DEDUCTION',
          '星海旅团',
          '晚风',
          '旧航路尽头的信号灯熄灭了。出发前，每个人都收到一封写着自己名字的信。',
          '太空歌剧',
          26,
        ),
        ('NATION', '海上的来信', '远山', '两国相约，在春天的第一天交换使节。第一封国书已经送到了港口。', '架空历史', 12),
        ('ANKE', '骰子决定今天的旅途', '骰子猫', '前方是山间小路和沿河的旧车站，来掷骰决定下一站。', '旅行', 8),
        ('DEDUCTION', '雾中邮局', '小雨', '在只接受明信片的邮局，寻找失散多年的朋友。', '日常', 6),
      ])
        if (query.categorySlug == null || query.categorySlug == slug)
          ThreadFeedCardModel(
            id: title == '星海旅团' ? 'thread-1' : title,
            title: title,
            categorySlug: slug,
            status: ThreadFeedStatus.recruiting,
            ownerName: author,
            ownerLevel: 3,
            memberCount: 5,
            playerCount: 3,
            postCount: count,
            preview: preview,
            lastActivityAt: DateTime.now().subtract(
              Duration(hours: 28 - count),
            ),
            tags: [ThreadFeedTag(id: tag, name: tag)],
          ),
    ];
    return CursorPage(items: items, hasMore: false);
  }
}

class _Moments extends MomentPagesTestPageRepository {
  @override
  Future<MomentDetail> fetchDetail(String momentId) async => MomentDetail(
    card: momentPagesTestCard(title: '今天读到的好句子'),
    content: '街灯一盏接着一盏亮起来，好像有人在夜里缓慢地翻书。',
    images: const [],
    version: 1,
    canEdit: false,
    canDelete: false,
  );

  @override
  Future<CursorPage<MomentCard>> fetchFeed({
    required MomentFeedMode mode,
    String? cursor,
    int limit = 20,
  }) async => CursorPage(
    items: [
      momentPagesTestCard(title: '今天读到的好句子'),
      momentPagesTestCard(
        id: '2',
        title: '分享一张角色名片',
        theme: MomentTextCoverTheme.rose,
      ),
      momentPagesTestCard(
        id: '3',
        title: '雨后的小灵感',
        theme: MomentTextCoverTheme.amber,
      ),
      momentPagesTestCard(
        id: '4',
        title: '新故事的开头',
        theme: MomentTextCoverTheme.lilac,
      ),
    ],
    hasMore: false,
  );
}

class _Notifications extends AppShellTestEmptyNotificationRepository {
  _Notifications({super.unreadCount = 2});
  Completer<void>? hold;
  Completer<void>? holdUnread;
  int reads = 0;

  @override
  Future<int> fetchUnreadCount() async {
    await holdUnread?.future;
    return unreadCount;
  }

  @override
  Future<CursorPage<NotificationListItem>> fetchPage({
    NotificationFilter filter = NotificationFilters.all,
    String? cursor,
  }) async {
    reads++;
    if (hold != null) await hold!.future;
    return CursorPage(
      items: [
        for (final (name, preview) in [('晚风', '明天在港口见。'), ('远山', '我也想加入这次旅行。')])
          NotificationListItem(
            id: name,
            recipientUserId: 'user-1',
            kind: NotificationKind.reply,
            content: preview,
            payload: NotificationPayload(
              action: 'reply',
              actorName: name,
              replyTargetUserId: 'user-1',
              replyTargetName: '温柔测试员',
              preview: preview,
            ),
            target: const NotificationTarget(
              kind: NotificationTargetKind.post,
              threadId: 'thread-1',
              postId: 'post-7',
            ),
            actor: NotificationActor(id: name, username: name, level: 4),
            isRead: false,
            createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
          ),
      ],
      hasMore: false,
    );
  }
}

class _Inbox extends DirectConversationPageTestFakeRepository {
  int reads = 0;
  DirectConversationView? lastView;
  DirectUnreadCounts counts = const DirectUnreadCounts(
    unreadMessages: 1,
    pendingRequests: 0,
  );
  @override
  Future<CursorPage<DirectConversation>> fetchConversations({
    required DirectConversationView view,
    String? cursor,
    int limit = 20,
  }) async {
    reads++;
    lastView = view;
    return CursorPage(items: [conversation], hasMore: false);
  }

  @override
  Future<DirectUnreadCounts> fetchUnreadCounts() async => counts;
}

class _Wallet extends AppShellTestNoopWalletRepository {
  @override
  Future<WalletSummary> fetchWallet() =>
      MePageTestFakeWalletRepository().fetchWallet();
}
