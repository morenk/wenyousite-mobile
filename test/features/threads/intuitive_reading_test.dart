import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/reading_layout.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/storage/shared_preferences_reading_layout_store.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/reading_search_match.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_page.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_detail_page_test_support.dart';

const _screen = Key('reading-screen');
const _first = '信标在左舷。';
const _last = '他看向远处的信标。';
final _story = [
  _first,
  for (var i = 1; i <= 32; i++) '第 $i 章，穿过空港。流星划过舷窗。',
  _last,
].join('\n\n');

ThreadFloorModel _floor(int number) => ThreadFloorModel(
  id: 'f$number',
  floorNumber: number,
  author: threadDetailPageTestAuthor,
  body: ThreadBodyModel(markdown: '信标亮起。\n\n第 $number 次看到信标。'),
  createdAt: DateTime.utc(2024, 9, 12),
  isDeleted: false,
  replyCount: 0,
  replies: const [],
);

Future<
  ({
    ProviderContainer container,
    ThreadDetailPageTestFakeThreadDetailRepository repository,
  })
>
_open(
  WidgetTester tester, {
  bool dark = false,
  String? match,
  double scale = 1,
  int floorCount = 2,
}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 720);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final repository = ThreadDetailPageTestFakeThreadDetailRepository(
    detail: threadDetailPageTestCopyThreadDetail(
      threadDetailPageTestDetail,
      subthreads: [
        ThreadSubthreadModel(
          id: 'subthread-1',
          title: '主线',
          sortOrder: 1,
          postCount: floorCount,
          postingPolicyLabel: '参与者发言',
          body: ThreadBodyModel(
            postId: 'story',
            markdown: match == 'story' ? _story : '星海起航。\n\n他看到了窗外的灯。',
          ),
        ),
        threadDetailPageTestDetail.subthreads.last,
      ],
    ),
    mainFloors: [for (var i = 1; i <= floorCount; i++) _floor(i)],
  );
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
    ],
  );
  addTearDown(container.dispose);
  const page = ThreadDetailPage(threadId: 'thread-1');
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        key: _screen,
        child: MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          debugShowCheckedModeBanner: false,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: match == null
              ? page
              : ReadingSearchTarget(
                  postId: match,
                  query: '信标',
                  origin: null,
                ).wrap(page),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (container: container, repository: repository);
}

ScrollController _scroll(WidgetTester tester) => tester
    .widget<ReadingProgressViewport>(find.byType(ReadingProgressViewport))
    .controller
    .scrollController;

void main() {
  setUpAll(loadDeterministicTestFonts);
  test('设备偏好独立保存，损坏记录安全回退', () async {
    const store = SharedPreferencesReadingLayoutStore();
    SharedPreferences.setMockInitialValues({
      SharedPreferencesReadingLayoutStore.key: ['bad'],
    });
    final bad = await loadReadingLayout(store);
    expect(bad.loadingFailed, isTrue);
    expect(bad.layout.lines, ReadingSpacing.normal);
    await store.write(
      const ReadingLayout(
        lines: ReadingSpacing.compact,
        paragraphs: ReadingSpacing.relaxed,
        margin: ReadingSpacing.normal,
        indicator: ReadingIndicator.progress,
      ),
    );
    final layout = await store.read();
    expect(layout.lines, ReadingSpacing.compact);
    expect(layout.paragraphs, ReadingSpacing.relaxed);
    expect(layout.margin, ReadingSpacing.normal);
    expect(layout.indicator, ReadingIndicator.progress);
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('320 排版设置及沉浸退出 $mode', (tester) async {
      final opened = await _open(tester, dark: dark);
      await tester.tap(find.byTooltip('阅读设置'));
      await tester.pumpAndSettle();
      for (final key in ['行距-宽松', '段距-适中', '左右边距-宽', '进度-总进度']) {
        await tester.tap(find.byKey(ValueKey('reading-$key')));
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byKey(_screen),
        matchesGoldenFile('goldens/reading-layout-$mode-320.png'),
      );
      await tester.tap(find.text('专注阅读'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('thread-detail-search')), findsNothing);
      expect(find.byTooltip('退出专注'), findsOneWidget);
      final current = opened.container.read(readingLayoutProvider).layout;
      expect(current.indicator, ReadingIndicator.progress);
      expect(current.margin, ReadingSpacing.relaxed);
      expect(current.lines, ReadingSpacing.relaxed);
      expect(current.paragraphs, ReadingSpacing.normal);
      await expectLater(
        find.byKey(_screen),
        matchesGoldenFile('goldens/reading-immersive-$mode-320.png'),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('thread-detail-search')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('进度跟随真实可见楼号，关闭后不占位置', (tester) async {
    final opened = await _open(tester, floorCount: 15);
    final settings = opened.container.read(readingLayoutProvider.notifier);
    await settings.save(
      const ReadingLayout(indicator: ReadingIndicator.progress),
    );
    await tester.pumpAndSettle();
    final scroll = _scroll(tester);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final reading = tester
        .widget<ReadingProgressViewport>(find.byType(ReadingProgressViewport))
        .controller;
    final number = reading.visibleBookmark!.number!;
    expect(find.text('#$number / 15'), findsOneWidget);
    await settings.save(
      const ReadingLayout(indicator: ReadingIndicator.number),
    );
    await tester.pumpAndSettle();
    expect(find.text('#$number 楼'), findsOneWidget);
    await settings.save(const ReadingLayout());
    await tester.pumpAndSettle();
    expect(find.text('#$number 楼'), findsNothing);
  });

  testWidgets('搜索长正文可持续切换，下一处滚入视口，关闭后不再显示', (tester) async {
    await _open(tester, match: 'story', dark: true, scale: 2);
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    final scroll = _scroll(tester);
    final first = scroll.offset;
    await tester.tap(find.byTooltip('下一处'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(scroll.offset, greaterThan(first + 500));
    expect(
      tester.getTopLeft(find.text(_last, findRichText: true)).dy,
      inInclusiveRange(0, 640),
    );
    await expectLater(
      find.byKey(_screen),
      matchesGoldenFile('goldens/reading-match-dark-320-2x.png'),
    );
    await tester.tap(find.byTooltip('上一处'));
    await tester.pumpAndSettle();
    expect(scroll.offset, lessThan(600));
    await tester.tap(find.byTooltip('关闭搜索高亮'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('下一处'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('仅统计目标楼层，前后切换循环且不改正文', (tester) async {
    await _open(tester, match: 'f1');
    expect(find.text('1 / 2'), findsOneWidget);
    await tester.tap(find.byTooltip('上一处'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('第 1 次看到信标。', findRichText: true), findsOneWidget);
    await expectLater(
      find.byKey(_screen),
      matchesGoldenFile('goldens/reading-match-light-320.png'),
    );
  });

  testWidgets('新楼层只提示，不切换窗口，不在后台探测。关闭后不重复提示', (tester) async {
    final opened = await _open(tester);
    final scroll = _scroll(tester);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final before = scroll.offset;
    opened.repository.mainFloors.add(_floor(3));
    final requests = opened.repository.requestedOrders.length;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 1));
    expect(opened.repository.requestedOrders, hasLength(requests));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('有新楼层'), findsOneWidget);
    expect(find.byKey(const Key('thread-floor-f3')), findsNothing);
    expect(scroll.offset, closeTo(before, 1));
    await tester.tap(find.byTooltip('关闭新楼层提示'));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('有新楼层'), findsNothing);
    opened.repository.mainFloors.add(_floor(4));
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('有新楼层'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('thread-floor-f4')), findsOneWidget);
    expect(find.text('回到刚才'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.tap(find.text('回到刚才'));
    await tester.pumpAndSettle();
    expect(find.text('回到刚才'), findsNothing);
  });

  testWidgets('末尾进入下一子贴，最后一个子贴不循环', (tester) async {
    await _open(tester);
    final scroll = _scroll(tester);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-next-subthread')));
    await tester.pumpAndSettle();
    expect(find.text('支线正文', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('thread-next-subthread')), findsNothing);
  });
}
