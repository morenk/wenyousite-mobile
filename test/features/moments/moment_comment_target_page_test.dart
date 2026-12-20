import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_repository_ports.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_detail_comment_body.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_detail_page.dart';

void main() {
  testWidgets('手动快翻后迟到的动态深链不能拉回位置', (tester) async {
    final pending = Completer<MomentCommentContext>();
    await tester.pumpWidget(
      _app(
        _TargetRepository(contextFuture: pending.future, rootCount: 12),
        targetCommentId: 'late-target',
      ),
    );
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final quick = tester
        .widget<ReadingProgressViewport>(find.byType(ReadingProgressViewport))
        .controller;
    quick.setKeyboardFocus(true);
    await tester.pump();
    quick.beginDrag(0.3);
    await tester.pump();
    await tester.pump();
    quick.endDrag(0.3);
    await tester.pump();
    final stopped = quick.scrollController.offset;
    expect(stopped, greaterThan(100));
    final root = _root(
      id: 'late-target',
      content: '迟到的目标评论',
      createdAt: DateTime.utc(2026, 8, 1),
    );
    pending.complete(MomentCommentContext(root: root, target: root));
    await tester.pumpAndSettle();
    expect(quick.scrollController.offset, closeTo(stopped, 1));
  });
  for (final isReply in [false, true]) {
    testWidgets('动态${isReply ? '楼中楼' : '主评论'}长内容定位保留作者开头', (tester) async {
      final content = List.filled(80, '较长的评论正文，开头不能滚出阅读区。').join('\n');
      final reply = _comment(
        id: 'long-reply',
        parentId: 'long-root',
        content: content,
        createdAt: DateTime.utc(2026, 8, 1),
      );
      final root = _root(
        id: 'long-root',
        content: isReply ? '主评论上下文' : content,
        createdAt: DateTime.utc(2026, 8, 1),
        replyCount: isReply ? 1 : 0,
        replies: isReply ? [reply] : [],
      );
      final targetId = isReply ? reply.id : root.id;
      await tester.pumpWidget(
        _app(
          _TargetRepository(
            context: MomentCommentContext(
              root: root,
              target: isReply ? reply : root,
            ),
          ),
          targetCommentId: targetId,
        ),
      );
      await tester.pumpAndSettle();
      final target = tester.getRect(
        find.byKey(ValueKey('target-frame-$targetId')),
      );
      final viewport = tester.getRect(find.byType(CustomScrollView));
      expect(target.height, greaterThan(viewport.height));
      expect(target.top, closeTo(viewport.top, 1));
    });
  }
  for (final cancel in [true, false]) {
    testWidgets('定位评论删除${cancel ? '取消保留原文' : '成功结束定位且不报错'}', (tester) async {
      final root = _root(
        id: 'root-target',
        content: '待删评论',
        createdAt: DateTime.utc(2026, 8, 25),
        canDelete: true,
      );
      final repository = _TargetRepository(
        context: MomentCommentContext(root: root, target: root),
      );
      final router = GoRouter(
        initialLocation: '/moments/moment-1?comment=root-target',
        routes: [
          GoRoute(
            path: '/moments/:id',
            builder: (context, state) => MomentDetailPage(
              momentId: state.pathParameters['id']!,
              targetCommentId: state.uri.queryParameters['comment'],
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [momentRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final body = tester.widget<MomentCommentBody>(
        find.byWidgetPredicate(
          (widget) =>
              widget is MomentCommentBody && widget.comment.id == 'root-target',
        ),
      );
      body.onDelete!();
      await tester.pumpAndSettle();
      if (cancel) {
        expect(
          tester.widget<AlertDialog>(find.byType(AlertDialog)).content,
          isNull,
        );
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(repository.removed, isFalse);
        expect(find.text('待删评论'), findsOneWidget);
      } else {
        await tester.tap(
          find.byKey(const Key('moment-comment-delete-confirm')),
        );
        await tester.pumpAndSettle();
        expect(repository.removed, isTrue);
        expect(
          router.routeInformationProvider.value.uri.queryParameters['comment'],
          isNull,
        );
        expect(find.text('目标评论已不可见'), findsNothing);
        expect(find.text('待删评论'), findsNothing);
        expect(find.text('普通评论 0'), findsOneWidget);
      }
    });
  }
  testWidgets('普通动态详情不请求评论上下文', (tester) async {
    final repository = _TargetRepository();

    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();

    expect(find.text('普通评论 0'), findsOneWidget);
    expect(repository.contextCalls, 0);
  });

  testWidgets('消息定位等待上下文和远端回复布局，不先显示正文或中途经过的评论', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final pending = Completer<MomentCommentContext>();
    final repository = _TargetRepository(
      contextFuture: pending.future,
      rootCount: 60,
    );
    await tester.pumpWidget(_app(repository, targetCommentId: 'reply-target'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('动态正文').hitTestable(), findsNothing);
    final reply = _comment(
      id: 'reply-target',
      parentId: 'remote',
      content: '消息指定的回复',
      createdAt: DateTime.utc(2026, 8, 1, 12),
    );
    pending.complete(
      MomentCommentContext(
        root: _root(
          id: 'remote',
          content: '消息所属的评论',
          createdAt: DateTime.utc(2026, 8, 1),
          replyCount: 1,
          replies: [reply],
        ),
        target: reply,
      ),
    );
    final cover = find.byKey(const Key('discussion-target-cover'));
    final transition = find.byKey(const Key('discussion-target-transition'));
    final target = find.text('消息指定的回复');
    double? firstTop;
    var previousOpacity = 1.0;
    for (var frame = 0; frame < 50; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final opacity = cover.evaluate().isEmpty
          ? 0.0
          : tester.widget<FadeTransition>(transition).opacity.value;
      expect(opacity, lessThanOrEqualTo(previousOpacity));
      previousOpacity = opacity;
      if (opacity == 1) {
        expect(find.text('普通评论 0').hitTestable(), findsNothing);
        continue;
      }
      final top = tester.getTopLeft(target).dy;
      firstTop ??= top;
      expect(top, closeTo(firstTop, 1));
    }
    expect(firstTop, isNotNull);
    expect(cover, findsNothing);
    expect(target.hitTestable(), findsOneWidget);
    expect(repository.commentCalls, 1);
    expect(repository.replyCalls, 0);
    final beforeDrag = tester.getTopLeft(target).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 80));
    await tester.pumpAndSettle();
    expect(repository.commentCalls, 1);
    final movement = tester.getTopLeft(target).dy - beforeDrag;
    expect(movement, inInclusiveRange(1, 81));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(repository.commentCalls, 2);
    expect(find.text('下一页评论 0'), findsOneWidget);
    expect(cover, findsNothing);
  });

  testWidgets('远端楼中楼目标直接注入、展开、滚动并只框选目标回复', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final target = _comment(
      id: 'reply-target',
      parentId: 'root-target',
      content: '目标回复',
      createdAt: DateTime.utc(2026, 8, 1, 12),
    );
    final repository = _TargetRepository(
      context: MomentCommentContext(
        root: _root(
          id: 'root-target',
          content: '目标主评论',
          createdAt: DateTime.utc(2026, 8, 1, 11),
          replyCount: 7,
          replies: [target],
        ),
        target: target,
      ),
      rootCount: 28,
    );

    await tester.pumpWidget(_app(repository, targetCommentId: 'reply-target'));
    await tester.pumpAndSettle();

    expect(repository.contextCalls, 1);
    expect(repository.commentCalls, 1);
    expect(repository.replyCalls, 0);
    expect(find.text('目标主评论'), findsOneWidget);
    expect(find.text('目标回复').hitTestable(), findsOneWidget);
    expect(
      tester
              .getTopLeft(
                find.byKey(const Key('moment-comment-card-reply-target')),
              )
              .dx -
          tester
              .getTopLeft(
                find.byKey(const Key('moment-comment-card-root-target')),
              )
              .dx,
      greaterThanOrEqualTo(24),
    );
    expect(
      find.byKey(const ValueKey('target-frame-reply-target')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('target-frame-root-target')),
      findsNothing,
    );
    expect(find.text('展开楼中楼（6 条）'), findsOneWidget);
    final expandAction = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('展开楼中楼（6 条）'),
        matching: find.byType(TextButton),
      ),
    );
    expect(
      expandAction.style?.textStyle?.resolve(const <WidgetState>{})?.fontWeight,
      FontWeight.w400,
    );
  });

  testWidgets('目标评论不可见时保留动态与普通评论且不提供重试', (tester) async {
    final repository = _TargetRepository(
      contextError: const ApiFailure(
        userMessage: '请求失败',
        httpStatus: 404,
        businessCode: 40415,
      ),
    );

    await tester.pumpWidget(
      _app(repository, targetCommentId: 'hidden-comment'),
    );
    await tester.pumpAndSettle();

    expect(find.text('动态正文'), findsOneWidget);
    expect(find.text('普通评论 0'), findsOneWidget);
    expect(find.text('目标评论已不可见'), findsOneWidget);
    expect(find.byKey(const Key('moment-comment-target-retry')), findsNothing);
  });

  testWidgets('评论上下文临时失败时保留正文并可单独重试定位', (tester) async {
    final repository = _TargetRepository(
      contextError: const ApiFailure(
        userMessage: '温油站暂时不可用，请稍后重试。',
        httpStatus: 503,
        requestId: 'request-503',
      ),
    );

    await tester.pumpWidget(_app(repository, targetCommentId: 'reply-target'));
    await tester.pumpAndSettle();

    expect(find.text('动态正文'), findsOneWidget);
    expect(find.text('普通评论 0'), findsOneWidget);
    expect(find.textContaining('问题编号：request-503'), findsOneWidget);
    final retry = find.byKey(const Key('moment-comment-target-retry'));
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(repository.contextCalls, 2);
  });

  testWidgets('详情下拉刷新会同步失效并重读评论定位上下文', (tester) async {
    final target = MomentComment(
      id: 'root-target',
      momentId: 'moment-1',
      author: _author,
      content: '目标主评论',
      deleted: false,
      canDelete: false,
      createdAt: DateTime.utc(2026, 8, 25, 11),
    );
    final repository = _TargetRepository(
      context: MomentCommentContext(
        root: _root(
          id: 'root-target',
          content: '目标主评论',
          createdAt: target.createdAt,
        ),
        target: target,
      ),
    );
    await tester.pumpWidget(_app(repository, targetCommentId: 'root-target'));
    await tester.pumpAndSettle();
    expect(repository.contextCalls, 1);

    final refresh = tester
        .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
        .show();
    await tester.pumpAndSettle();
    await refresh;

    expect(repository.contextCalls, 2);
  });
}

Widget _app(_TargetRepository repository, {String? targetCommentId}) {
  return ProviderScope(
    overrides: [momentRepositoryProvider.overrideWithValue(repository)],
    child: MaterialApp(
      theme: AppTheme.light,
      home: MomentDetailPage(
        momentId: 'moment-1',
        targetCommentId: targetCommentId,
      ),
    ),
  );
}

class _TargetRepository extends Fake implements MomentRepository {
  _TargetRepository({
    this.context,
    this.contextFuture,
    this.contextError,
    this.rootCount = 1,
  });

  final MomentCommentContext? context;
  final Future<MomentCommentContext>? contextFuture;
  final Object? contextError;
  final int rootCount;
  var contextCalls = 0;
  var commentCalls = 0;
  var replyCalls = 0;
  bool removed = false;

  @override
  Future<void> removeComment(String momentId, String commentId) async {
    removed = true;
  }

  @override
  Future<MomentDetail> fetchDetail(String momentId) async => _detail();

  @override
  Future<CursorPage<MomentRootComment>> fetchComments({
    required String momentId,
    required MomentCommentOrder order,
    String? authorId,
    String? cursor,
    int limit = 20,
  }) async {
    commentCalls++;
    if (cursor != null) {
      return CursorPage(
        items: [
          for (var index = 0; index < 6; index++)
            _root(
              id: 'next-$index',
              content: '下一页评论 $index',
              createdAt: DateTime.utc(2026, 8, 10, 12, 10 - index),
            ),
        ],
        hasMore: false,
      );
    }
    return CursorPage(
      items: [
        for (var index = 0; index < rootCount; index++)
          _root(
            id: 'ordinary-$index',
            content: '普通评论 $index',
            createdAt: DateTime.utc(
              2026,
              8,
              25,
              12,
            ).subtract(Duration(minutes: index)),
          ),
      ],
      hasMore: rootCount > limit,
      cursor: rootCount > limit ? 'ordinary-next' : null,
    );
  }

  @override
  Future<List<MomentAuthor>> fetchCommentAuthors(String momentId) async => [];

  @override
  Future<MomentCommentContext> fetchCommentContext({
    required String momentId,
    required String commentId,
  }) async {
    contextCalls += 1;
    if (removed) {
      throw const ApiFailure(
        userMessage: '评论不存在',
        httpStatus: 404,
        businessCode: 40415,
      );
    }
    final error = contextError;
    if (error != null) throw error;
    return contextFuture ?? context!;
  }

  @override
  Future<CursorPage<MomentComment>> fetchReplies({
    required String momentId,
    required String rootCommentId,
    required MomentCommentOrder order,
    String? authorId,
    String? cursor,
    int limit = 20,
  }) async {
    replyCalls += 1;
    return const CursorPage(items: [], hasMore: false);
  }
}

const _author = MomentAuthor(id: 'user-1', username: '测试用户', level: 1);

MomentDetail _detail() {
  final createdAt = DateTime.utc(2026, 8, 25, 12);
  return MomentDetail(
    card: MomentCard(
      id: 'moment-1',
      author: _author,
      title: '测试动态',
      contentExcerpt: '动态正文',
      coverType: MomentCoverType.text,
      textCoverTheme: MomentTextCoverTheme.rose,
      imageCount: 0,
      likeCount: 0,
      commentCount: 30,
      bookmarkCount: 0,
      tipTotal: '0',
      viewerLiked: false,
      viewerBookmarked: false,
      createdAt: createdAt,
      updatedAt: createdAt,
    ),
    content: '动态正文',
    images: const [],
    version: 1,
    canEdit: true,
    canDelete: true,
  );
}

MomentComment _comment({
  required String id,
  required String parentId,
  required String content,
  required DateTime createdAt,
}) {
  return MomentComment(
    id: id,
    momentId: 'moment-1',
    author: _author,
    content: content,
    parentCommentId: parentId,
    deleted: false,
    canDelete: false,
    createdAt: createdAt,
  );
}

MomentRootComment _root({
  required String id,
  required String content,
  required DateTime createdAt,
  int replyCount = 0,
  bool canDelete = false,
  List<MomentComment> replies = const [],
}) {
  return MomentRootComment(
    id: id,
    momentId: 'moment-1',
    author: _author,
    content: content,
    deleted: false,
    canDelete: canDelete,
    createdAt: createdAt,
    replyCount: replyCount,
    replies: replies,
  );
}
