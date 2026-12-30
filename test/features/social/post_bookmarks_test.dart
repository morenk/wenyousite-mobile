import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/bookmark_folder_catalog.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/bookmark_folder_models.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/app_shell/presentation/bookmark_folder_catalog_page.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmarks_controller.dart';
import 'package:wenyousite_mobile/features/social/data/secure_bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/domain/post_bookmark.dart';
import 'package:wenyousite_mobile/features/social/presentation/post_bookmarks.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  test('无效游标重读首屏，失权抹除预览，仍能取消；切换身份后迟到结果无效', () async {
    final repo = _Repository();
    final container = ProviderContainer(
      overrides: [
        postBookmarksEnabledProvider.overrideWithValue(true),
        postBookmarkRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final initialPage = Completer<void>();
    final subscription = container.listen(postBookmarksControllerProvider, (
      _,
      next,
    ) {
      if (!initialPage.isCompleted &&
          (next.page != null || next.failure != null)) {
        initialPage.complete();
      }
    }, fireImmediately: true);
    addTearDown(subscription.close);
    await initialPage.future;
    expect(subscription.read().page?.hasMore, isTrue);
    final controller = container.read(postBookmarksControllerProvider.notifier);
    repo.failNextPage = true;
    await controller.load(more: true);
    expect(repo.cursors, [null, 'opaque+', null]);
    repo.hidden = true;
    await expectLater(
      controller.checkBeforeOpen('floor'),
      throwsA(isA<ApiFailure>()),
    );
    expect(subscription.read().page?.items, isEmpty);
    expect(subscription.read().unavailable, {'floor'});
    expect(await controller.remove('floor'), isTrue);
    expect(repo.writes, [('floor', false)]);
    expect(subscription.read().unavailable, isEmpty);
    repo.hidden = false;
    await controller.load();
    repo.statusFailure = const ApiFailure(
      reason: FailureReason.permissionDenied,
    );
    await expectLater(
      controller.checkBeforeOpen('floor'),
      throwsA(isA<ApiFailure>()),
    );
    expect(subscription.read().page?.items, isEmpty);
    expect(subscription.read().unavailable, {'floor'});
    repo.statusFailure = null;
    await controller.load();
    repo.writeFailure = const ApiFailure(reason: FailureReason.notFound);
    await expectLater(controller.remove('floor'), throwsA(isA<ApiFailure>()));
    expect(subscription.read().page?.items, isEmpty);
    expect(subscription.read().unavailable, {'floor'});
    repo.writeFailure = null;
    await controller.load();
    final result = repo.pending = Completer<bool>();
    final old = controller.checkBeforeOpen('floor');
    container.read(contentVisibilityRevisionProvider.notifier).advance();
    await container.pump();
    result.complete(true);
    expect(await old, isFalse);
  });

  for (final dark in [false, true]) {
    final suffix = dark ? 'dark_320_2x' : 'light_360';
    testWidgets('消息候选画面 私有楼层收藏按稳定坐标进入楼中楼并可取消 $suffix', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(dark ? 320 : 360, 800);
      addTearDown(tester.view.reset);
      final repo = _Repository();
      FlutterSecureStorage.setMockInitialValues({});
      const notes = SecureBookmarkNotes(FlutterSecureStorage());
      const noteKey = (accountId: 'reader', postId: 'floor');
      await notes.set(noteKey, '故事开头');
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => BookmarkFolderCatalogPage(
              postContentBuilder: (ref) =>
                  ref.watch(postBookmarksEnabledProvider)
                  ? const PostBookmarksView()
                  : null,
              contentBuilder: (_, _, _, _) => const Text('主题列表'),
            ),
          ),
          GoRoute(
            path: '/threads/:thread/posts/:parent/replies',
            builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
          ),
          GoRoute(
            path: '/threads/:thread',
            builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            viewerScopeProvider.overrideWithValue((
              session: const SessionScope(accountId: 'reader', generation: 1),
              visibilityRevision: 0,
            )),
            bookmarkNotesProvider.overrideWithValue(notes),
            bookmarkFolderCatalogProvider.overrideWith(
              (ref, kind) => _Catalog(),
            ),
            postBookmarksEnabledProvider.overrideWithValue(true),
            postBookmarkRepositoryProvider.overrideWithValue(repo),
          ],
          child: RepaintBoundary(
            key: const Key('bookmark-surface'),
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark : AppTheme.light,
              routerConfig: router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(dark ? 2 : 1),
                  disableAnimations: dark,
                ),
                child: child!,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bookmark-kind-post')));
      await tester.pumpAndSettle();
      expect(find.byTooltip('新建收藏夹'), findsNothing);
      await tester.tap(find.byKey(const Key('post-bookmarks-more')));
      await tester.pumpAndSettle();
      expect(repo.cursors, [null, 'opaque+']);
      expect(find.text('雾海远航'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const Key('bookmark-surface')),
        matchesGoldenFile('goldens/post_bookmarks_$suffix.png'),
      );
      expect(find.text('故事开头'), findsOneWidget);
      await tester.tap(find.byKey(const Key('post-note-floor')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('post-bookmark-note-field')),
        '再次出发',
      );
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(await notes.read(noteKey), '再次出发');
      expect(await notes.read((accountId: 'another', postId: 'floor')), isNull);
      await tester.tap(find.text('雾海远航'));
      await tester.pumpAndSettle();
      expect(
        find.text('/threads/t1/posts/floor/replies?post=reply'),
        findsOneWidget,
      );
      expect(repo.checks, ['reply']);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('旧城夜话'));
      await tester.pumpAndSettle();
      expect(find.text('/threads/t1?post=floor'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      repo.hidden = true;
      await tester.tap(find.text('旧城夜话'));
      await tester.pumpAndSettle();
      expect(find.text('旧城夜话'), findsNothing);
      expect(find.text('内容已不可查看'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('post-bookmark-remove-floor')),
      );
      await tester.pumpAndSettle();
      expect(repo.writes, isEmpty);
      await tester.tap(find.byKey(const Key('post-bookmark-remove-confirm')));
      await tester.pumpAndSettle();
      expect(repo.writes, [('floor', false)]);
      expect(find.text('内容已不可查看'), findsNothing);
      expect(await notes.read(noteKey), isNull);
    });
  }

  testWidgets('回复入口先查后确认，切换账号后不能沿用旧确认框写入', (tester) async {
    final repo = _Repository()..saved = false;
    final container = ProviderContainer(
      overrides: [
        postBookmarksEnabledProvider.overrideWithValue(true),
        postBookmarkRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: postBookmarkAction(
                  context,
                  ref,
                  'reply',
                  isReply: true,
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(repo.checks, ['reply']);
    expect(repo.writes, isEmpty);
    repo.writeFailure = const ApiFailure.invalidResponse(
      diagnosticCode: 'post_bookmarks_invalid_write',
    );
    await tester.tap(find.byKey(const Key('post-bookmark-confirm')));
    await tester.pumpAndSettle();
    expect(repo.writes, [('reply', true)]);
    expect(find.text('收藏操作失败，请重新查看。'), findsOneWidget);
    expect(find.textContaining('post_bookmarks_invalid_write'), findsNothing);
    repo.writeFailure = null;
    await tester.tap(find.byKey(const Key('post-bookmark-confirm')));
    await tester.pumpAndSettle();
    expect(repo.checks, ['reply', 'reply']);
    expect(repo.writes, hasLength(1));
    await tester.tap(find.byKey(const Key('post-bookmark-confirm')));
    await tester.pumpAndSettle();
    expect(repo.writes, [('reply', true), ('reply', true)]);
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('取消收藏这条回复？'), findsOneWidget);
    container.read(contentVisibilityRevisionProvider.notifier).advance();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('post-bookmark-confirm')), findsNothing);
    expect(repo.writes, hasLength(2));
  });
}

class _Repository implements PostBookmarkRepository {
  bool saved = true;
  bool hidden = false;
  bool failNextPage = false;
  ApiFailure? statusFailure;
  ApiFailure? writeFailure;
  Completer<bool>? pending;
  final cursors = <String?>[];
  final writes = <(String, bool)>[];
  final checks = <String>[];

  @override
  Future<CursorPage<PostBookmark>> fetchPage({String? cursor}) async {
    cursors.add(cursor);
    if (cursor != null && failNextPage) {
      failNextPage = false;
      throw const ApiFailure(businessCode: 40007);
    }
    return cursor == null
        ? const CursorPage(
            items: [
              PostBookmark(
                postId: 'floor',
                threadId: 't1',
                threadTitle: '旧城夜话',
                subthreadTitle: '夜市',
                floorNumber: 7,
                preview: '雨声渐渐停了，夜市的灯亮了。',
              ),
            ],
            cursor: 'opaque+',
            hasMore: true,
          )
        : const CursorPage(
            items: [
              PostBookmark(
                postId: 'reply',
                threadId: 't1',
                threadTitle: '雾海远航',
                subthreadTitle: '启程',
                floorNumber: 8,
                parentPostId: 'floor',
                replyNumber: 3,
                preview: '我们到港口了。',
              ),
            ],
            hasMore: false,
          );
  }

  @override
  Future<bool> status(String postId) async {
    checks.add(postId);
    if (statusFailure case final error?) throw error;
    if (hidden) throw const ApiFailure(businessCode: 40403);
    if (pending != null) return pending!.future;
    return saved;
  }

  @override
  Future<void> setSaved(String postId, {required bool saved}) async {
    writes.add((postId, saved));
    if (writeFailure case final error?) throw error;
    this.saved = saved;
  }
}

class _Catalog extends Fake implements BookmarkFolderCatalog {
  @override
  Future<List<BookmarkFolderItem>> fetchFolders() async => [
    BookmarkFolderItem(
      id: 'default',
      name: '默认',
      isDefault: true,
      bookmarkCount: 0,
      createdAt: DateTime.utc(2026),
    ),
  ];
}
