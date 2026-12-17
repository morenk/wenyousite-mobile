import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_replies_page.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_page.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_target_utils.dart';

import '../../support/deterministic_test_fonts.dart';
import '../posts/post_replies_page_discussion_fixtures.dart';
import 'thread_detail_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('主题页发表楼中楼后不等待统计即可直达，并能回到原来的楼层', (tester) async {
    final threads = _SlowMetadata();
    final posts = PostRepliesPageTestFakePostRepository(
      onFetchPost: (id) async => _item(id),
      onCreate: (input) async => _item('reply-1'),
      initialReplies: [],
    );
    final container = await postRepliesPageTestPostContainer(
      posts,
      userId: 'user-1',
      extraOverrides: [
        threadDetailRepositoryProvider.overrideWithValue(threads),
        threadSubscriptionRepositoryProvider.overrideWithValue(
          ThreadDetailPageTestFakeThreadSubscriptionRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final router = _router('/threads/thread-1');
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final floor = find.text('第一层内容');
    await tester.ensureVisible(floor);
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(floor);
    await tester.tap(floor);
    await tester.pumpAndSettle();
    await threadDetailPageTestReplacePostComposerText(tester, '回复正文');
    await tester.tap(find.byKey(const Key('editor-submit')));
    await tester.pumpAndSettle();
    expect(posts.createInputs, hasLength(1));
    expect(posts.createInputs.single.parentPostId, 'floor-1');
    expect(threads.metadataRequested, isTrue);
    expect(threads.targetPostIds, isEmpty);
    expect(find.byType(PostRepliesPage), findsOneWidget);
    expect(find.text('回复正文').hitTestable(), findsOneWidget);
    threads.metadata.complete(threadDetailPageTestDetail);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(floor), position);
    expect(threads.requestedSubthreads, ['subthread-1']);
    expect(tester.takeException(), isNull);
  });

  for (final (label, fromCard, systemBack) in [
    ('无来源旧链接打开真实回复页，系统返回原楼后可回首页', false, true),
    ('无来源旧链接打开真实回复页，左上角返回原楼后可回首页', false, false),
    ('卡片打开无父楼坐标的旧回复，确认归属后保持原卡片和返回位置', true, true),
  ]) {
    testWidgets(label, (tester) async {
      final threads = ThreadDetailPageTestFakeThreadDetailRepository(
        postTargetFutures: {
          for (final id in ['reply-1', 'floor-1'])
            id: Future.value(
              ThreadPostTargetModel(
                requestedPostId: id,
                threadId: 'thread-1',
                subthreadId: 'subthread-1',
                floor: threadDetailPageTestMainFloor,
                focusedReplyId: id == 'reply-1' ? id : null,
              ),
            ),
        },
      );
      final posts = PostRepliesPageTestFakePostRepository(
        onFetchPost: (id) async => _item(id),
        initialReplies: [_item('reply-1')],
      );
      final container = await postRepliesPageTestPostContainer(
        posts,
        extraOverrides: [
          threadDetailRepositoryProvider.overrideWithValue(threads),
        ],
      );
      addTearDown(container.dispose);
      const location = '/threads/thread-1?post=reply-1';
      final router = _router(fromCard ? AppRouteLocations.home : location);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (fromCard) {
        final source = find.text('首页入口');
        final bounds = tester.getRect(source);
        final origin = WenyouCardOrigin.capture(tester.element(source));
        expect(origin, isNotNull);
        unawaited(router.push<void>(location, extra: origin));
        await tester.pumpAndSettle();
        expect(find.byType(PostRepliesPage), findsOneWidget);
        expect(find.text('回复正文').hitTestable(), findsOneWidget);
        final transition = tester.widget<WenyouCardTransition>(
          find.byType(WenyouCardTransition),
        );
        expect(transition.origin, same(origin));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.getRect(source), bounds);
        expect(threads.targetPostIds, ['reply-1']);
        expect(tester.takeException(), isNull);
        return;
      }
      expect(find.byType(PostRepliesPage), findsOneWidget);
      expect(find.text('回复正文').hitTestable(), findsOneWidget);
      expect(router.canPop(), isFalse);
      expect(threads.requestedSubthreads, isEmpty);
      expect(threads.targetPostIds, ['reply-1']);
      if (systemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byType(BackButton));
      }
      await tester.pumpAndSettle();
      expect(find.byType(PostRepliesPage), findsNothing);
      expect(find.text('第一层内容'), findsOneWidget);
      expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
      expect(find.byKey(const Key('thread-detail-latest')), findsOneWidget);
      expect(threads.targetPostIds, ['reply-1', 'floor-1']);
      expect(threads.requestedSubthreads, ['subthread-1']);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('首页入口'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

PostItem _item(String id) {
  final root = id == 'floor-1';
  return PostItem(
    id: id,
    threadId: 'thread-1',
    subthreadId: 'subthread-1',
    author: postRepliesPageTestAuthor,
    content: root ? '原楼正文' : '回复正文',
    version: 1,
    createdAt: postRepliesPageTestRootCreatedAt,
    updatedAt: postRepliesPageTestRootCreatedAt,
    isBody: false,
    isDeleted: false,
    floorNumber: root ? 1 : null,
    replyNumber: root ? null : 1,
    parentPostId: root ? null : 'floor-1',
    replyCount: root ? 1 : 0,
  );
}

GoRouter _router(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: AppRouteLocations.home,
      builder: (_, _) => const Scaffold(body: Text('首页入口')),
    ),
    wenyouCardRoute(
      path: '/threads/:threadId',
      name: 'thread-detail',
      builder: (_, state) => ThreadDetailPage(
        threadId: state.pathParameters['threadId']!,
        entryTarget: ThreadDetailEntryTarget.fromQuery(
          postId: state.uri.queryParameters['post'],
        ),
      ),
    ),
    wenyouCardRoute(
      path: '/threads/:threadId/posts/:postId/replies',
      name: 'post-replies',
      builder: (_, state) => PostRepliesPage(
        threadId: state.pathParameters['threadId']!,
        rootPostId: state.pathParameters['postId']!,
        focusedReplyId: state.uri.queryParameters['post'],
      ),
    ),
  ],
);

class _SlowMetadata extends ThreadDetailPageTestFakeThreadDetailRepository {
  final metadata = Completer<ThreadDetailModel>();
  bool metadataRequested = false;
  @override
  Future<ThreadDetailModel> fetchThread(String threadId) {
    if (threadCalls == 0) return super.fetchThread(threadId);
    metadataRequested = true;
    return metadata.future;
  }
}
