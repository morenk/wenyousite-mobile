import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/discussion_window.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/social/data/thread_subscription_repository.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_page.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_sections.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_target_utils.dart';
import '../../support/deterministic_test_fonts.dart';
import 'thread_detail_page_test_support.dart';

const _key = (
  accountId: 'reader',
  threadId: 'thread-1',
  subthreadId: 'subthread-1',
);
const _point = (postId: 'f4', number: 4, offset: 24.0);
const _visual = Key('reading-visual');
final _floors = List.generate(
  12,
  (i) => ThreadFloorModel(
    id: 'f${i + 1}',
    floorNumber: i + 1,
    author: i.isEven
        ? threadDetailPageTestAuthor
        : threadDetailPageTestPlayerAuthor,
    body: ThreadBodyModel(
      markdown: i.isEven
          ? '远处的信标终于亮起，新的章节也在这一刻展开。'
          : '舱门在身后合拢。下一位接力者把一页写满坐标的纸放在桌上。',
    ),
    // 固定使用往年日期，避免年初跨年显示改变截图中的时间宽度。
    createdAt: DateTime(2024, 8, 1, 12),
    isDeleted: false,
    replyCount: 0,
    replies: const [],
  ),
);

class _Repository extends ThreadDetailPageTestFakeThreadDetailRepository {
  _Repository()
    : super(
        mainFloors: _floors,
        postTarget: ThreadPostTargetModel(
          requestedPostId: 'f8',
          threadId: 'thread-1',
          subthreadId: 'subthread-1',
          floor: _floors[7],
        ),
      );
  final lookups = <String>[];
  Completer<void>? delay;
  bool missing = false;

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
    if (postId != null) {
      lookups.add(postId);
      await delay?.future;
      if (missing) {
        throw const ApiFailure(userMessage: '楼层已不可见', httpStatus: 404);
      }
    }
    return super.fetchFloorWindow(
      subthreadId: subthreadId,
      number: number,
      postId: postId,
      cursor: cursor,
      limit: limit,
      order: order,
      authorId: authorId,
    );
  }
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  ThreadReadingHistory history,
  _Repository repository, {
  bool dark = false,
  String? entry,
  bool guest = false,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(dark ? 320 : 360, 720);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      tokenStoreProvider.overrideWithValue(
        ThreadDetailPageTestMemoryTokenStore(),
      ),
      sessionRemoteProvider.overrideWithValue(
        ThreadDetailPageTestFakeSessionRemote(),
      ),
      stickersEnabledProvider.overrideWithValue(false),
      threadDetailRepositoryProvider.overrideWithValue(repository),
      postDiscussionAuthorDirectoryProvider.overrideWithValue(
        ThreadDetailPageTestFakePostDiscussionAuthorDirectory(),
      ),
      threadSubscriptionRepositoryProvider.overrideWithValue(
        ThreadDetailPageTestFakeThreadSubscriptionRepository(),
      ),
      threadReadingHistoryProvider.overrideWithValue(history),
    ],
  );
  addTearDown(container.dispose);
  if (!guest) {
    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(threadDetailPageTestTokensFor('reader'));
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: RepaintBoundary(
          key: _visual,
          child: ThreadDetailPage(
            threadId: 'thread-1',
            entryTarget: ThreadDetailEntryTarget.fromQuery(postId: entry),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _toFloor(WidgetTester tester, int index) async {
  final floor = find.byKey(Key('thread-floor-f$index'));
  await tester.scrollUntilVisible(
    floor,
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final dark in [false, true]) {
    final mode = dark ? 'dark-320' : 'light-360';
    testWidgets('重开提供选择，定位后保留位置与访问分界 $mode', (tester) async {
      final history = MemoryThreadReadingHistory();
      await history.confirm(_key, 5);
      await history.save(_key, _point);
      final repository = _Repository();
      await _open(tester, history, repository, dark: dark);
      await tester.pump(const Duration(seconds: 1));
      expect(repository.lookups, isEmpty);
      expect((await history.read(_key))?.point, _point);
      await expectLater(
        find.byKey(_visual),
        matchesGoldenFile('goldens/reading-continue-$mode.png'),
      );
      await tester.tap(find.text('继续阅读 · #4 楼'));
      await tester.pumpAndSettle();
      expect(repository.lookups, ['f4']);
      expect(find.text('上次访问后新增'), findsOneWidget);
      expect(find.textContaining('继续阅读'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(_visual),
        matchesGoldenFile('goldens/reading-boundary-$mode.png'),
      );
      final viewport = tester.getRect(find.byType(CustomScrollView).first);
      final floor = tester.getRect(find.byKey(const Key('thread-floor-f4')));
      expect(viewport.top - floor.top, closeTo(_point.offset, 1));
      expect(floor.bottom, greaterThan(viewport.top));
      expect((await history.read(_key))?.point, _point);
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -235),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      final saved = (await history.read(_key))?.point;
      expect(saved!.number, greaterThan(4));
      expect((await history.read(_key))?.upperBound, 12);
      expect(saved.number, lessThan(12));
      expect(repository.lookups, ['f4']);
    });
  }

  testWidgets('仅保存停稳的可见楼层，切换子贴与账号不串用', (tester) async {
    final history = MemoryThreadReadingHistory();
    final container = await _open(tester, history, _Repository());
    await _toFloor(tester, 5);
    await tester.pump(const Duration(seconds: 1));
    final saved = (await history.read(_key))?.point;
    expect(saved, isNotNull);
    expect(saved!.number, lessThan(12));
    expect((await history.read(_key))?.upperBound, 12);
    await tester.tap(find.byKey(const Key('thread-subthread-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('继续阅读'), findsNothing);
    await tester.tap(find.byKey(const Key('thread-subthread-previous')));
    await tester.pumpAndSettle();
    expect(find.text('继续阅读 · #${saved.number} 楼'), findsOneWidget);
    await container
        .read(sessionControllerProvider.notifier)
        .authenticate(threadDetailPageTestTokensFor('other'));
    await tester.pumpAndSettle();
    expect(find.textContaining('继续阅读'), findsNothing);
    expect((await history.read(_key))?.point, saved);
  });

  testWidgets('已删除目标不替换当前页且失效本机入口', (tester) async {
    final history = MemoryThreadReadingHistory();
    await history.confirm(_key, 5);
    await history.save(_key, _point);
    final repository = _Repository()..missing = true;
    await _open(tester, history, repository);
    await tester.tap(find.textContaining('继续阅读'));
    await tester.pumpAndSettle();
    expect(find.text('楼层已不可见'), findsOneWidget);
    expect(find.textContaining('继续阅读'), findsNothing);
    expect((await history.read(_key))?.point, isNull);
    expect(find.text('星海旅团'), findsWidgets);
  });

  testWidgets('慢定位被手动滚动取消，不把用户拉回旧楼', (tester) async {
    final history = MemoryThreadReadingHistory();
    await history.confirm(_key, 5);
    await history.save(_key, _point);
    final repository = _Repository()..delay = Completer<void>();
    await _open(tester, history, repository);
    await tester.tap(find.textContaining('继续阅读'));
    await tester.pump();
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -130),
    );
    repository.delay!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('继续阅读'), findsNothing);
    expect(find.text('已定位到目标楼层。'), findsNothing);
    expect(repository.lookups, ['f4']);
  });

  testWidgets('显式帖子入口优先于上次阅读', (tester) async {
    final history = MemoryThreadReadingHistory();
    await history.confirm(_key, 5);
    await history.save(_key, _point);
    final repository = _Repository();
    await _open(tester, history, repository, entry: 'f8');
    expect(repository.lookups, ['f8']);
    expect(find.textContaining('继续阅读'), findsNothing);
  });

  testWidgets('不足一屏也记下访问上界，未产生位置不展示继续阅读', (tester) async {
    final history = MemoryThreadReadingHistory();
    final repository = _Repository();
    await _open(tester, history, repository);
    tester.view.physicalSize = const Size(360, 1600);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-subthread-next')));
    await tester.pumpAndSettle();
    const side = (
      accountId: 'reader',
      threadId: 'thread-1',
      subthreadId: 'subthread-2',
    );
    expect(await history.read(side), (upperBound: 1, point: null));
    expect(find.textContaining('继续阅读'), findsNothing);
  });

  testWidgets('游客不取用阅读记录，头像只看按账号筛选，可一键取消', (tester) async {
    final history = MemoryThreadReadingHistory();
    await history.confirm(_key, 5);
    await history.save(_key, _point);
    final repository = _Repository();
    await _open(tester, history, repository, guest: true);
    expect(find.textContaining('继续阅读'), findsNothing);
    await _toFloor(tester, 2);
    await tester.longPress(
      find.byKey(const Key('thread-floor-author-avatar-f2')),
    );
    await tester.pumpAndSettle();
    expect(repository.requestedAuthors.last, 'user-2');
    expect(find.text('只看 @下一位接力者'), findsOneWidget);
    await tester.tap(find.byTooltip('取消只看'));
    await tester.pumpAndSettle();
    expect(repository.requestedAuthors.last, isNull);
    expect((await history.read(_key))?.point, _point);
  });

  testWidgets('内嵌回复按被回复的 ID 进入独立讨论，返回后仍在原楼', (tester) async {
    final reply = ThreadReplyModel(
      id: 'reply-2',
      author: threadDetailPageTestPlayerAuthor,
      body: const ThreadBodyModel(markdown: '收到，准备出发。'),
      createdAt: threadDetailPageTestRecentFixtureTime,
      isDeleted: false,
      replyNumber: 12,
      replyToPostId: 'original-id',
      replyToUsername: '同名角色',
    );
    final floor = ThreadFloorModel(
      id: 'floor',
      floorNumber: 7,
      author: threadDetailPageTestAuthor,
      body: const ThreadBodyModel(markdown: '第一层内容'),
      createdAt: threadDetailPageTestRecentFixtureTime,
      isDeleted: false,
      replyCount: 12,
      replies: [reply],
    );
    final target = threadDetailReplyInlineTarget(
      threadDetailPageTestDetail,
      threadDetailPageTestDetail.subthreads.first,
      floor,
      reply,
    );
    expect(threadReplyDestination(target, [floor])?.reply, 12);
    expect(threadReplyDestination(target, [floor])?.floor, 7);
    expect(target.replyToPostId, 'reply-2');
    await tester.pumpWidget(
      threadDetailPageTestDetailRouterApp(
        ThreadDetailPageTestFakeThreadDetailRepository(mainFloor: floor),
      ),
    );
    await tester.pumpAndSettle();
    final link = find.text('回复 @同名角色');
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    final position = tester.getTopLeft(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('thread-1/floor/original-id'), findsOneWidget);
    await tester.tap(find.byKey(const Key('test-post-replies-back')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(link), position);
  });
}
