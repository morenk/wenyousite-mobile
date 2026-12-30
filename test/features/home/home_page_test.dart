import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/core/application/home_reselect.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/home/data/home_repository.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';
import 'package:wenyousite_mobile/features/home/presentation/home_page.dart';
import 'package:wenyousite_mobile/features/thread_feed/application/cover_animation_source_ports.dart';
import 'package:wenyousite_mobile/features/thread_feed/presentation/cover_playback_scope.dart';

import '../../support/cover_playback_test_support.dart';
import '../../support/deterministic_test_fonts.dart';
import '../../support/foundation_icon_finder.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final dark in [false, true]) {
    final suffix = dark ? 'dark_320_2x' : 'light_360';
    testWidgets('消息候选画面 首页本人标记只在当前账号可见 $suffix', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(dark ? 320 : 360, 780);
      addTearDown(tester.view.reset);
      final repository = _FakeHomeRepository(
        items: [
          ThreadFeedCardModel(
            id: 'personal',
            title: '山城夜话',
            categorySlug: 'RPG',
            status: ThreadFeedStatus.recruiting,
            ownerName: '清风',
            ownerLevel: 3,
            memberCount: 4,
            postCount: 26,
            preview: '从北门出发，穿过灯火通明的夜市。',
            isParticipating: true,
            isSubscribed: true,
            isPinned: true,
            createdAt: DateTime(2024, 1, 3, 12),
          ),
        ],
      );
      for (final signedIn in [true, false]) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(signedIn),
            overrides: [
              homeRepositoryProvider.overrideWithValue(repository),
              viewerScopeProvider.overrideWithValue((
                session: SessionScope(
                  accountId: signedIn ? 'viewer' : null,
                  generation: signedIn ? 1 : 2,
                ),
                visibilityRevision: 0,
              )),
            ],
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
              home: const RepaintBoundary(
                key: Key('personal-surface'),
                child: HomePage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('已参与'), signedIn ? findsOneWidget : findsNothing);
        expect(find.text('已订阅'), signedIn ? findsOneWidget : findsNothing);
        _expectTextFits(tester, find.text('清风'));
        _expectTextFits(tester, find.text('Lv.3'));
        _expectTextFits(tester, find.text('2024-01-03'));
        _expectTextFits(tester, find.text('置顶'));
        if (signedIn) {
          await _settleHomeBrandMark(tester);
          await expectLater(
            find.byKey(const Key('personal-surface')),
            matchesGoldenFile('goldens/home_personal_$suffix.png'),
          );
        }
        expect(tester.takeException(), isNull);
      }
    });
  }
  testWidgets('宽搜索与品牌同排，分类下方直接排序及筛选状态', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    tester.view.padding = const FakeViewPadding(top: 32);
    addTearDown(tester.view.reset);
    final repository = _FakeHomeRepository(
      categories: const [
        ThreadCategory(id: 'a', slug: 'DEDUCTION', name: '演绎', sortOrder: 1),
        ThreadCategory(id: 'b', slug: 'NATION', name: '国策', sortOrder: 2),
        ThreadCategory(id: 'c', slug: 'ANKE', name: '安科', sortOrder: 3),
      ],
    );
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    final mark = tester.getRect(find.byKey(const Key('home-brand-mark')));
    final search = tester.getRect(find.byKey(const Key('home-open-search')));
    final categories = tester.getRect(
      find.byKey(const Key('home-category-menu')),
    );
    expect(search.top, greaterThanOrEqualTo(32));
    expect(search.center.dy, closeTo(mark.center.dy, 1));
    expect(search.width, greaterThan(216));
    expect(search.height, greaterThanOrEqualTo(48));
    expect(categories.top, greaterThanOrEqualTo(search.bottom));
    final first = tester.getRect(find.byKey(const Key('home-thread-thread-1')));
    expect(first.top - 32, lessThanOrEqualTo(152));
    for (final key in [
      'home-sort-recommended',
      'home-sort-newest',
      'home-sort-active',
      'home-status-menu',
    ]) {
      final target = tester.getRect(find.byKey(Key(key)).hitTestable());
      expect(target.top, greaterThanOrEqualTo(categories.bottom));
      expect(target.bottom, lessThanOrEqualTo(first.top));
      expect(target.shortestSide, greaterThanOrEqualTo(48));
    }
    for (final label in ['全部', '演绎', '国策', '安科']) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('安科'));
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.categorySlug, 'ANKE');
    await tester.tap(find.text('最近活跃'));
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.sort, HomeFeedSort.active);
    final calls = repository.threadCalls;
    await tester.tap(find.text('最近活跃'));
    await tester.pumpAndSettle();
    expect(repository.threadCalls, calls);
    await tester.tap(find.byKey(const Key('home-status-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('招募中').last);
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.status, HomeThreadStatusFilter.recruiting);
    expect(repository.lastQuery?.categorySlug, 'ANKE');
    expect(repository.lastQuery?.sort, HomeFeedSort.active);
    _expectTextFits(tester, find.text('最近活跃'));
    _expectTextFits(tester, find.text('招募中'));
    expect(
      tester.getTopLeft(find.byKey(const Key('home-thread-thread-1'))).dy,
      first.top,
    );
  });

  testWidgets('向下浏览让出筛选行，回滑可立即改排序和状态并回到首卡', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 600);
    addTearDown(tester.view.reset);
    final repository = _FakeHomeRepository(
      items: [
        _thread,
        for (var i = 0; i < 12; i++)
          ThreadFeedCardModel(
            id: 'other-$i',
            title: '另一个故事 $i',
            categorySlug: 'RPG',
            status: ThreadFeedStatus.closed,
            ownerId: 'owner',
            ownerName: '楼主',
            ownerLevel: 1,
            preview: '摘要',
            memberCount: 1,
            postCount: 1,
            lastActivityAt: DateTime.utc(2026, 8, 10),
          ),
      ],
    );
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();
    final first = find.byKey(const Key('home-thread-thread-1'));
    final top = tester.getTopLeft(first).dy;
    final home = tester.element(find.byType(HomePage));
    final container = ProviderScope.containerOf(home, listen: false);
    final scroll = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!;
    scroll.jumpTo(900);
    await tester.pumpAndSettle();
    final previous = scroll.offset;
    expect(previous, greaterThan(scroll.position.viewportDimension));
    container.read(homeReselectProvider.notifier).state++;
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    await tester.tap(find.text('回到刚才'));
    await tester.pumpAndSettle();
    expect(scroll.offset, closeTo(previous, 1));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    for (final (key, label) in [
      ('home-sort-newest', null),
      ('home-status-menu', '已停招'),
    ]) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
      await tester.pumpAndSettle();
      expect(first.hitTestable(), findsNothing);
      final target = find.byKey(Key(key));
      expect(target.hitTestable(), findsNothing);
      expect(
        find.byKey(const Key('home-category-RPG')).hitTestable(),
        findsOneWidget,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 80));
      await tester.pumpAndSettle();
      expect(first.hitTestable(), findsNothing);
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
      if (label != null) {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }
      expect(tester.getTopLeft(first).dy, top);
    }
    expect(repository.lastQuery?.sort, HomeFeedSort.newest);
    expect(repository.lastQuery?.status, HomeThreadStatusFilter.closed);
    await tester.tap(find.byKey(const Key('home-reset-filters')));
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.sort, HomeFeedSort.recommended);
    expect(repository.lastQuery?.status, HomeThreadStatusFilter.all);
    expect(find.byKey(const Key('home-reset-filters')), findsNothing);
  });

  for (final (width, scale, dark) in [
    (400.0, 1.0, false),
    (320.0, 2.0, true),
  ]) {
    testWidgets('${width}dp 当前分类、排序和状态可以组合并保留完整选项', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _FakeHomeRepository(
        categories: const [
          ThreadCategory(id: 'a', slug: 'RPG', name: '演绎', sortOrder: 1),
          ThreadCategory(id: 'b', slug: 'NATION', name: '国策', sortOrder: 2),
          ThreadCategory(id: 'c', slug: 'ANKE', name: '安科', sortOrder: 3),
        ],
      );
      await tester.pumpWidget(_homeApp(repository, dark: dark));
      await tester.pumpAndSettle();
      await _settleHomeBrandMark(tester);
      await tester.tap(find.byKey(const Key('home-category-RPG')));
      await tester.pumpAndSettle();
      if (scale == 2) {
        await tester.tap(find.byKey(const Key('home-sort-menu')));
        await tester.pumpAndSettle();
        _expectTextFits(tester, find.text('最新发布'));
      }
      await tester.tap(find.text('最近活跃'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-status-menu')));
      await tester.pumpAndSettle();
      expect(find.text('已停招').hitTestable(), findsOneWidget);
      await tester.tap(
        find.widgetWithText(PopupMenuItem<HomeThreadStatusFilter>, '招募中'),
      );
      await tester.pumpAndSettle();
      expect(repository.lastQuery?.categorySlug, 'RPG');
      expect(repository.lastQuery?.sort, HomeFeedSort.active);
      expect(repository.lastQuery?.status, HomeThreadStatusFilter.recruiting);
      expect(tester.takeException(), isNull);
      _expectTextFits(tester, find.text('最近活跃'));
      _expectTextFits(tester, find.text('招募中'));
      _expectTextFits(tester, find.text('温柔测试员'));
      _expectTextFits(tester, find.text('Lv.3'));
      _expectTextFits(tester, find.text('置顶'));
      _expectTextFits(tester, find.textContaining('小时前'));
      await expectLater(
        find.byKey(const Key('home-text-first-visual')),
        matchesGoldenFile(
          'goldens/home_filters_${width.toInt()}_${dark ? 'dark_2x' : 'light'}.png',
        ),
      );
    });
  }

  testWidgets('慢分类期间可以打开主题，返回后保留首页', (tester) async {
    final pending = Completer<List<ThreadCategory>>();
    final repository = _FakeHomeRepository(firstCategories: pending);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomePage()),
        GoRoute(
          path: '/threads/:threadId',
          name: 'thread-detail',
          builder: (_, state) =>
              Scaffold(body: Text(state.pathParameters['threadId']!)),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [homeRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('星海旅团'));
    await tester.pumpAndSettle();
    expect(find.text('thread-1'), findsOneWidget);
    pending.complete(repository.categories);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-category-RPG')), findsOneWidget);
    expect(repository.threadCalls, 1);
  });

  for (final dark in [false, true]) {
    testWidgets('慢分类不阻塞首屏和切换排序，分类失败时只重试目录 dark=$dark', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<List<ThreadCategory>>();
      final retry = Completer<List<ThreadCategory>>();
      final repository = _FakeHomeRepository(
        firstCategories: pending,
        retryCategories: retry,
      );
      await tester.pumpWidget(_homeApp(repository, dark: dark));
      await tester.pump();
      await tester.pump();
      expect(find.text('星海旅团'), findsOneWidget);
      expect(find.textContaining('历史分类'), findsNothing);
      expect(find.textContaining('分类暂不可用'), findsNothing);
      await tester.tap(find.text('最新发布'));
      await tester.pumpAndSettle();
      expect(repository.lastQuery?.sort, HomeFeedSort.newest);
      pending.completeError(const ApiFailure(userMessage: '分类加载失败'));
      await tester.pumpAndSettle();
      expect(find.text('星海旅团'), findsOneWidget);
      expect(find.textContaining('分类暂不可用'), findsNothing);
      expect(find.text('分类加载失败'), findsOneWidget);
      expect(find.textContaining('招募中'), findsOneWidget);
      expect(repository.threadCalls, 2);
      final top = tester.getTopLeft(find.text('星海旅团'));
      await tester.tap(find.text('重试分类'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('星海旅团')), top);
      await tester.tap(find.text('重试分类'));
      await tester.pumpAndSettle();
      expect(repository.categoryCalls, 2);
      retry.complete(repository.categories);
      await tester.pumpAndSettle();
      expect(find.text('重试分类'), findsNothing);
      expect(find.byKey(const Key('home-category-RPG')), findsOneWidget);
      expect(find.textContaining('分类暂不可用'), findsNothing);
      expect(repository.categoryCalls, 2);
      expect(repository.threadCalls, 2);
      expect(repository.lastQuery?.sort, HomeFeedSort.newest);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('真实首页多个可见动画立即请求且轻滑不重启', (tester) async {
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await cachePlaybackTestPoster(tester);
    final source = RecordingCoverSource();
    final repository = _FakeHomeRepository(
      items: [
        for (var i = 0; i < 5; i++)
          ThreadFeedCardModel(
            id: 'animation-$i',
            createdAt: DateTime.utc(2026, 9, 11),
            title: '动画 $i',
            status: ThreadFeedStatus.recruiting,
            ownerName: '作者',
            ownerLevel: 1,
            memberCount: 1,
            postCount: 1,
            coverMedia: ThreadFeedCoverMedia(
              url: 'https://cdn.example/home-$i.gif',
              animated: true,
              posterUrl: playbackTestPoster,
            ),
          ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeRepositoryProvider.overrideWithValue(repository),
          coverAnimationSourceProvider.overrideWithValue(source),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (_, child) => CoverPlaybackScope(child: child!),
          home: const HomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(source.urls.length, greaterThanOrEqualTo(2));
    final active = source.tokens.where((token) => !token.isCancelled).toList();
    final firstCalls = source.urls
        .where((url) => url.endsWith('home-0.gif'))
        .length;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -25));
    await tester.pumpAndSettle();
    expect(active.every((token) => !token.isCancelled), isTrue);
    expect(
      source.urls.where((url) => url.endsWith('home-0.gif')).length,
      firstCalls,
    );
    await tester.pumpWidget(const SizedBox());
    expect(source.tokens.every((token) => token.isCancelled), isTrue);
  });

  testWidgets('首页展示独立主题卡片并可切换分类', (tester) async {
    final repository = _FakeHomeRepository();
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('发现主题'), findsNothing);
    final brandMark = tester.widget<WenyouBrandMark>(
      find.byKey(const Key('home-brand-mark')),
    );
    expect(brandMark.size, WenyouBrandContract.appBarMarkSize);
    expect(brandMark.semanticLabel, isNull);
    expect(find.text('角色扮演'), findsOneWidget);
    expect(find.text('星海旅团'), findsOneWidget);
    expect(find.textContaining('向星海出发'), findsOneWidget);
    expect(find.text('#太空歌剧'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    final tag = find.byKey(const Key('home-thread-tag-thread-1-tag-1'));
    expect(
      find.descendant(of: tag, matching: find.byType(InputChip)),
      findsNothing,
    );
    expect(tester.getSize(tag).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel(RegExp(r'2 玩家')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'12 回复')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'8 L 加油')), findsOneWidget);
    expect(findFoundationIcon(WenyouIconIds.metricPlayers), findsOneWidget);
    expect(findFoundationIcon(WenyouIconIds.metricReplies), findsOneWidget);
    expect(findFoundationIcon(WenyouIconIds.metricTips), findsOneWidget);
    expect(find.textContaining('成员'), findsNothing);
    expect(
      tester.getTopLeft(find.text('星海旅团')).dy,
      lessThan(tester.getTopLeft(find.text('温柔测试员')).dy),
    );
    expect(
      tester.getSize(find.byKey(const Key('home-thread-thread-1'))).height,
      lessThan(300),
    );
    expect(
      find.ancestor(
        of: find.byKey(const Key('home-thread-card-thread-1')),
        matching: find.byType(Card),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-thread-cover-thread-1')), findsNothing);
    final avatar = find.byKey(const Key('home-thread-author-avatar-thread-1'));
    final owner = find.text('温柔测试员');
    final contextLine = find.byKey(const Key('home-thread-context-thread-1'));
    final metadata = find.byKey(const Key('home-thread-metadata-thread-1'));
    final identity = find.byKey(const Key('home-thread-identity-thread-1'));
    final time = find.descendant(
      of: find.byKey(const Key('home-thread-time-thread-1')),
      matching: find.byType(Text),
    );
    final preview = tester.widget<Text>(
      find.byKey(const Key('home-thread-preview-thread-1')),
    );
    expect(tester.getSize(avatar), const Size.square(32));
    expect(tester.getSize(metadata).height, greaterThan(32));
    expect(tester.getSize(metadata).height, lessThan(42));
    expect(
      tester.widget<Text>(owner).style,
      same(Theme.of(tester.element(owner)).textTheme.wenyouCaptionEmphasis),
    );
    expect(tester.getCenter(owner).dy, tester.getCenter(time).dy);
    expect(
      tester.getTopLeft(contextLine).dy - tester.getBottomLeft(identity).dy,
      4,
    );
    expect(tester.widget<Text>(time).data, matches(RegExp(r'^\d+ 小时前$')));
    _expectTextFits(tester, time);
    expect(tester.widget<Text>(contextLine).maxLines, 1);
    final status = tester.widget<Text>(contextLine).textSpan!.toPlainText();
    expect(status.replaceAll(' ', ''), '角色扮演·招募中');
    final pin = find.text('置顶');
    expect(
      tester.getRect(pin).left,
      greaterThan(tester.getRect(contextLine).right),
    );
    expect(tester.getRect(pin).right, closeTo(tester.getRect(time).right, .1));
    expect(preview.maxLines, 4);

    await tester.tap(find.byKey(const Key('home-category-RPG')));
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.categorySlug, 'RPG');

    await tester.tap(find.byKey(const Key('home-status-menu')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(
      find.widgetWithText(PopupMenuItem<HomeThreadStatusFilter>, '招募中'),
    );
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.status, HomeThreadStatusFilter.recruiting);
  });

  testWidgets('首页内容区左右滑动切换相邻分类', (tester) async {
    final repository = _FakeHomeRepository();
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('home-category-swipe')),
      const Offset(-100, 0),
    );
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.categorySlug, 'RPG');

    await tester.drag(
      find.byKey(const Key('home-category-swipe')),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(repository.lastQuery?.categorySlug, isNull);
  });

  testWidgets('首页切换分类时页签保持稳定且只在内容区展示加载骨架', (tester) async {
    final categoryPage = Completer<CursorPage<ThreadFeedCardModel>>();
    final repository = _FakeHomeRepository(categoryPage: categoryPage);
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    final categoryTabs = find.byKey(const Key('home-category-menu'));
    final tabsTop = tester.getTopLeft(categoryTabs);
    await tester.drag(
      find.byKey(const Key('home-category-swipe')),
      const Offset(-100, 0),
    );
    await tester.pump();

    expect(categoryTabs, findsOneWidget);
    expect(tester.getTopLeft(categoryTabs), tabsTop);
    expect(
      find.descendant(
        of: find.byKey(const Key('home-category-swipe')),
        matching: categoryTabs,
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('home-sort-recommended')), findsOneWidget);
    expect(find.byKey(const Key('home-status-menu')), findsOneWidget);
    expect(find.byType(WenyouListSkeleton), findsOneWidget);
    final transition = tester.widget<SlideTransition>(
      find.descendant(
        of: find.byKey(const Key('home-category-swipe')),
        matching: find.byType(SlideTransition),
      ),
    );
    expect(transition.position.value.dx, isPositive);

    categoryPage.complete(CursorPage(items: [_thread], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsOneWidget);
    expect(tester.getTopLeft(categoryTabs), tabsTop);
  });

  testWidgets('首屏失败展示请求 ID 并可重试恢复', (tester) async {
    final repository = _FakeHomeRepository(failFirstRequest: true);
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    expect(find.text('主题列表加载失败'), findsOneWidget);
    expect(find.textContaining('问题编号：home-request-id'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-retry')));
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsOneWidget);
  });

  testWidgets('首页分类元信息只展示用户 label，未知值固定降级', (tester) async {
    await tester.pumpWidget(
      _homeApp(
        _FakeHomeRepository(
          categories: const [
            ThreadCategory(
              id: 'category-deduction',
              slug: 'DEDUCTION',
              name: '演绎',
              sortOrder: 1,
            ),
          ],
          items: [_deductionThread, _historicalThread],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('演绎'), findsWidgets);
    expect(find.textContaining('历史分类'), findsOneWidget);
    expect(find.textContaining('DEDUCTION'), findsNothing);
    expect(find.textContaining('ARCHIVED_WORLD'), findsNothing);
  });

  testWidgets('首页不显示右上刷新按钮但仍可下拉刷新', (tester) async {
    final repository = _FakeHomeRepository();
    await tester.pumpWidget(_homeApp(repository));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-refresh')), findsNothing);
    expect(find.byTooltip('刷新主题'), findsNothing);

    final callsBeforeRefresh = repository.threadCalls;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(repository.threadCalls, callsBeforeRefresh + 1);
    expect(repository.categoryRefreshes, [false, true]);
  });

  testWidgets('多主题使用独立卡片和卡片间留白', (tester) async {
    await tester.pumpWidget(
      _homeApp(_FakeHomeRepository(items: [_thread, _secondThread])),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-thread-divider-thread-2')), findsNothing);
    expect(
      find.ancestor(
        of: find.byKey(const Key('home-thread-card-thread-2')),
        matching: find.byType(Card),
      ),
      findsOneWidget,
    );
    final firstCard = find.ancestor(
      of: find.byKey(const Key('home-thread-card-thread-1')),
      matching: find.byType(Card),
    );
    final secondCard = find.ancestor(
      of: find.byKey(const Key('home-thread-card-thread-2')),
      matching: find.byType(Card),
    );
    expect(
      tester.getTopLeft(secondCard).dy - tester.getBottomLeft(firstCard).dy,
      closeTo(WenyouCollectionContract.cardGap, 0.1),
    );
    final shape =
        tester.widget<Card>(firstCard).shape! as RoundedRectangleBorder;
    expect(
      shape.borderRadius,
      BorderRadius.circular(WenyouFoundationMobile.radiusCard),
    );
    expect(find.text('第二段接力'), findsOneWidget);
  });

  testWidgets('主题卡片展示作者头像且无头像时使用用户名首字符', (tester) async {
    await tester.pumpWidget(
      _homeApp(_FakeHomeRepository(items: [_threadWithAvatar, _secondThread])),
    );
    await tester.pump();

    final avatar = find.byKey(
      const Key('home-thread-author-avatar-thread-avatar'),
    );
    final fallback = find.byKey(
      const Key('home-thread-author-avatar-thread-2'),
    );
    expect(
      find.descendant(of: avatar, matching: find.byType(CachedNetworkImage)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fallback, matching: find.text('接')),
      findsOneWidget,
    );
  });

  for (final width in [320.0, 360.0, 400.0, 600.0]) {
    testWidgets('$width dp 首页筛选与独立主题卡片无布局溢出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _homeApp(
          _FakeHomeRepository(
            items: [_threadWithAvatar, _threadWithCover, _secondThread],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('home-category-menu'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('home-sort-recommended'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.byKey(const Key('home-status-menu'))).height,
        greaterThanOrEqualTo(48),
      );
    });
  }

  testWidgets('320dp 两倍字号下主题元信息保持两行且完整显示相对时间', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      _homeApp(_FakeHomeRepository(items: [_threadWithAvatar])),
    );
    await tester.pumpAndSettle();

    final metadata = find.byKey(
      const Key('home-thread-metadata-thread-avatar'),
    );
    final identity = find.byKey(
      const Key('home-thread-identity-thread-avatar'),
    );
    final contextLine = find.byKey(
      const Key('home-thread-context-thread-avatar'),
    );
    final time = find.descendant(
      of: find.byKey(const Key('home-thread-time-thread-avatar')),
      matching: find.byType(Text),
    );
    final preview = tester.widget<Text>(
      find.byKey(const Key('home-thread-preview-thread-avatar')),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(metadata).height, lessThan(80));
    expect(
      tester.getTopLeft(contextLine).dy - tester.getBottomLeft(identity).dy,
      4,
    );
    expect(tester.widget<Text>(time).data, matches(RegExp(r'^\d+ 分钟前$')));
    _expectTextFits(tester, time);
    final visibleStatus = tester.widget<Text>(contextLine);
    expect(visibleStatus.maxLines, 1);
    expect(visibleStatus.textSpan!.toPlainText(), contains('招募中'));
    _expectTextFits(tester, contextLine);
    expect(preview.maxLines, 4);
  });

  testWidgets('360dp 有封面主题使用正文整宽 16:9 单封面', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _homeApp(_FakeHomeRepository(items: [_threadWithCover])),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final cover = find.byKey(const Key('home-thread-cover-thread-cover'));
    final card = find.byKey(const Key('home-thread-card-thread-cover'));
    expect(cover, findsOneWidget);
    final coverSize = tester.getSize(cover);
    final cardSize = tester.getSize(card);
    expect(coverSize.width, greaterThan(cardSize.width * 0.9));
    expect(coverSize.width, cardSize.width - 24);
    expect(coverSize.width / coverSize.height, closeTo(16 / 9, 0.01));
    expect(tester.getTopLeft(cover).dx, tester.getTopLeft(card).dx + 12);
    expect(find.text('带封面的长篇主题'), findsOneWidget);
    expect(find.text('正文摘要在封面之后延续阅读线索'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(
      tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).fit,
      BoxFit.cover,
    );
  });

  for (final (width, visibleTags) in <(double, int)>[
    (320, 2),
    (360, 3),
    (600, 3),
  ]) {
    testWidgets('$width dp 底栏优先展示 $visibleTags 个标签并汇总真正放不下的项', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _homeApp(_FakeHomeRepository(items: [_threadWithManyTags])),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .getSize(
              find.byKey(const Key('home-thread-footer-thread-many-tags')),
            )
            .height,
        48,
      );
      for (var index = 1; index <= visibleTags; index++) {
        expect(
          find.byKey(Key('home-thread-tag-thread-many-tags-tag-$index')),
          findsOneWidget,
        );
      }
      for (var index = visibleTags + 1; index <= 4; index++) {
        expect(
          find.byKey(Key('home-thread-tag-thread-many-tags-tag-$index')),
          findsNothing,
        );
      }
      final more = find.byKey(
        const Key('home-thread-tags-more-thread-many-tags'),
      );
      expect(more, findsOneWidget);
      expect(tester.widget<Text>(more).data, '+${4 - visibleTags}');
      expect(
        find.ancestor(of: more, matching: find.byType(TextButton)),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320dp 长短标签并排时保留完整名称和点击区', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);

    final thread = ThreadFeedCardModel(
      id: 'mixed-tags',
      title: '星海旅团',
      status: ThreadFeedStatus.recruiting,
      ownerName: '楼主',
      ownerLevel: 3,
      memberCount: 5,
      playerCount: 2,
      postCount: 128,
      tipTotal: '8',
      lastActivityAt: DateTime.now(),
      tags: const [
        ThreadFeedTag(id: 'long', name: '太空歌剧'),
        ThreadFeedTag(id: 'short', name: '日常'),
        ThreadFeedTag(id: 'third', name: '接力'),
        ThreadFeedTag(id: 'fourth', name: '角色招募'),
      ],
    );
    await tester.pumpWidget(_homeApp(_FakeHomeRepository(items: [thread])));
    await tester.pumpAndSettle();

    for (final id in ['long', 'short']) {
      final tag = find.byKey(Key('home-thread-tag-mixed-tags-$id'));
      final label = find.descendant(of: tag, matching: find.byType(RichText));
      expect(
        tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
        isFalse,
      );
      expect(tester.getSize(tag).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(tag).height, greaterThanOrEqualTo(48));
    }
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('360dp 首页保持标题与摘要优先的视觉基线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(_homeApp(_FakeHomeRepository()));
    await tester.pumpAndSettle();
    await _settleHomeBrandMark(tester);

    await expectLater(
      find.byKey(const Key('home-text-first-visual')),
      matchesGoldenFile('goldens/home_text_first_360.png'),
    );
  });

  testWidgets('360dp 首页卡片与整宽封面视觉基线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _homeApp(_FakeHomeRepository(items: [_threadWithCover])),
    );
    await tester.pumpAndSettle();
    await _settleHomeBrandMark(tester);

    await expectLater(
      find.byKey(const Key('home-text-first-visual')),
      matchesGoldenFile('goldens/home_card_cover_360.png'),
    );
  });

  for (final width in [320.0, 360.0]) {
    for (final dark in [false, true]) {
      final tone = dark ? 'dark' : 'light';
      testWidgets('$width dp 首页轻表面 $tone 无溢出', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _homeApp(
            _FakeHomeRepository(items: [_thread, _secondThread]),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        await _settleHomeBrandMark(tester);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byKey(const Key('home-text-first-visual')),
          matchesGoldenFile(
            'goldens/home_soft_surfaces_${width.toInt()}_$tone.png',
          ),
        );
      });
    }
  }
}

Widget _homeApp(HomeRepository repository, {bool dark = false}) {
  return ProviderScope(
    overrides: [homeRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(
      theme: dark ? AppTheme.dark : AppTheme.light,
      home: const RepaintBoundary(
        key: Key('home-text-first-visual'),
        child: HomePage(),
      ),
    ),
  );
}

Future<void> _settleHomeBrandMark(WidgetTester tester) async {
  final mark = find.byKey(const Key('home-brand-mark'));
  final image = tester.widget<Image>(
    find.descendant(of: mark, matching: find.byType(Image)),
  );
  await tester.runAsync(() => precacheImage(image.image, tester.element(mark)));
  await tester.pump(const Duration(milliseconds: 100));
}

void _expectTextFits(WidgetTester tester, Finder finder) {
  final text = tester.widget<Text>(finder);
  final painter = TextPainter(
    text: TextSpan(
      text: text.data,
      style: text.style,
      children: [?text.textSpan],
    ),
    textDirection: Directionality.of(tester.element(finder)),
    textScaler: MediaQuery.textScalerOf(tester.element(finder)),
    maxLines: 1,
  )..layout();
  expect(
    tester.getSize(finder).width,
    greaterThanOrEqualTo(painter.width - 0.01),
  );
  painter.dispose();
}

class _FakeHomeRepository implements HomeRepository {
  _FakeHomeRepository({
    this.firstCategories,
    this.retryCategories,
    this.failFirstRequest = false,
    this.items,
    this.categoryPage,
    this.categories = const [
      ThreadCategory(
        id: 'category-rpg',
        slug: 'RPG',
        name: '角色扮演',
        description: '角色扮演主题',
        sortOrder: 1,
      ),
    ],
  });

  final bool failFirstRequest;
  final Completer<List<ThreadCategory>>? firstCategories;
  final Completer<List<ThreadCategory>>? retryCategories;
  int categoryCalls = 0;
  final categoryRefreshes = <bool>[];
  final List<ThreadFeedCardModel>? items;
  final Completer<CursorPage<ThreadFeedCardModel>>? categoryPage;
  final List<ThreadCategory> categories;
  int threadCalls = 0;
  HomeFeedQuery? lastQuery;

  @override
  Future<List<ThreadCategory>> fetchCategories({bool refresh = false}) async {
    categoryCalls++;
    categoryRefreshes.add(refresh);
    if (firstCategories != null && categoryCalls == 1) {
      return firstCategories!.future;
    }
    if (retryCategories != null && categoryCalls == 2) {
      return retryCategories!.future;
    }
    return categories;
  }

  @override
  Future<CursorPage<ThreadFeedCardModel>> fetchThreads({
    required HomeFeedQuery query,
    String? cursor,
    int limit = 20,
  }) async {
    threadCalls += 1;
    lastQuery = query;
    if (failFirstRequest && threadCalls == 1) {
      throw const ApiFailure(
        userMessage: '暂时无法连接温油站，请检查网络。',
        requestId: 'home-request-id',
      );
    }
    if (query.categorySlug != null && categoryPage != null) {
      return categoryPage!.future;
    }
    return CursorPage(items: items ?? [_thread], hasMore: false);
  }
}

final _thread = ThreadFeedCardModel(
  id: 'thread-1',
  title: '星海旅团',
  categorySlug: 'RPG',
  status: ThreadFeedStatus.recruiting,
  isPinned: true,
  ownerId: 'user-1',
  ownerName: '温柔测试员',
  ownerLevel: 3,
  preview:
      '向星海出发，在旧航路熄灭前寻找失落的信标。旅团将在每一次选择里共同记录角色关系、沿途见闻与尚未揭晓的秘密，并为后来者留下可以继续书写的航行日志。',
  tags: const [ThreadFeedTag(id: 'tag-1', name: '太空歌剧')],
  coverImageUrls: const [],
  memberCount: 5,
  playerCount: 2,
  postCount: 12,
  tipTotal: '8',
  lastActivityAt: DateTime.now().subtract(const Duration(hours: 5)),
);

final _deductionThread = ThreadFeedCardModel(
  id: 'thread-deduction',
  title: '演绎主题',
  categorySlug: 'DEDUCTION',
  status: ThreadFeedStatus.recruiting,
  ownerName: '楼主',
  ownerLevel: 1,
  memberCount: 1,
  postCount: 1,
  lastActivityAt: DateTime.utc(2026, 8, 10),
);

final _historicalThread = ThreadFeedCardModel(
  id: 'thread-historical',
  title: '旧分类主题',
  categorySlug: 'ARCHIVED_WORLD',
  status: ThreadFeedStatus.closed,
  ownerName: '楼主',
  ownerLevel: 1,
  memberCount: 1,
  postCount: 1,
  lastActivityAt: DateTime.utc(2026, 8, 10),
);

final _threadWithCover = ThreadFeedCardModel(
  id: 'thread-cover',
  title: '带封面的长篇主题',
  categorySlug: 'RPG',
  status: ThreadFeedStatus.recruiting,
  isPinned: false,
  ownerId: 'user-1',
  ownerName: '温柔测试员',
  ownerLevel: 3,
  preview: '正文摘要在封面之后延续阅读线索',
  tags: const [],
  coverImageUrls: const [
    'https://example.com/cover.jpg',
    'https://example.com/ignored-second-cover.jpg',
  ],
  coverMedia: const ThreadFeedCoverMedia(
    url: 'https://example.com/cover.jpg',
    animated: false,
    posterUrl: 'https://example.com/cover.jpg',
  ),
  memberCount: 5,
  playerCount: 2,
  postCount: 12,
  tipTotal: '0',
  lastActivityAt: DateTime.now().subtract(const Duration(hours: 10)),
);

final _threadWithAvatar = ThreadFeedCardModel(
  id: 'thread-avatar',
  title: '有头像的主题',
  categorySlug: 'RPG',
  status: ThreadFeedStatus.recruiting,
  isPinned: false,
  ownerId: 'user-avatar',
  ownerName: '一位名字很长但仍需完整保持卡片节奏的头像作者',
  ownerAvatarUrl: 'https://cdn.example.com/avatar.webp',
  ownerLevel: 4,
  preview: '头像与作者元信息保持同一阅读组。',
  tags: const [],
  coverImageUrls: const [],
  memberCount: 2,
  playerCount: 1,
  postCount: 3,
  tipTotal: '0',
  lastActivityAt: DateTime.now().subtract(const Duration(minutes: 30)),
);

final _threadWithManyTags = ThreadFeedCardModel(
  id: 'thread-many-tags',
  title: '标签密度测试主题',
  categorySlug: 'RPG',
  status: ThreadFeedStatus.recruiting,
  isPinned: true,
  ownerId: 'user-1',
  ownerName: '温柔测试员',
  ownerLevel: 3,
  preview: '标签只占固定底栏，不推动正文高度。',
  tags: const [
    ThreadFeedTag(id: 'tag-1', name: '太空歌剧'),
    ThreadFeedTag(id: 'tag-2', name: '长期演绎'),
    ThreadFeedTag(id: 'tag-3', name: '角色招募'),
    ThreadFeedTag(id: 'tag-4', name: '轻松日常'),
  ],
  coverImageUrls: const [],
  memberCount: 5,
  playerCount: 2,
  postCount: 12,
  tipTotal: '0',
  lastActivityAt: DateTime(2026, 8, 15),
);

final _secondThread = ThreadFeedCardModel(
  id: 'thread-2',
  title: '第二段接力',
  categorySlug: 'RPG',
  status: ThreadFeedStatus.finished,
  isPinned: false,
  ownerId: 'user-2',
  ownerName: '接力作者',
  ownerLevel: 2,
  preview: '新的一段故事从这里继续。',
  tags: const [],
  coverImageUrls: const [],
  memberCount: 3,
  playerCount: 2,
  postCount: 8,
  tipTotal: '0',
  lastActivityAt: DateTime(2026, 8, 12),
);
