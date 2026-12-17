import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/wenyou_app.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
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
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/users/application/user_repository_ports.dart';
import 'package:wenyousite_mobile/features/wallet/data/wallet_repository.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';

import '../../app_shell_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../moments/moment_pages_test_support.dart';
import '../users/me_page_test_support.dart';
import 'mobile_update_notice_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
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
      const surface = Key('main-tabs-surface');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mobileUpdateNoticeStoreProvider.overrideWithValue(
              MemoryNoticeStore(),
            ),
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
            notificationRepositoryProvider.overrideWithValue(_Notifications()),
            directMessagesEnabledProvider.overrideWithValue(true),
            directMessageRepositoryProvider.overrideWithValue(_Inbox()),
            meProfileRepositoryProvider.overrideWithValue(
              AppShellTestFakeMeProfileRepository(),
            ),
            publicUserRepositoryProvider.overrideWithValue(
              MePageTestFakePublicUserRepository(),
            ),
            walletRepositoryProvider.overrideWithValue(_Wallet()),
            stickersEnabledProvider.overrideWithValue(true),
          ],
          child: const RepaintBoundary(key: surface, child: WenyouApp()),
        ),
      );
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
          find.byKey(surface),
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
            id: title,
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
  _Notifications() : super(unreadCount: 2);

  @override
  Future<CursorPage<NotificationListItem>> fetchPage({
    NotificationFilter filter = NotificationFilters.all,
    String? cursor,
  }) async => CursorPage(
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

class _Inbox extends Fake implements DirectMessageRepository {
  @override
  Future<DirectUnreadCounts> fetchUnreadCounts() async =>
      const DirectUnreadCounts(unreadMessages: 1, pendingRequests: 0);
}

class _Wallet extends AppShellTestNoopWalletRepository {
  @override
  Future<WalletSummary> fetchWallet() =>
      MePageTestFakeWalletRepository().fetchWallet();
}
