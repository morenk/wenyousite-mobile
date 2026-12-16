import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/discussion_window.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_loading.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/posts/data/post_repository.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/threads/data/thread_detail_repository.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_page.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_target_utils.dart';
import '../../support/memory_pending_media_file_store.dart';
import 'thread_detail_page_test_support.dart';

class _TargetWithNextPageRepository
    extends ThreadDetailPageTestFakeThreadDetailRepository {
  _TargetWithNextPageRepository({super.postTarget, super.loadMoreFailure});

  @override
  Future<DiscussionWindow<ThreadFloorModel>> fetchFloorWindow({
    required String subthreadId,
    int? number,
    String? postId,
    String? cursor,
    int limit = 20,
    ThreadFloorOrder order = ThreadFloorOrder.oldest,
    String? authorId,
  }) async {
    final page = await super.fetchFloorWindow(
      subthreadId: subthreadId,
      number: number,
      postId: postId,
      cursor: cursor,
      limit: limit,
      order: order,
      authorId: authorId,
    );
    return DiscussionWindow(
      items: page.items,
      total: page.total,
      maxNumber: page.maxNumber,
      targetId: page.targetId,
      targetNumber: page.targetNumber,
      beforeCursor: page.beforeCursor,
      afterCursor: postId != null ? 'next-cursor' : page.afterCursor,
    );
  }
}

void registerThreadDetailPageTargetPagingCases() {
  testWidgets('慢目标请求只显示稳定骨架，完成后直接显示目标楼层', (tester) async {
    final completer = Completer<ThreadPostTargetModel>();
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      postTargetFuture: completer.future,
      sideFloors: [
        threadDetailPageTestSideFloor,
        threadDetailPageTestTargetFloor,
      ],
    );
    await tester.pumpWidget(
      threadDetailPageTestDetailApp(repository, targetPostId: 'floor-target'),
    );
    await tester.pump();
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DiscussionTargetLoading && widget.label == '正在定位目标楼层',
      ),
      findsOneWidget,
    );
    expect(find.text('主线正文').hitTestable(), findsNothing);
    expect(find.byKey(const Key('discussion-target-cover')), findsOneWidget);
    expect(
      find.byKey(const Key('thread-floor-card-floor-1')).hitTestable(),
      findsNothing,
    );

    completer.complete(
      ThreadPostTargetModel(
        requestedPostId: 'floor-target',
        threadId: 'thread-1',
        subthreadId: 'subthread-2',
        floor: threadDetailPageTestTargetFloor,
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requestedSubthreads.last, 'subthread-2');
    expect(find.text('目标楼层内容'), findsOneWidget);
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(
      find.byKey(const Key('thread-target-show-discussion')),
      findsNothing,
    );
  });

  testWidgets('切换精准坐标时不展示上一个目标缓存', (tester) async {
    final secondGate = Completer<ThreadPostTargetModel>();
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      sideFloors: [
        threadDetailPageTestSideFloor,
        threadDetailPageTestTargetFloor,
        ThreadFloorModel(
          id: 'second-target',
          floorNumber: 12,
          author: threadDetailPageTestAuthor,
          body: const ThreadBodyModel(markdown: '第二个目标楼层'),
          createdAt: threadDetailPageTestRecentFixtureTime,
          isDeleted: false,
          replyCount: 0,
          replies: const [],
        ),
      ],
      postTargetFutures: {
        'floor-target': Future.value(
          ThreadPostTargetModel(
            requestedPostId: 'floor-target',
            threadId: 'thread-1',
            subthreadId: 'subthread-2',
            floor: threadDetailPageTestTargetFloor,
          ),
        ),
        'second-target': secondGate.future,
      },
    );
    final router = GoRouter(
      initialLocation: '/threads/thread-1?post=floor-target',
      routes: [
        GoRoute(
          path: '/threads/:threadId',
          builder: (context, state) => ThreadDetailPage(
            threadId: state.pathParameters['threadId']!,
            entryTarget: ThreadDetailEntryTarget.fromQuery(
              postId: state.uri.queryParameters['post'],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryPendingMediaFileStoreOverride(),
          stickersEnabledProvider.overrideWithValue(false),
          threadDetailRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('目标楼层内容'), findsOneWidget);

    router.go('/threads/thread-1?post=second-target');
    await tester.pump();
    await tester.pump();
    expect(find.text('目标楼层内容').hitTestable(), findsNothing);
    expect(find.byKey(const Key('discussion-target-cover')), findsOneWidget);
    expect(find.byType(DiscussionTargetLoading), findsOneWidget);
    secondGate.complete(
      ThreadPostTargetModel(
        requestedPostId: 'second-target',
        threadId: 'thread-1',
        subthreadId: 'subthread-2',
        floor: ThreadFloorModel(
          id: 'second-target',
          floorNumber: 12,
          author: threadDetailPageTestAuthor,
          body: const ThreadBodyModel(markdown: '第二个目标楼层'),
          createdAt: threadDetailPageTestRecentFixtureTime,
          isDeleted: false,
          replyCount: 0,
          replies: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('第二个目标楼层'), findsOneWidget);
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(repository.targetPostIds, ['floor-target', 'second-target']);
  });

  testWidgets('重复打开同一楼层时，第二页确认失败不遮住上一页', (tester) async {
    final windows = <String, Future<ThreadPostTargetModel>>{
      'floor-1': Future.value(
        ThreadPostTargetModel(
          requestedPostId: 'floor-1',
          threadId: 'thread-1',
          subthreadId: 'subthread-1',
          floor: threadDetailPageTestMainFloor,
        ),
      ),
    };
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      postTargetFutures: windows,
    );
    const location = '/threads/thread-1?post=floor-1';
    await tester.pumpWidget(
      threadDetailPageTestDetailRouterApp(
        repository,
        initialLocation: location,
      ),
    );
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(ThreadDetailPage)));
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    final firstPosition = tester.getTopLeft(find.text('第一层内容'));
    final second = Completer<ThreadPostTargetModel>();
    windows['floor-1'] = second.future;
    unawaited(router.push<void>(location));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(repository.targetPostIds, ['floor-1', 'floor-1']);
    second.completeError(
      const ApiFailure(userMessage: '确认失败', httpStatus: 500),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discussion-target-cover')), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(tester.getTopLeft(find.text('第一层内容')), firstPosition);
    expect(repository.requestedSubthreads, ['subthread-1']);
  });

  testWidgets('旧回复入口与弹层同帧就绪，关闭弹层后继续跳转且不闪空主题', (tester) async {
    final pending = Completer<ThreadPostTargetModel>();
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      postTargetFuture: pending.future,
    );
    await tester.pumpWidget(
      threadDetailPageTestDetailRouterApp(
        repository,
        initialLocation: '/threads/thread-1?post=reply-1',
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    final context = tester.element(find.byType(ThreadDetailPage));
    tester.binding.addPostFrameCallback((_) {
      unawaited(
        showDialog<void>(
          context: context,
          builder: (context) => SimpleDialog(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('知道了'),
              ),
            ],
          ),
        ),
      );
    });
    pending.complete(
      ThreadPostTargetModel(
        requestedPostId: 'reply-1',
        threadId: 'thread-1',
        subthreadId: 'subthread-1',
        floor: threadDetailPageTestMainFloor,
        focusedReplyId: 'reply-1',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final covered = find
        .byKey(const Key('discussion-target-cover'))
        .evaluate()
        .isNotEmpty;
    expect(find.text('知道了'), findsOneWidget);
    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(find.text('thread-1/floor-1/reply-1'), findsOneWidget);
    expect(covered, isTrue);
    expect(repository.targetPostIds, ['reply-1']);
    expect(repository.requestedSubthreads, isEmpty);
  });

  testWidgets('同一主题压入两个详情页时各自保留独立子贴状态', (tester) async {
    final repository = ThreadDetailPageTestFakeThreadDetailRepository();
    final router = GoRouter(
      initialLocation: '/threads/thread-1',
      routes: [
        GoRoute(
          path: '/threads/:threadId',
          builder: (context, state) => ThreadDetailPage(
            threadId: state.pathParameters['threadId']!,
            entryTarget: ThreadDetailEntryTarget.fromQuery(
              postId: state.uri.queryParameters['post'],
              subthreadId: state.uri.queryParameters['subthread'],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryPendingMediaFileStoreOverride(),
          stickersEnabledProvider.overrideWithValue(false),
          threadDetailRepositoryProvider.overrideWithValue(repository),
          postDiscussionAuthorDirectoryProvider.overrideWithValue(
            ThreadDetailPageTestFakePostDiscussionAuthorDirectory(),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('thread-subthread-next')));
    await tester.pumpAndSettle();
    expect(find.text('支线正文'), findsOneWidget);

    unawaited(router.push<void>('/threads/thread-1'));
    await tester.pumpAndSettle();
    expect(find.text('主线正文'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('支线正文'), findsOneWidget);
    expect(repository.threadCalls, 2);
  });

  testWidgets('搜索结果切换所属子贴并在完整楼层列表定位', (tester) async {
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      postTarget: ThreadPostTargetModel(
        requestedPostId: 'floor-target',
        threadId: 'thread-1',
        subthreadId: 'subthread-2',
        floor: threadDetailPageTestTargetFloor,
      ),
    );
    await tester.pumpWidget(
      threadDetailPageTestDetailApp(repository, targetPostId: 'floor-target'),
    );
    await tester.pumpAndSettle();

    expect(find.text('目标楼层内容'), findsOneWidget);
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(
      find.byKey(const Key('thread-target-show-discussion')),
      findsNothing,
    );
    expect(repository.targetPostIds, ['floor-target']);
    expect(repository.requestedSubthreads.last, 'subthread-2');
    expect(find.byKey(const Key('thread-floor-card-floor-2')), findsWidgets);
  });

  testWidgets('精准坐标揭开完整楼层列表并保留链接坐标', (tester) async {
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      postTarget: ThreadPostTargetModel(
        requestedPostId: 'floor-target',
        threadId: 'thread-1',
        subthreadId: 'subthread-2',
        floor: threadDetailPageTestTargetFloor,
      ),
    );
    final router = GoRouter(
      initialLocation: '/threads/thread-1?post=floor-target',
      routes: [
        GoRoute(
          path: '/threads/:threadId',
          builder: (context, state) => ThreadDetailPage(
            threadId: state.pathParameters['threadId']!,
            entryTarget: ThreadDetailEntryTarget.fromQuery(
              postId: state.uri.queryParameters['post'],
              subthreadId: state.uri.queryParameters['subthread'],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryPendingMediaFileStoreOverride(),
          stickersEnabledProvider.overrideWithValue(false),
          threadDetailRepositoryProvider.overrideWithValue(repository),
          postDiscussionAuthorDirectoryProvider.overrideWithValue(
            ThreadDetailPageTestFakePostDiscussionAuthorDirectory(),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final target = find.byKey(const Key('thread-floor-card-floor-target'));
    expect(target, findsOneWidget);
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(
      find.byKey(const Key('thread-target-show-discussion')),
      findsNothing,
    );
    final firstFrameTop = tester.getTopLeft(target).dy;
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(target).dy, firstFrameTop);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['post'],
      'floor-target',
    );
    expect(repository.requestedSubthreads.last, 'subthread-2');
  });

  testWidgets('目标揭开后普通楼层预取失败只在列表内提示', (tester) async {
    final repository = _TargetWithNextPageRepository(
      postTarget: ThreadPostTargetModel(
        requestedPostId: 'floor-1',
        threadId: 'thread-1',
        subthreadId: 'subthread-1',
        floor: threadDetailPageTestMainFloor,
      ),
      loadMoreFailure: const ApiFailure(userMessage: '更多楼层加载失败。'),
    );
    await tester.pumpWidget(
      threadDetailPageTestDetailApp(repository, targetPostId: 'floor-1'),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(find.byKey(const Key('thread-floor-card-floor-1')), findsOneWidget);
    expect(find.text('更多楼层加载失败。'), findsOneWidget);
  });

  testWidgets('远端目标直接请求目标窗口并稳定揭开', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final floors = [
      for (var index = 1; index <= 20; index += 1)
        ThreadFloorModel(
          id: 'long-floor-$index',
          floorNumber: index,
          author: threadDetailPageTestAuthor,
          body: ThreadBodyModel(
            markdown: '第 $index 层的较长正文，用来确保目标一开始不在 Sliver 构建范围内。\n\n补充内容。',
          ),
          createdAt: threadDetailPageTestRecentFixtureTime,
          isDeleted: false,
          replyCount: 0,
          replies: const [],
        ),
    ];
    final targetFloor = ThreadFloorModel(
      id: 'far-target',
      floorNumber: 1000,
      author: threadDetailPageTestAuthor,
      body: const ThreadBodyModel(markdown: '远端目标楼层'),
      createdAt: threadDetailPageTestRecentFixtureTime,
      isDeleted: false,
      replyCount: 0,
      replies: const [],
    );
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      mainFloors: floors,
      nextFloors: [targetFloor],
      postTarget: ThreadPostTargetModel(
        requestedPostId: 'far-target',
        threadId: 'thread-1',
        subthreadId: 'subthread-1',
        floor: targetFloor,
      ),
    );

    await tester.pumpWidget(
      threadDetailPageTestDetailApp(repository, targetPostId: 'far-target'),
    );
    await tester.pumpAndSettle();

    final targetFinder = find.byKey(const Key('thread-floor-card-far-target'));
    expect(targetFinder, findsOneWidget);
    final targetRect = tester.getRect(targetFinder);
    expect(targetRect.bottom, greaterThan(0));
    expect(targetRect.top, lessThan(640));
    expect(
      find.byKey(const Key('thread-floor-card-long-floor-1')),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getRect(targetFinder), targetRect);
    expect(repository.requestedSubthreads, ['subthread-1']);
    expect(repository.requestedCursors, [null]);
  });

  testWidgets('发表楼层后只读目标窗口，不重复查询帖子和默认窗口', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final createdFloor = ThreadFloorModel(
      id: 'floor-created',
      floorNumber: 2,
      author: threadDetailPageTestAuthor,
      body: const ThreadBodyModel(markdown: '刚发表的楼层'),
      createdAt: DateTime.utc(2026, 8, 10, 9),
      isDeleted: false,
      replyCount: 0,
      replies: const [],
    );
    final detailRepository = ThreadDetailPageTestFakeThreadDetailRepository(
      mainFloors: [threadDetailPageTestMainFloor],
    );
    final postRepository = ThreadDetailPageTestCreatingPostRepository();
    final authorDirectory =
        ThreadDetailPageTestMutablePostDiscussionAuthorDirectory();
    final container = ProviderContainer(
      overrides: [
        memoryPendingMediaFileStoreOverride(),
        tokenStoreProvider.overrideWithValue(
          ThreadDetailPageTestMemoryTokenStore(),
        ),
        sessionRemoteProvider.overrideWithValue(
          ThreadDetailPageTestFakeSessionRemote(),
        ),
        stickersEnabledProvider.overrideWithValue(false),
        threadDetailRepositoryProvider.overrideWithValue(detailRepository),
        threadSubscriptionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadSubscriptionRepository(),
        ),
        postRepositoryProvider.overrideWithValue(postRepository),
        postDiscussionAuthorDirectoryProvider.overrideWithValue(
          authorDirectory,
        ),
      ],
    );
    addTearDown(container.dispose);
    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(threadDetailPageTestTokensFor('user-1'));
    final router = GoRouter(
      initialLocation: '/threads/thread-1',
      routes: [
        GoRoute(
          path: '/threads/:threadId',
          name: 'thread-detail',
          builder: (context, state) => ThreadDetailPage(
            threadId: state.pathParameters['threadId']!,
            entryTarget: ThreadDetailEntryTarget.fromQuery(
              postId: state.uri.queryParameters['post'],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(authorDirectory.floorCalls, 1);

    await tester.tap(find.byKey(const Key('thread-floor-compose')));
    await tester.pumpAndSettle();
    await threadDetailPageTestReplacePostComposerText(tester, '刚发表的楼层');
    detailRepository.mainFloors.add(createdFloor);
    await tester.tap(find.byKey(const Key('editor-submit')));
    await tester.pumpAndSettle();

    expect(postRepository.createInputs, hasLength(1));
    expect(postRepository.createInputs.single.parentPostId, isNull);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['post'],
      isNull,
    );
    expect(detailRepository.targetPostIds, isEmpty);
    expect(detailRepository.requestedSubthreads, [
      'subthread-1',
      'subthread-1',
    ]);
    expect(authorDirectory.floorCalls, 2);
    expect(find.text('刚发表的楼层'), findsOneWidget);
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(
      find.byKey(const Key('thread-target-show-discussion')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('楼层首屏失败展示局部错误而不是空数据', (tester) async {
    await tester.pumpWidget(
      threadDetailPageTestDetailApp(
        ThreadDetailPageTestFakeThreadDetailRepository(
          floorFailure: const ApiFailure(
            userMessage: '楼层暂时无法加载。',
            requestId: 'floors-request-id',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.text('楼层暂时无法加载。'), findsOneWidget);
    expect(find.textContaining('问题编号：floors-request-id'), findsOneWidget);
    expect(
      find.byKey(const Key('thread-detail-transient-retry')),
      findsOneWidget,
    );
    expect(find.text('还没有楼层'), findsNothing);
  });

  testWidgets('分页失败在楼层尾部展示请求 ID 与重试', (tester) async {
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      loadMoreFailure: const ApiFailure(
        userMessage: '加载更多楼层失败。',
        requestId: 'load-more-request-id',
      ),
    );
    await tester.pumpWidget(threadDetailPageTestDetailApp(repository));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();

    expect(find.text('加载更多楼层失败。'), findsOneWidget);
    expect(find.textContaining('问题编号：load-more-request-id'), findsOneWidget);
    expect(
      find.byKey(const Key('thread-detail-transient-retry')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('thread-floors-load-more')), findsNothing);
    expect(
      tester.getTopLeft(find.text('加载更多楼层失败。')).dy,
      greaterThan(tester.getTopLeft(find.text('第一层内容')).dy),
    );
  });

  testWidgets('分页新增楼层首帧直接进入最终位置且 200ms 后不再变化', (tester) async {
    final repository = ThreadDetailPageTestFakeThreadDetailRepository(
      mainFloors: [threadDetailPageTestMainFloor],
      nextFloors: [threadDetailPageTestPaginatedFloor],
    );
    final container = ProviderContainer(
      overrides: [
        memoryPendingMediaFileStoreOverride(),
        stickersEnabledProvider.overrideWithValue(false),
        threadDetailRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ThreadDetailPage(threadId: 'thread-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final addedFloor = find.byKey(const Key('thread-floor-card-floor-page'));
    await tester.scrollUntilVisible(
      addedFloor,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(addedFloor, findsOneWidget);
    final firstFrameTop = tester.getTopLeft(addedFloor).dy;
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getTopLeft(addedFloor).dy, firstFrameTop);
  });

  testWidgets('404 使用不泄露私密信息的不可见状态', (tester) async {
    await tester.pumpWidget(
      threadDetailPageTestDetailApp(
        ThreadDetailPageTestFakeThreadDetailRepository(
          threadFailure: const ApiFailure(
            userMessage: '请求没有完成，请稍后重试。',
            httpStatus: 404,
            requestId: 'missing-request-id',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('这个主题暂时不可见'), findsOneWidget);
    expect(find.textContaining('删除、设为私密'), findsOneWidget);
    expect(find.textContaining('问题编号：missing-request-id'), findsNothing);
  });

  for (final fixture in threadDetailPageTestThreadDetailViewportFixtures) {
    testWidgets('${fixture.name} 主题详情保持正文视口和贴底操作栏', (tester) async {
      threadDetailPageTestConfigureThreadDetailViewport(tester, fixture);

      await tester.pumpWidget(
        threadDetailPageTestDetailApp(
          ThreadDetailPageTestFakeThreadDetailRepository(),
          textScale: fixture.textScale,
        ),
      );
      await tester.pumpAndSettle();

      final screenSize = fixture.logicalSize;
      final bottomBar = find.byKey(const Key('thread-detail-bottom-bar'));
      final bottomBarRect = tester.getRect(bottomBar);
      final scrollRect = tester.getRect(find.byType(CustomScrollView));
      expect(tester.takeException(), isNull);
      expect(find.text('星海旅团'), findsOneWidget);
      expect(bottomBarRect.height, greaterThanOrEqualTo(48));
      expect(bottomBarRect.height, lessThan(160));
      expect(bottomBarRect.height, lessThan(screenSize.height * 0.35));
      expect(bottomBarRect.bottom, closeTo(screenSize.height, 0.2));
      expect(scrollRect.width, greaterThan(0));
      expect(scrollRect.height, greaterThan(screenSize.height * 0.3));
      expect(scrollRect.bottom, closeTo(bottomBarRect.top, 0.2));
      for (final actionKey in const [
        Key('thread-interaction-like'),
        Key('thread-floor-compose'),
      ]) {
        expect(
          bottomBarRect.contains(tester.getCenter(find.byKey(actionKey))),
          isTrue,
        );
      }
    });
  }

  for (final fixture in threadDetailPageTestThreadDetailViewportFixtures.where(
    (fixture) => threadDetailPageTestAuthenticatedViewportFixtureNames.contains(
      fixture.name,
    ),
  )) {
    testWidgets('${fixture.name} 登录态完整底栏保持全部操作可见', (tester) async {
      threadDetailPageTestConfigureThreadDetailViewport(tester, fixture);
      await tester.pumpWidget(
        await threadDetailPageTestAuthenticatedDetailApp(
          ThreadDetailPageTestFakeThreadDetailRepository(),
          userId: 'viewer-1',
          textScale: fixture.textScale,
        ),
      );
      await tester.pumpAndSettle();

      final screenSize = fixture.logicalSize;
      final bottomBarRect = tester.getRect(
        find.byKey(const Key('thread-detail-bottom-bar')),
      );
      final scrollRect = tester.getRect(find.byType(CustomScrollView));
      expect(tester.takeException(), isNull);
      expect(bottomBarRect.height, lessThan(160));
      expect(bottomBarRect.height, lessThan(screenSize.height * 0.35));
      expect(bottomBarRect.bottom, closeTo(screenSize.height, 0.2));
      expect(scrollRect.height, greaterThan(screenSize.height * 0.3));
      expect(scrollRect.bottom, closeTo(bottomBarRect.top, 0.2));
      for (final actionKey in const [
        Key('thread-interaction-like'),
        Key('thread-interaction-bookmark'),
        Key('thread-subscription-menu'),
        Key('thread-floor-compose'),
      ]) {
        expect(find.byKey(actionKey), findsOneWidget);
        expect(
          bottomBarRect.contains(tester.getCenter(find.byKey(actionKey))),
          isTrue,
        );
      }
    });
  }
}
