import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/data/direct_message_repository.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_messages_page.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/foundation_icon_finder.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final dark in [false, true]) {
    for (final narrow in [false, true]) {
      final suffix =
          '${dark ? 'dark' : 'light'}_${narrow ? '320_2x' : '360_1x'}';
      testWidgets('私聊列表轻表面 $suffix', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(narrow ? 320 : 360, 800);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        const visualKey = Key('direct-list-soft-surface');
        await tester.pumpWidget(
          ProviderScope(
            overrides: _overrides(_FakeRepository()),
            child: MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(narrow ? 2 : 1)),
                child: child!,
              ),
              home: const RepaintBoundary(
                key: visualKey,
                child: DirectMessagesPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('direct-messages-load-more')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byKey(visualKey),
          matchesGoldenFile('goldens/direct_list_soft_$suffix.png'),
        );
      });
    }
  }

  testWidgets('私信中心展示三类列表、精简预览并进入稳定会话路由', (tester) async {
    final repository = _FakeRepository();
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('direct-messages-unread-summary')),
      findsNothing,
    );
    expect(find.text('小油'), findsOneWidget);
    expect(find.text('你好'), findsOneWidget);
    expect(findFoundationIcon(WenyouIconIds.navigationNext), findsNothing);
    final unreadBadge = tester.widget<Badge>(
      find.descendant(
        of: find.byKey(
          const ValueKey('direct-conversation-unread-conversation-1'),
        ),
        matching: find.byType(Badge),
      ),
    );
    expect(unreadBadge.backgroundColor, WenyouFoundationPalette.destructive);
    expect(unreadBadge.textColor, WenyouFoundationPalette.onDestructive);
    expect(unreadBadge.largeSize, WenyouElementContract.unreadCountHeight);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('会话 · 请求 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('direct-message-view-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('direct-message-view-requests')));
    await tester.pumpAndSettle();
    expect(repository.views.last, DirectConversationView.requests);
    expect(find.text('想和你聊聊'), findsOneWidget);
    expect(find.text('[消息请求] 想和你聊聊'), findsNothing);

    await tester.tap(
      find.byKey(const ValueKey('direct-conversation-request-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('会话=request-1'), findsOneWidget);
  });

  testWidgets('从会话卡片返回只刷新一次列表，独立未读轮询仍能更新', (tester) async {
    final repository = _FakeRepository();
    final container = ProviderContainer(overrides: _overrides(repository));
    addTearDown(container.dispose);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('小油'));
    await tester.pumpAndSettle();
    expect(find.text('会话=conversation-1'), findsOneWidget);
    repository.views.clear();
    repository.unreadCount = 0;
    router.pop();
    await tester.pumpAndSettle();
    expect(repository.views, [DirectConversationView.inbox]);
    expect(find.text('2'), findsNothing);

    repository.unreadCount = 3;
    await container.read(directUnreadControllerProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(repository.views.length, 2);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('下拉后先翻页，稍后返回的同轮未读数不会把已加载会话挤掉', (tester) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DirectMessagesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    repository.views.clear();
    final badge = repository.holdUnread = Completer<void>();
    final pull = tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pump();
    await tester.tap(find.byKey(const Key('direct-messages-load-more')));
    await tester.pumpAndSettle();
    expect(find.text('第二位用户'), findsOneWidget);

    badge.complete();
    await pull;
    await tester.pumpAndSettle();
    expect(find.text('第二位用户'), findsOneWidget);
    expect(repository.views.length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未读总数刷新后同步会话列表，显示具体未读会话', (tester) async {
    final repository = _FakeRepository(unreadCount: 0);
    final container = ProviderContainer(overrides: _overrides(repository));
    addTearDown(container.dispose);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('direct-conversation-unread-conversation-1')),
      findsNothing,
    );

    repository.unreadCount = 3;
    await container.read(directUnreadControllerProvider.notifier).refresh();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('direct-conversation-unread-conversation-1')),
      findsOneWidget,
    );
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('返回已访问的私聊页签时重新读取会话未读数', (tester) async {
    final repository = _FakeRepository(unreadCount: 0);
    var active = false;
    late StateSetter update;
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MaterialApp(
              theme: AppTheme.light,
              home: DirectMessagesPage(active: active),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    repository.unreadCount = 2;
    update(() => active = true);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('direct-conversation-unread-conversation-1')),
      findsOneWidget,
    );
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('私聊轮询发起后滚离顶部，慢响应不替换正在阅读的会话', (tester) async {
    final repository = _FakeRepository()..longList = true;
    final container = ProviderContainer(overrides: _overrides(repository));
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DirectMessagesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = directConversationListControllerProvider(
      DirectConversationView.inbox,
    );
    final unread = container.read(directUnreadControllerProvider.notifier);
    final slow = repository.holdList = Completer<void>();
    repository.longList = false;
    await unread.refresh();
    await tester.pump();
    expect(container.read(list).isRefreshing, isTrue);
    expect(find.text('小油'), findsOneWidget);
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    position.jumpTo(360);
    await tester.pump();
    slow.complete();
    await tester.pumpAndSettle();
    expect(position.pixels, 360);
    expect(container.read(list).isRefreshing, isFalse);
    expect(container.read(list).items.length, 21);
    final before = repository.views.length;
    await unread.refresh();
    await tester.pumpAndSettle();
    expect(repository.views.length, before);
    expect(position.pixels, 360);
    position.jumpTo(0);
    await tester.pumpAndSettle();
    await unread.refresh();
    await tester.pumpAndSettle();
    expect(container.read(list).items.length, 1);
  });

  testWidgets('刷新失败保留列表，重试重新读取第一页而非下一页', (tester) async {
    final repository = _FakeRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DirectMessagesPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    repository.failRefreshOnce = true;
    repository.unreadCount = 5;
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(find.text('小油'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('direct-messages-refresh-retry')));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
    expect(find.text('第二位用户'), findsNothing);
    expect(find.byKey(const Key('direct-messages-load-more')), findsOneWidget);
  });

  testWidgets('分页失败保留既有会话和请求 ID并可原位重试', (tester) async {
    final repository = _FakeRepository(failLoadMoreOnce: true);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('direct-messages-load-more')));
    await tester.pumpAndSettle();
    expect(find.text('小油'), findsOneWidget);
    expect(find.textContaining('问题编号：list-more-request'), findsOneWidget);

    await tester.tap(find.byKey(const Key('direct-messages-load-more-retry')));
    await tester.pumpAndSettle();
    expect(find.text('第二位用户'), findsOneWidget);
  });

  testWidgets('会话列表的最后消息最多显示四行并省略其余内容', (tester) async {
    final repository = _FakeRepository(
      firstPreview: '第一行\n第二行\n第三行\n第四行\n第五行不会完整显示',
    );
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(repository),
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final preview = tester.widget<Text>(
      find.byKey(const ValueKey('direct-conversation-preview-conversation-1')),
    );
    expect(preview.maxLines, 4);
    expect(preview.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 360.0, 400.0, 600.0]) {
    testWidgets('$width dp 私信中心无布局溢出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _FakeRepository();
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: _overrides(repository),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('未覆盖未读控制器时能力覆盖仍使用同一 Riverpod 容器', (tester) async {
    final repository = _FakeRepository();
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          directMessagesEnabledProvider.overrideWithValue(true),
          directMessageRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

List<Override> _overrides(_FakeRepository repository) {
  return [
    authenticatedViewerProvider.overrideWithValue(true),
    directMessagesEnabledProvider.overrideWithValue(true),
    directMessageRepositoryProvider.overrideWithValue(repository),
    directUnreadControllerProvider.overrideWith((ref) {
      final controller = DirectUnreadController(repository, autoStart: false);
      controller.refresh();
      return controller;
    }),
  ];
}

GoRouter _router() {
  return GoRouter(
    initialLocation: '/messages',
    routes: [
      GoRoute(path: '/messages', builder: (_, _) => const DirectMessagesPage()),
      GoRoute(
        path: '/messages/:conversationId',
        name: 'direct-conversation',
        builder: (_, state) => Scaffold(
          body: Text('会话=${state.pathParameters['conversationId']}'),
        ),
      ),
    ],
  );
}

class _FakeRepository implements DirectMessageRepository {
  _FakeRepository({
    this.failLoadMoreOnce = false,
    this.firstPreview = '你好',
    this.unreadCount = 2,
  });

  bool failLoadMoreOnce;
  bool failRefreshOnce = false;
  bool longList = false;
  Completer<void>? holdList;
  final String firstPreview;
  int unreadCount;
  Completer<void>? holdUnread;
  final List<DirectConversationView> views = [];

  @override
  Future<CursorPage<DirectConversation>> fetchConversations({
    required DirectConversationView view,
    String? cursor,
    int limit = 20,
  }) async {
    views.add(view);
    if (holdList != null) await holdList!.future;
    if (cursor == null && failRefreshOnce) {
      failRefreshOnce = false;
      throw const ApiFailure(userMessage: '刷新失败');
    }
    if (cursor != null && failLoadMoreOnce) {
      failLoadMoreOnce = false;
      throw const ApiFailure(
        userMessage: '更多会话加载失败',
        requestId: 'list-more-request',
      );
    }
    if (view == DirectConversationView.requests) {
      return CursorPage(items: [_requestConversation()], hasMore: false);
    }
    if (view == DirectConversationView.archived) {
      return const CursorPage(items: [], hasMore: false);
    }
    if (cursor != null) {
      return CursorPage(
        items: [_acceptedConversation(id: 'conversation-2', name: '第二位用户')],
        hasMore: false,
      );
    }
    return CursorPage(
      items: [
        _acceptedConversation(content: firstPreview, unreadCount: unreadCount),
        if (longList)
          for (var i = 0; i < 20; i++)
            _acceptedConversation(id: 'other-$i', name: '读者 $i'),
      ],
      cursor: 'conversation-1',
      hasMore: true,
    );
  }

  @override
  Future<DirectUnreadCounts> fetchUnreadCounts() async {
    if (holdUnread != null) await holdUnread!.future;
    return DirectUnreadCounts(unreadMessages: unreadCount, pendingRequests: 1);
  }

  @override
  Future<DirectConversationLookup> findByUser(String userId) =>
      throw UnimplementedError();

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
  Future<DirectMessage> sendMessage({
    required String conversationId,
    required DirectMessageDraft draft,
  }) => throw UnimplementedError();

  @override
  Future<DirectConversation> handleRequest({
    required String conversationId,
    required bool accept,
  }) => throw UnimplementedError();

  @override
  Future<DirectConversation> setArchived({
    required String conversationId,
    required bool archived,
  }) => throw UnimplementedError();

  @override
  Future<void> markRead({
    required String conversationId,
    required String throughMessageId,
  }) => throw UnimplementedError();

  @override
  Future<DirectRecallResult> recall(String messageId) =>
      throw UnimplementedError();
}

final _now = DateTime.now().subtract(const Duration(minutes: 1));

DirectConversation _acceptedConversation({
  String id = 'conversation-1',
  String name = '小油',
  String content = '你好',
  int? unreadCount,
}) {
  return DirectConversation(
    id: id,
    status: DirectConversationStatus.accepted,
    requestDirection: DirectRequestDirection.none,
    otherUser: DirectMessageUser(
      id: 'user-$id',
      username: name,
      isDeactivated: false,
    ),
    lastMessage: DirectMessagePreview(
      id: 'message-$id',
      senderId: 'user-1',
      content: content,
      hasImage: false,
      hasSticker: false,
      isRecalled: false,
      createdAt: _now,
    ),
    unreadCount: unreadCount ?? (id == 'conversation-1' ? 2 : 0),
    lastMessageAt: _now,
    createdAt: _now,
    canSend: true,
    canAccept: false,
    canDecline: false,
    isBlocked: false,
  );
}

DirectConversation _requestConversation() {
  return DirectConversation(
    id: 'request-1',
    status: DirectConversationStatus.pending,
    requestDirection: DirectRequestDirection.incoming,
    otherUser: const DirectMessageUser(
      id: 'request-user',
      username: '请求用户',
      isDeactivated: false,
    ),
    lastMessage: DirectMessagePreview(
      id: 'request-message',
      senderId: 'request-user',
      content: '想和你聊聊',
      hasImage: false,
      hasSticker: false,
      isRecalled: false,
      createdAt: _now,
    ),
    unreadCount: 0,
    lastMessageAt: _now,
    createdAt: _now,
    canSend: false,
    canAccept: true,
    canDecline: true,
    isBlocked: false,
  );
}
