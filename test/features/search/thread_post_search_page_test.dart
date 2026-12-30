import 'package:flutter/material.dart' hide SearchController;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/data/search_repository.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
import 'package:wenyousite_mobile/features/search/presentation/thread_post_search_page.dart';

void main() {
  testWidgets('不同主题复用同一搜索页面时输入和历史都隔离', (tester) async {
    final repository = _FakeSearchRepository();
    await tester.pumpWidget(_app(repository));
    final input = find.byKey(const Key('thread-search-query-input'));
    await tester.enterText(input, '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('thread-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('最近搜索'), findsOneWidget);
    await tester.enterText(input, '未提交');
    await tester.pumpWidget(_app(repository, threadId: 'thread-2'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);
    expect(find.text('最近搜索'), findsNothing);
    expect(repository.threadPostCalls, 1);
  });

  testWidgets('主题内没有结果可选中原词重搜，清空后能直接复用本帖历史', (tester) async {
    final repository = _FakeSearchRepository(noResults: true);
    await tester.pumpWidget(_app(repository));
    final input = find.byKey(const Key('thread-search-query-input'));
    await tester.enterText(input, '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('更换关键词'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(input);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(
      field.controller!.selection.textInside(field.controller!.text),
      '星海',
    );
    await tester.tap(find.byKey(const Key('thread-search-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-history-use-0')));
    await tester.pumpAndSettle();
    expect(repository.threadPostCalls, 2);
    expect(field.controller!.text, '星海');
  });

  testWidgets('主题内手动删空搜索后立即移除旧列表', (tester) async {
    final repository = _FakeSearchRepository(paginated: true);
    await tester.pumpWidget(_app(repository));
    final input = find.byKey(const Key('thread-search-query-input'));
    await tester.enterText(input, '星海');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('主题内命中正文'), findsWidgets);
    await tester.enterText(input, '');
    await tester.pumpAndSettle();
    expect(find.text('主题内命中正文'), findsNothing);
    expect(repository.threadPostCalls, 1);
    expect(tester.widget<TextField>(input).focusNode!.hasFocus, isTrue);
  });

  testWidgets('主题内长列表按需构建，滚到底部可重试分页并保留原结果', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _FakeSearchRepository(paginated: true);
    await tester.pumpWidget(_app(repository));
    await tester.enterText(
      find.byKey(const Key('thread-search-query-input')),
      '星海',
    );
    await tester.tap(find.byKey(const Key('thread-search-submit')));
    await tester.pumpAndSettle();

    final last = find.byKey(const Key('thread-search-result-post-20'));
    final more = find.byKey(const Key('thread-search-load-more'));
    expect(find.text('主题内命中正文').evaluate().length, lessThan(20));
    expect(last, findsNothing);
    expect(more, findsNothing);
    await tester.dragUntilVisible(
      more,
      find.byType(ListView),
      const Offset(0, -450),
    );
    await tester.pumpAndSettle();
    expect(repository.threadPostCalls, 1);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(last, findsOneWidget);
    final retry = find.text('重试');
    await tester.ensureVisible(retry);
    await tester.pumpAndSettle();
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(last, findsOneWidget);
    expect(
      find.byKey(const Key('thread-search-result-post-21')),
      findsOneWidget,
    );
    expect(more, findsNothing);
    expect(repository.threadPostCalls, 3);
    final input = find.byKey(const Key('thread-search-query-input'));
    expect(input.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(input).dy, lessThan(16));
    await tester.tap(find.byKey(const Key('thread-search-clear')));
    await tester.pumpAndSettle();
    expect(find.text('最近搜索'), findsOneWidget);
    expect(last, findsNothing);
    await tester.enterText(input, '新词');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('thread-search-result-post-1')).hitTestable(),
      findsOneWidget,
    );
    expect(repository.threadPostCalls, 4);
  });

  testWidgets('主题内搜索校验短词，定位目标楼层或楼中楼并能返回原位置', (tester) async {
    final repository = _FakeSearchRepository(paginated: true);
    final router = GoRouter(
      initialLocation: '/threads/thread-1/search',
      routes: [
        GoRoute(
          path: '/threads/:threadId/search',
          builder: (_, state) =>
              ThreadPostSearchPage(threadId: state.pathParameters['threadId']!),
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
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(repository, router: router));

    expect(find.text('最近搜索'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('thread-search-query-input')),
      '星',
    );
    await tester.tap(find.byKey(const Key('thread-search-submit')));
    await tester.pumpAndSettle();
    expect(find.text('主题内搜索至少需要 2 个字符'), findsOneWidget);
    expect(repository.threadPostCalls, 0);
    await tester.tap(find.text('补充关键词'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('thread-search-query-input')),
    );
    expect(field.focusNode!.hasFocus, isTrue);
    expect(field.controller!.text, '星');

    await tester.enterText(
      find.byKey(const Key('thread-search-query-input')),
      '星海',
    );
    await tester.tap(find.byKey(const Key('thread-search-submit')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('thread-search-result-post-1')),
      findsOneWidget,
    );
    expect(repository.threadPostCalls, 1);

    await tester.tap(find.byKey(const Key('thread-search-result-post-1')));
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1;帖子=post-1;子贴=null'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    final body = find.byKey(const Key('thread-search-result-post-2'));
    await tester.ensureVisible(body);
    await tester.pumpAndSettle();
    expect(find.text('温柔测试员 · 正文'), findsOneWidget);
    await tester.tap(body);
    await tester.pumpAndSettle();
    expect(find.text('主题=thread-1;帖子=null;子贴=subthread-1'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    final reply = find.byKey(const Key('thread-search-result-post-10'));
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
    expect(tester.getTopLeft(reply).dy, closeTo(y, 1));
    final query = find.byKey(const Key('thread-search-query-input'));
    await tester.dragUntilVisible(
      query,
      find.byType(ListView),
      const Offset(0, 300),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(query).controller!.text, '星海');
    expect(repository.threadPostCalls, 1);
  });

  testWidgets('主题内搜索失败展示请求 ID 并可重试', (tester) async {
    final repository = _FakeSearchRepository(failFirst: true);
    await tester.pumpWidget(_app(repository));

    await tester.enterText(
      find.byKey(const Key('thread-search-query-input')),
      '星海',
    );
    await tester.tap(find.byKey(const Key('thread-search-submit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('问题编号：thread-search-request'), findsOneWidget);

    await tester.tap(find.byKey(const Key('thread-search-retry')));
    await tester.pumpAndSettle();
    expect(find.text('主题内命中正文'), findsOneWidget);
    expect(repository.threadPostCalls, 2);
  });

  for (final width in [360.0, 400.0, 600.0]) {
    testWidgets('$width dp 主题内搜索表单与结果无布局溢出', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(_app(_FakeSearchRepository()));

      await tester.enterText(
        find.byKey(const Key('thread-search-query-input')),
        '星海',
      );
      await tester.tap(find.byKey(const Key('thread-search-submit')));
      await tester.pumpAndSettle();

      final expectedWidth = width <= 400 ? width - 24 : width - 48;
      expect(
        tester
            .getSize(find.byKey(const Key('thread-search-result-post-1')))
            .width,
        expectedWidth,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('thread-search-submit'))).height,
        greaterThanOrEqualTo(48),
      );
    });
  }
}

Widget _app(
  _FakeSearchRepository repository, {
  GoRouter? router,
  String threadId = 'thread-1',
}) {
  final scope = ProviderScope(
    overrides: [
      threadPostSearchControllerProvider.overrideWith(
        (ref, threadId) => ThreadPostSearchController(repository, threadId),
      ),
    ],
    child: router == null
        ? MaterialApp(
            theme: AppTheme.light,
            home: ThreadPostSearchPage(threadId: threadId),
          )
        : MaterialApp.router(theme: AppTheme.light, routerConfig: router),
  );
  return scope;
}

class _FakeSearchRepository implements SearchRepository {
  _FakeSearchRepository({
    this.failFirst = false,
    this.paginated = false,
    this.noResults = false,
  });

  final bool noResults;
  final bool paginated;
  final bool failFirst;
  int threadPostCalls = 0;

  @override
  Future<CursorPage<SearchPostResult>> searchThreadPosts(
    String threadId,
    String query, {
    String? cursor,
    int limit = 20,
  }) async {
    threadPostCalls += 1;
    if (noResults) return const CursorPage(items: [], hasMore: false);
    if (failFirst && threadPostCalls == 1) {
      throw const ApiFailure(
        userMessage: '主题内搜索暂时不可用。',
        requestId: 'thread-search-request',
      );
    }
    if (paginated) {
      if (cursor == null) {
        return CursorPage(
          items: [for (var i = 1; i <= 20; i++) _post(i)],
          hasMore: true,
          cursor: 'next',
        );
      }
      if (threadPostCalls == 2) {
        throw const ApiFailure(userMessage: '加载更多失败');
      }
      return CursorPage(items: [_post(21)], hasMore: false);
    }
    return CursorPage(items: [_post(1)], hasMore: false);
  }

  @override
  Future<SearchOverviewResult> searchOverview(String query) {
    throw UnimplementedError();
  }

  @override
  Future<CursorPage<MomentCard>> searchMoments(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<CursorPage<SearchPostResult>> searchPosts(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<CursorPage<SearchThreadResult>> searchThreads(
    String query, {
    String? cursor,
    int limit = 20,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<List<SearchUserResult>> searchUsers(String query) {
    throw UnimplementedError();
  }
}

SearchPostResult _post(int id) {
  return SearchPostResult(
    id: 'post-$id',
    isBody: id == 2,
    floorNumber: id == 10 || id == 2 ? null : 7,
    parentPostId: id == 10 ? 'floor-1' : null,
    content: '主题内命中正文',
    preview: '主题内命中正文',
    authorId: 'user-1',
    authorName: '温柔测试员',
    threadId: 'thread-1',
    threadTitle: '星海旅团',
    subthreadId: 'subthread-1',
    subthreadTitle: '主线',
    createdAt: DateTime.utc(2026, 8, 10),
  );
}
