import 'package:flutter/material.dart' hide SearchController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/routes/content_routes.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';
import 'package:wenyousite_mobile/features/search/data/search_repository.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_page.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/fake_thread_category_catalog.dart';

void main() {
  testWidgets('手动删空搜索后切换分类也不回填上一次结果', (tester) async {
    final repository = _FakeSearchRepository();
    await tester.pumpWidget(_searchApp(repository));
    final input = find.byKey(const Key('search-query-input'));
    await tester.enterText(input, '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsOneWidget);
    await tester.enterText(input, '');
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsNothing);
    await tester.tap(find.text('用户'));
    await tester.pumpAndSettle();
    expect(repository.userCalls, 0);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
  });

  setUpAll(loadDeterministicTestFonts);

  testWidgets('切号清空未提交内容，旧历史确认不能误删新账号记录', (tester) async {
    final scope = StateProvider(
      (_) => const SessionScope(accountId: 'A', generation: 1),
    );
    final container = ProviderContainer(
      overrides: [
        sessionScopeProvider.overrideWith((ref) => ref.watch(scope)),
        searchRepositoryProvider.overrideWithValue(_FakeSearchRepository()),
        threadCategoryCatalogRepositoryProvider.overrideWithValue(
          FakeThreadCategoryCatalogRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(searchHistoryProvider.notifier).remember('旧账号');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const SearchPage()),
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('search-query-input'));
    await tester.enterText(input, '尚未提交');
    await tester.tap(find.byKey(const Key('search-history-clear')));
    await tester.pumpAndSettle();
    container.read(scope.notifier).state = const SessionScope(
      accountId: 'B',
      generation: 2,
    );
    await tester.pump();
    await container.read(searchHistoryProvider.notifier).remember('新账号');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-history-confirm-clear')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(find.text('旧账号'), findsNothing);
    expect(find.text('新账号'), findsOneWidget);
  });

  testWidgets('无匹配可沿用已提交关键词直接换分类', (tester) async {
    final repository = _FakeSearchRepository(threadCount: 0);
    await tester.pumpWidget(_searchApp(repository));
    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-empty-users')));
    await tester.pumpAndSettle();
    expect(repository.userCalls, 1);
    expect(repository.threadCalls, 1);
    expect(find.text('温柔测试员'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('最近搜索回填、删除单项和清空确认 320dp dark=$dark', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      tester.platformDispatcher.textScaleFactorTestValue = dark ? 2 : 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repository = _FakeSearchRepository();
      await tester.pumpWidget(_searchApp(repository, dark: dark));
      final input = find.byKey(const Key('search-query-input'));
      for (final query in ['星海旅团', '星海旅团的港口地图', '温柔测试员']) {
        await tester.enterText(input, query);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('search-clear')));
        await tester.pumpAndSettle();
      }
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.text('最近搜索'), findsOneWidget);
      final tone = dark ? 'dark_2x' : 'light';
      await expectLater(
        find.byType(SearchPage),
        matchesGoldenFile('goldens/search_history_320_$tone.png'),
      );
      await tester.tap(find.byKey(const Key('search-history-remove-0')));
      await tester.pumpAndSettle();
      expect(find.text('温柔测试员'), findsNothing);
      await tester.tap(find.byKey(const Key('search-history-use-1')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(input).controller!.text, '星海旅团');
      expect(repository.threadCalls, 4);
      await tester.tap(find.byKey(const Key('search-clear')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('search-history-clear')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('search-history-confirm-clear')));
      await tester.pumpAndSettle();
      expect(find.text('最近搜索'), findsNothing);
    });
  }

  for (final moments in [false, true]) {
    testWidgets('实际搜索路由按入口选择默认分类（动态入口 $moments），可按单字改搜用户', (tester) async {
      final repository = _FakeSearchRepository();
      final router = GoRouter(
        initialLocation: moments ? '/search?tab=moments' : '/search',
        routes: buildContentRoutes(),
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            searchRepositoryProvider.overrideWithValue(repository),
            threadCategoryCatalogRepositoryProvider.overrideWithValue(
              FakeThreadCategoryCatalogRepository(),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byKey(const Key('search-query-input'));
      await tester.enterText(input, '星海');
      await tester.tap(find.byKey(const Key('search-submit')));
      await tester.pumpAndSettle();
      expect(repository.momentCalls, moments ? 1 : 0);
      expect(repository.threadCalls, moments ? 0 : 1);
      if (!moments) return;
      await tester.enterText(input, '星');
      await tester.tap(find.byKey(const Key('search-submit')));
      await tester.pumpAndSettle();
      expect(repository.momentCalls, 1);
      await tester.tap(find.text('搜用户'));
      await tester.pumpAndSettle();
      expect(repository.userCalls, 1);
      expect(tester.widget<TextField>(input).controller!.text, '星');
    });
  }

  testWidgets('320dp 浅色楼层摘要展示正文来源与命中', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 690);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_searchApp(_FakeSearchRepository(paginated: true)));
    await tester.tap(find.byKey(const Key('search-tab-posts')));
    await tester.pumpAndSettle();
    final input = find.byKey(const Key('search-query-input'));
    expect(tester.widget<TextField>(input).decoration?.hintText, '搜正文与楼层');
    await tester.enterText(input, '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(SearchPage),
      matchesGoldenFile('goldens/search_posts_320_light.png'),
    );
  });

  testWidgets('从首页推入搜索，返回键与双倍字号查询栏同时可用', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = _FakeSearchRepository();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/search'),
              child: const Text('进入搜索'),
            ),
          ),
        ),
        GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchControllerProvider.overrideWith(
            (ref) => SearchController(repository),
          ),
          threadCategoryCatalogRepositoryProvider.overrideWithValue(
            FakeThreadCategoryCatalogRepository(),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.tap(find.text('进入搜索'));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('search-query-input'));
    final back = find.byTooltip(
      MaterialLocalizations.of(tester.element(field)).backButtonTooltip,
    );
    expect(back.hitTestable(), findsOneWidget);
    for (final label in ['动态', '主题', '楼层', '用户']) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    await tester.enterText(field, '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsOneWidget);
    await expectLater(
      find.byType(SearchPage),
      matchesGoldenFile('goldens/search_results_320_2x_dark.png'),
    );
    await tester.tap(find.byKey(const Key('search-clear')));
    await tester.pumpAndSettle();
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('进入搜索'), findsOneWidget);
    expect(repository.threadCalls, 1);
  });

  testWidgets('窄屏大字下从顶栏用键盘提交并清空，不再请求旧词', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = _FakeSearchRepository();
    await tester.pumpWidget(_searchApp(repository));
    final input = find.byKey(const Key('search-query-input'));
    expect(tester.getTopLeft(input).dy, lessThanOrEqualTo(20));
    await tester.enterText(input, '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsOneWidget);
    final clear = find.byKey(const Key('search-clear'));
    expect(tester.getSize(clear).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('星海旅团'), findsNothing);
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
    expect(repository.threadCalls, 1);
  });

  testWidgets('长列表滚动后查询输入和分类保持可操作', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _FakeSearchRepository(threadCount: 20);
    await tester.pumpWidget(_searchApp(repository));
    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();
    final queryRect = tester.getRect(
      find.byKey(const Key('search-query-input')),
    );
    final tabsRect = tester.getRect(find.byKey(const Key('search-tabs')));
    final last = find.byKey(const Key('home-thread-card-thread-20'));
    expect(find.text('星海旅团').evaluate().length, lessThan(20));
    expect(last, findsNothing);
    await tester.dragUntilVisible(
      last,
      find.byType(ListView),
      const Offset(0, -450),
    );
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('home-thread-card-thread-1')), findsNothing);
    expect(
      tester.getRect(find.byKey(const Key('search-query-input'))),
      queryRect,
    );
    expect(tester.getRect(find.byKey(const Key('search-tabs'))), tabsRect);
    expect(
      find.byKey(const Key('search-query-input')).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.text('用户'));
    await tester.pumpAndSettle();
    expect(find.text('温柔测试员'), findsOneWidget);
    expect(repository.userCalls, 1);
    await tester.tap(find.byKey(const Key('search-tab-threads')));
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    expect(repository.threadCalls, 1);
    expect(tester.takeException(), isNull);
  });

  for (final (tab, key) in [
    ('threads', 'home-thread-card-thread'),
    ('moments', 'moment-open-moment'),
    ('posts', 'search-post-post'),
  ]) {
    testWidgets('$tab 只在手动加载更多后追加下一页', (tester) async {
      final repository = _FakeSearchRepository(paginated: true);
      await tester.pumpWidget(_searchApp(repository));
      await tester.tap(find.byKey(Key('search-tab-$tab')));
      await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
      await tester.tap(find.byKey(const Key('search-submit')));
      await tester.pumpAndSettle();
      final more = find.byKey(Key('search-$tab-load-more'));
      expect(find.byKey(Key('$key-1')), findsOneWidget);
      expect(find.byKey(Key('$key-20')), findsNothing);
      await tester.dragUntilVisible(
        more,
        find.byType(ListView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(
        repository.threadCalls + repository.momentCalls + repository.postCalls,
        1,
      );
      await tester.tap(more);
      await tester.pumpAndSettle();
      final next = find.byKey(Key('$key-21'));
      await tester.dragUntilVisible(
        next,
        find.byType(ListView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(next.hitTestable(), findsOneWidget);
      expect(more, findsNothing);
      expect(
        repository.threadCalls + repository.momentCalls + repository.postCalls,
        2,
      );
    });
  }

  testWidgets('搜索页按动态、主题帖、楼层内容和用户四个页签惰性展示结果', (tester) async {
    final repository = _FakeSearchRepository();
    await tester.pumpWidget(_searchApp(repository));

    expect(find.text('输入关键词开始搜索'), findsNothing);
    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();

    expect(find.text('星海旅团'), findsOneWidget);
    expect(find.textContaining('演绎'), findsOneWidget);
    expect(find.textContaining('DEDUCTION'), findsNothing);
    expect(find.byKey(const Key('home-thread-card-thread-1')), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(repository.threadCalls, 1);
    expect(repository.userCalls, 0);
    expect(repository.postCalls, 0);

    expect(find.text('综合'), findsNothing);
    expect(find.byKey(const Key('search-tabs-scroll')), findsNothing);
    expect(find.byKey(const Key('search-tabs')), findsOneWidget);
    expect(find.byType(SegmentedButton<SearchResultTab>), findsNothing);
    expect(repository.overviewCalls, 0);

    await tester.tap(find.text('动态'));
    await tester.pumpAndSettle();
    expect(find.text('星海动态'), findsOneWidget);
    expect(repository.momentCalls, 1);

    await tester.tap(find.text('用户'));
    await tester.pumpAndSettle();
    expect(find.text('温柔测试员'), findsOneWidget);
    expect(repository.userCalls, 1);

    await tester.tap(find.byKey(const Key('search-tab-posts')));
    await tester.pumpAndSettle();
    expect(find.text('这是一段星海正文'), findsOneWidget);
    expect(repository.postCalls, 1);
  });

  testWidgets('楼层内容单字符提示最小长度且不发请求', (tester) async {
    final repository = _FakeSearchRepository();
    await tester.pumpWidget(_searchApp(repository));

    await tester.tap(find.byKey(const Key('search-tab-posts')));
    await tester.enterText(find.byKey(const Key('search-query-input')), '星');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();

    expect(find.text('楼层搜索至少需要 2 个字符'), findsOneWidget);
    expect(repository.postCalls, 0);
    await tester.tap(find.text('搜主题'));
    await tester.pumpAndSettle();
    expect(repository.threadCalls, 1);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('search-query-input')))
          .controller!
          .text,
      '星',
    );
  });

  testWidgets('首屏搜索失败展示请求 ID 并可重试恢复', (tester) async {
    final repository = _FakeSearchRepository(failFirstThreadRequest: true);
    await tester.pumpWidget(_searchApp(repository));

    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();

    expect(find.text('搜索失败'), findsOneWidget);
    expect(find.textContaining('问题编号：search-request-id'), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-retry')));
    await tester.pumpAndSettle();

    expect(find.text('星海旅团'), findsOneWidget);
    expect(repository.threadCalls, 2);
  });

  testWidgets('分类目录失败不遮断搜索且不回退显示 slug', (tester) async {
    await tester.pumpWidget(
      _searchApp(
        _FakeSearchRepository(),
        categoryRepository: FakeThreadCategoryCatalogRepository(
          failure: StateError('offline'),
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();

    expect(find.text('星海旅团'), findsOneWidget);
    expect(find.textContaining('分类暂不可用'), findsOneWidget);
    expect(find.textContaining('DEDUCTION'), findsNothing);
  });

  testWidgets('搜索进入主题、动态、用户、楼层和楼中楼，返回保留原位置', (tester) async {
    final repository = _FakeSearchRepository(paginated: true);
    final router = GoRouter(
      initialLocation: '/search',
      routes: [
        GoRoute(path: '/search', builder: (_, _) => const SearchPage()),
        GoRoute(
          path: '/moments/:momentId',
          name: 'moment-detail',
          builder: (_, state) => Text('动态=${state.pathParameters['momentId']}'),
        ),
        GoRoute(
          path: '/threads/:threadId',
          name: 'thread-detail',
          builder: (_, state) => Text(
            '主题=${state.pathParameters['threadId']};'
            '帖子=${state.uri.queryParameters['post']};子贴=${state.uri.queryParameters['subthread']}',
          ),
        ),
        GoRoute(
          path: '/threads/:threadId/posts/:parentId/replies',
          builder: (_, state) => Text(state.uri.toString()),
        ),
        GoRoute(
          path: '/users/:userId',
          name: 'user-profile',
          builder: (_, state) => Text('用户=${state.pathParameters['userId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchControllerProvider.overrideWith(
            (ref) => SearchController(repository),
          ),
          threadCategoryCatalogRepositoryProvider.overrideWithValue(
            FakeThreadCategoryCatalogRepository(),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );

    await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
    await tester.tap(find.byKey(const Key('search-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-thread-card-thread-1')));
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1;帖子=null;子贴=null'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('动态'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('moment-open-moment-1')));
    await tester.pumpAndSettle();
    expect(find.text('动态=moment-1'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('用户'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('温柔测试员'));
    await tester.pumpAndSettle();
    expect(find.text('用户=user-1'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-tab-posts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-post-post-1')));
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1;帖子=post-1;子贴=null'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    final body = find.byKey(const Key('search-post-post-2'));
    await tester.ensureVisible(body);
    await tester.pumpAndSettle();
    expect(find.text('温柔测试员 · 正文'), findsOneWidget);
    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1;帖子=null;子贴=subthread-1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    final reply = find.byKey(const Key('search-post-post-10'));
    await tester.dragUntilVisible(
      reply,
      find.byType(ListView),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final y = tester.getTopLeft(reply).dy;
    await tester.tap(reply);
    await tester.pumpAndSettle();
    expect(
      find.text('/threads/thread-1/posts/floor-1/replies?post=post-10'),
      findsOneWidget,
    );
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('星海'), findsOneWidget);
    expect(tester.getTopLeft(reply).dy, closeTo(y, 1));
    expect(repository.postCalls, 1);
  });

  for (final width in [360.0, 400.0, 600.0]) {
    testWidgets('$width dp 搜索表单与结果卡片无布局溢出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_searchApp(_FakeSearchRepository()));
      await tester.enterText(find.byKey(const Key('search-query-input')), '星海');
      await tester.tap(find.byKey(const Key('search-submit')));
      await tester.pumpAndSettle();

      final expectedWidth = width <= 400 ? width - 24 : width - 48;
      expect(
        tester
            .getSize(find.byKey(const Key('home-thread-card-thread-1')))
            .width,
        expectedWidth,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('search-submit'))).height,
        greaterThanOrEqualTo(48),
      );
      for (final tab in ['moments', 'threads', 'posts', 'users']) {
        expect(
          tester.getSize(find.byKey(Key('search-tab-$tab'))).height,
          greaterThanOrEqualTo(48),
        );
      }

      await tester.tap(find.byKey(const Key('search-tab-posts')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('search-post-post-1'))).width,
        expectedWidth,
      );

      await tester.tap(find.byKey(const Key('search-tab-users')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('search-user-user-1'))).width,
        expectedWidth,
      );

      await tester.tap(find.byKey(const Key('search-tab-moments')));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('moment-open-moment-1'))).width,
        expectedWidth,
      );
    });
  }
}

Widget _searchApp(
  SearchRepository repository, {
  bool dark = false,
  ThreadCategoryCatalogRepository? categoryRepository,
}) {
  return ProviderScope(
    overrides: [
      searchControllerProvider.overrideWith(
        (ref) => SearchController(repository),
      ),
      threadCategoryCatalogRepositoryProvider.overrideWithValue(
        categoryRepository ?? FakeThreadCategoryCatalogRepository(),
      ),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.dark : AppTheme.light,
      home: const SearchPage(),
    ),
  );
}

class _FakeSearchRepository implements SearchRepository {
  _FakeSearchRepository({
    this.failFirstThreadRequest = false,
    this.threadCount = 1,
    this.paginated = false,
  });

  final bool paginated;
  CursorPage<T> _page<T>(String? cursor, T Function(int) item) {
    if (paginated && cursor == null) {
      return CursorPage(
        items: [for (var i = 1; i <= 20; i++) item(i)],
        cursor: 'next',
        hasMore: true,
      );
    }
    return CursorPage(items: [item(cursor == null ? 1 : 21)], hasMore: false);
  }

  final bool failFirstThreadRequest;
  final int threadCount;
  int threadCalls = 0;
  int overviewCalls = 0;
  int momentCalls = 0;
  int userCalls = 0;
  int postCalls = 0;

  @override
  Future<SearchOverviewResult> searchOverview(String query) async {
    overviewCalls += 1;
    return SearchOverviewResult(
      threads: [_threadResult()],
      users: const [
        SearchUserResult(id: 'user-1', username: '温柔测试员', bio: '一起写下温柔的故事。'),
      ],
      posts: [_postResult()],
    );
  }

  @override
  Future<CursorPage<MomentCard>> searchMoments(
    String query, {
    String? cursor,
    int limit = 20,
  }) async {
    momentCalls += 1;
    return _page(cursor, _momentResult);
  }

  @override
  Future<CursorPage<SearchThreadResult>> searchThreads(
    String query, {
    String? cursor,
    int limit = 20,
  }) async {
    threadCalls += 1;
    if (failFirstThreadRequest && threadCalls == 1) {
      throw const ApiFailure(
        userMessage: '暂时无法连接温油站，请检查网络。',
        requestId: 'search-request-id',
      );
    }
    if (paginated) return _page(cursor, (i) => _threadResult(id: i));
    return CursorPage(
      items: [for (var i = 1; i <= threadCount; i++) _threadResult(id: i)],
      hasMore: false,
    );
  }

  @override
  Future<List<SearchUserResult>> searchUsers(String query) async {
    userCalls += 1;
    return const [
      SearchUserResult(id: 'user-1', username: '温柔测试员', bio: '一起写下温柔的故事。'),
    ];
  }

  @override
  Future<CursorPage<SearchPostResult>> searchPosts(
    String query, {
    String? cursor,
    int limit = 20,
  }) async {
    postCalls += 1;
    return _page(cursor, _postResult);
  }

  @override
  Future<CursorPage<SearchPostResult>> searchThreadPosts(
    String threadId,
    String query, {
    String? cursor,
    int limit = 20,
  }) async {
    return CursorPage(items: [_postResult()], hasMore: false);
  }
}

SearchThreadResult _threadResult({int id = 1}) {
  return SearchThreadResult(
    id: 'thread-$id',
    title: '星海旅团',
    categorySlug: 'DEDUCTION',
    status: ThreadFeedStatus.recruiting,
    ownerId: 'user-1',
    ownerName: '温柔测试员',
    ownerLevel: 3,
    createdAt: DateTime.utc(2026, 8, 10),
    memberCount: 5,
    playerCount: 2,
    postCount: 12,
    coverImageUrls: const [],
  );
}

SearchPostResult _postResult([int id = 1]) {
  return SearchPostResult(
    id: 'post-$id',
    isBody: id == 2,
    floorNumber: id == 10 || id == 2 ? null : 7,
    parentPostId: id == 10 ? 'floor-1' : null,
    content: '这是一段星海正文',
    preview: id == 2
        ? '${'故事从这里开始。' * 35}那一年我们一起出发，走过很多地方，终于来到星海。一路上有很多故事，还有许多新的朋友。${'夜幕降临。' * 10}'
        : '这是一段星海正文',
    authorId: 'user-1',
    authorName: '温柔测试员',
    threadId: 'thread-1',
    threadTitle: '星海旅团',
    subthreadId: 'subthread-1',
    subthreadTitle: '主线',
    createdAt: DateTime.utc(2026, 8, 10),
  );
}

MomentCard _momentResult(int id) {
  return MomentCard(
    id: 'moment-$id',
    author: const MomentAuthor(id: 'user-1', username: '温柔测试员', level: 3),
    title: '星海动态',
    contentExcerpt: '一起看星海',
    coverType: MomentCoverType.text,
    textCoverTheme: MomentTextCoverTheme.rose,
    imageCount: 0,
    likeCount: 1,
    commentCount: 1,
    bookmarkCount: 0,
    tipTotal: '0',
    viewerLiked: false,
    viewerBookmarked: false,
    createdAt: DateTime.utc(2026, 8, 10),
    updatedAt: DateTime.utc(2026, 8, 10),
  );
}
