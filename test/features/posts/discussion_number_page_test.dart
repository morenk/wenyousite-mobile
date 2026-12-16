import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/models/discussion_window.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

import '../../support/deterministic_test_fonts.dart';
import '../threads/thread_detail_page_collaboration_repositories.dart';
import '../threads/thread_detail_page_detail_repository.dart';
import 'post_replies_page_discussion_fixtures.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final replies in [false, true]) {
    for (final cancel in [false, true]) {
      testWidgets(
        '${replies ? '回复' : '主楼'}旧补页未返回时${cancel ? '取消' : '完成'}编号跳转，当前窗口能立即补页',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(360, 800);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final pages = _PendingPages();
          final number = cancel ? Completer<void>() : null;
          if (replies) {
            final posts = _Posts()
              ..pages = pages
              ..numberGate = number;
            final container = await postRepliesPageTestPostContainer(posts);
            addTearDown(container.dispose);
            await tester.pumpWidget(
              postRepliesPageTestPostRepliesApp(container),
            );
          } else {
            final floors = _Floors()
              ..pages = pages
              ..numberGate = number;
            await tester.pumpWidget(threadDetailPageTestDetailApp(floors));
          }
          Future<void> settle() async {
            for (var i = 0; i < 16; i++) {
              await tester.pump(const Duration(milliseconds: 60));
            }
          }

          await settle();
          final count = find.byKey(
            Key(replies ? 'post-replies-count' : 'thread-floors-count'),
          );
          await tester.ensureVisible(count);
          await settle();
          expect(pages.cursors, ['4']);
          await tester.tap(count);
          await settle();
          await tester.enterText(
            find.byKey(const Key('discussion-number-input')),
            '5000',
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('discussion-number-submit')));
          await tester.pump();
          if (cancel) await tester.binding.handlePopRoute();
          await settle();
          final expected = ['4', cancel ? '4' : '5003'];
          expect(pages.cursors, expected, reason: '不能等旧补页完成');
          number?.complete();
          pages.first.complete();
          await settle();
          expect(pages.cursors, expected);
          pages.second.complete();
          await settle();
          expect(pages.cursors, expected);
          final prefix = replies ? 'post-reply-' : 'thread-floor-card-';
          expect(find.byKey(Key('$prefix${expected.last}')), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('${replies ? '回复' : '主楼'}取消慢速编号跳转后立即释放补页，旧结果不能覆盖新跳转', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final gate = Completer<void>();
      final posts = _Posts()..numberGate = gate;
      final floors = _Floors()..numberGate = gate;
      if (replies) {
        final container = await postRepliesPageTestPostContainer(posts);
        addTearDown(container.dispose);
        await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
      } else {
        await tester.pumpWidget(threadDetailPageTestDetailApp(floors));
      }
      await tester.pumpAndSettle();
      final viewport = find.byType(ReadingProgressViewport);
      final count = find.byKey(
        Key(replies ? 'post-replies-count' : 'thread-floors-count'),
      );
      await tester.ensureVisible(count);
      await tester.pumpAndSettle();
      Future<void> submit(String number) async {
        await tester.tap(count);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('discussion-number-input')),
          number,
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('discussion-number-submit')));
        await tester.pump();
      }

      await submit('5000');
      expect(tester.widget<ReadingProgressViewport>(viewport).loading, isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.widget<ReadingProgressViewport>(viewport).loading, isFalse);
      await submit('6000');
      await tester.pumpAndSettle();
      final prefix = replies ? 'post-reply-' : 'thread-floor-card-';
      final target = find.byKey(Key('${prefix}6000'));
      final before = tester.getTopLeft(target);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(Key('${prefix}5000')), findsNothing);
      expect(tester.getTopLeft(target), before);
      expect(replies ? posts.targets : floors.targets, ['5000', '6000']);
    });

    testWidgets('${replies ? '回复' : '主楼'}等待回到刚才时继续滑动，旧结果不抢回视口', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final pending = Completer<void>();
      final posts = _Posts()..returnGate = pending;
      final floors = _Floors()..returnGate = pending;
      if (replies) {
        final container = await postRepliesPageTestPostContainer(posts);
        addTearDown(container.dispose);
        await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
      } else {
        await tester.pumpWidget(threadDetailPageTestDetailApp(floors));
      }
      await tester.pumpAndSettle();
      final prefix = replies ? 'post-reply-' : 'thread-floor-card-';
      final viewport = find.byType(ReadingProgressViewport);
      final first = find.byKey(Key('${prefix}2'));
      await tester.scrollUntilVisible(
        first,
        250,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );
      await tester.ensureVisible(first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discussion-position-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('discussion-number-input')),
        '5000',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('discussion-number-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('回到刚才'));
      await tester.pump();
      expect((replies ? posts.targets : floors.targets).last, isNot('5000'));
      expect(tester.widget<ReadingProgressViewport>(viewport).loading, isTrue);
      await tester.drag(viewport, const Offset(0, -155));
      await tester.pumpAndSettle();
      final reading = tester
          .widget<ReadingProgressViewport>(viewport)
          .controller;
      final before = reading.captureBookmark()!;
      expect(
        tester.widget<ReadingProgressViewport>(viewport).loading,
        isFalse,
        reason: '不必等待失效的定位请求返回即可继续补页',
      );
      pending.complete();
      await tester.pumpAndSettle();
      final after = reading.captureBookmark()!;
      expect(after.id, before.id);
      expect(after.offset, closeTo(before.offset, 1));
      expect(first, findsNothing);
    });
  }

  for (final narrow in [false, true]) {
    for (final replies in [false, true]) {
      testWidgets('${replies ? '回复' : '主楼'}真实页面按编号定位并返回 narrow=$narrow', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(narrow ? 320 : 360, 800);
        tester.platformDispatcher.textScaleFactorTestValue = narrow ? 2 : 1;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        ProviderContainer? postContainer;
        final posts = _Posts();
        final floors = _Floors();
        if (replies) {
          final container = await postRepliesPageTestPostContainer(posts);
          postContainer = container;
          addTearDown(container.dispose);
          await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
        } else {
          await tester.pumpWidget(threadDetailPageTestDetailApp(floors));
        }
        await tester.pumpAndSettle();
        final prefix = replies ? 'post-reply-' : 'thread-floor-card-';
        final first = find.byKey(Key('${prefix}2'));
        await tester.scrollUntilVisible(
          first,
          250,
          scrollable: find
              .byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await tester.ensureVisible(first);
        await tester.pumpAndSettle();
        final before = tester.getTopLeft(first).dy;
        final capsule = find.byKey(const Key('discussion-position-button'));
        if (capsule.evaluate().isNotEmpty) {
          await tester.tap(capsule);
        } else {
          await tester.tap(
            find.byKey(
              Key(replies ? 'post-replies-count' : 'thread-floors-count'),
            ),
          );
        }
        await tester.pumpAndSettle();
        expect(find.text(replies ? '跳转到回复' : '跳转到楼层'), findsOneWidget);
        expect(find.text('最早'), findsNothing);
        expect(find.text('中间'), findsNothing);
        expect(find.text('最新'), findsNothing);
        await tester.enterText(
          find.byKey(const Key('discussion-number-input')),
          '5000',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('discussion-number-submit')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('${prefix}5000')), findsOneWidget);
        expect(find.byKey(const Key('discussion-number-input')), findsNothing);
        final requests = replies ? posts.targets : floors.targets;
        expect(requests.where((id) => id == '5000').length, 1);
        if (replies) {
          await tester.drag(
            find.byKey(const Key('post-replies-list')),
            const Offset(0, -95),
          );
          await tester.pumpAndSettle();
          final reading = tester
              .widget<ReadingProgressViewport>(
                find.byType(ReadingProgressViewport),
              )
              .controller;
          final bookmark = reading.captureBookmark()!;
          await postContainer!
              .read(postRepliesPageTestProvider(postContainer).notifier)
              .loadAdjacent(before: true);
          await tester.pumpAndSettle();
          expect(reading.captureBookmark()!.id, bookmark.id);
          expect(
            reading.captureBookmark()!.offset,
            closeTo(bookmark.offset, 1),
          );
        }
        expect(find.text('回到刚才'), findsOneWidget);
        await tester.tap(find.text('回到刚才'));
        await tester.pumpAndSettle();
        expect(first, findsOneWidget);
        expect((tester.getTopLeft(first).dy - before).abs(), lessThan(2));
        // 删除后再次输入原编号：面板原位报错，现有窗口和阅读位置保持。
        posts.unavailableNumber = 5000;
        floors.unavailableNumber = 5000;
        await tester.tap(find.byKey(const Key('discussion-position-button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('discussion-number-input')),
          '5000',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('discussion-number-submit')));
        await tester.pumpAndSettle();
        expect(find.text('该编号已不可见'), findsOneWidget);
        expect(
          find.byKey(const Key('discussion-number-input')),
          findsOneWidget,
        );
        expect(first, findsOneWidget);
        await tester.tap(find.byTooltip(replies ? '关闭跳转到回复' : '关闭跳转到楼层'));
        await tester.pumpAndSettle();
        expect((tester.getTopLeft(first).dy - before).abs(), lessThan(2));
        expect(tester.takeException(), isNull);
      });
    }
  }
}

List<int> _numbers(int? target) => List.generate(
  20,
  (index) => (target == null || target < 20 ? 1 : target - 5) + index,
);

class _PendingPages {
  final cursors = <String>[];
  final first = Completer<void>();
  final second = Completer<void>();

  Future<List<int>> numbers(int? target, String? cursor) async {
    if (cursor == null) {
      return List.generate(3, (index) => (target ?? 1) + index);
    }
    cursors.add(cursor);
    await (cursors.length == 1 ? first : second).future;
    return List.generate(10, (index) => int.parse(cursor) + index);
  }

  String? after(int? target, String? cursor) =>
      cursor == null ? '${(target ?? 1) + 3}' : null;
}

class _Posts extends PostRepliesPageTestFakePostRepository {
  _PendingPages? pages;
  final targets = <String>[];
  Completer<void>? numberGate;
  Completer<void>? returnGate;
  int? unavailableNumber;
  @override
  Future<DiscussionWindow<PostItem>> fetchReplyWindow({
    required String rootPostId,
    int? number,
    String? postId,
    String? cursor,
    int limit = 20,
    PostReplyOrder order = PostReplyOrder.oldest,
    String? authorId,
  }) async {
    final target = number ?? (postId == null ? null : int.parse(postId));
    if (target != null) targets.add('$target');
    if (number == 5000 && numberGate != null) await numberGate!.future;
    if (postId != null && returnGate != null) await returnGate!.future;
    if (target != null && target == unavailableNumber) {
      throw const ApiFailure(userMessage: '该编号已不可见', httpStatus: 404);
    }
    final numbers =
        await pages?.numbers(target, cursor) ??
        (cursor == null
            ? _numbers(target)
            : List.generate(20, (index) => int.parse(cursor) + index));
    return DiscussionWindow(
      items: numbers
          .map(
            (n) => PostItem(
              id: '$n',
              threadId: 'thread',
              subthreadId: 'subthread',
              author: postRepliesPageTestAuthor,
              content: '回复 $n\n正文第二行\n第三行',
              version: 1,
              createdAt: postRepliesPageTestRootCreatedAt,
              updatedAt: postRepliesPageTestRootCreatedAt,
              isBody: false,
              isDeleted: false,
              replyNumber: n,
              parentPostId: 'root',
            ),
          )
          .toList(),
      total: 10000,
      maxNumber: 10000,
      targetId: target?.toString(),
      targetNumber: target,
      beforeCursor: pages == null && target != null && target > 20
          ? '${target - 25}'
          : null,
      afterCursor: pages?.after(target, cursor),
    );
  }
}

class _Floors extends ThreadDetailPageTestFakeThreadDetailRepository {
  _PendingPages? pages;
  final targets = <String>[];
  Completer<void>? numberGate;
  Completer<void>? returnGate;
  int? unavailableNumber;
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
    final target = number ?? (postId == null ? null : int.parse(postId));
    if (target != null) targets.add('$target');
    if (number == 5000 && numberGate != null) await numberGate!.future;
    if (postId != null && returnGate != null) await returnGate!.future;
    if (target != null && target == unavailableNumber) {
      throw const ApiFailure(userMessage: '该编号已不可见', httpStatus: 404);
    }
    final numbers = await pages?.numbers(target, cursor) ?? _numbers(target);
    return DiscussionWindow(
      afterCursor: pages?.after(target, cursor),
      items: numbers
          .map(
            (n) => ThreadFloorModel(
              id: '$n',
              floorNumber: n,
              author: threadDetailPageTestAuthor,
              body: ThreadBodyModel(markdown: '楼层 $n\n正文第二行\n第三行'),
              createdAt: threadDetailPageTestRecentFixtureTime,
              isDeleted: false,
              replyCount: 0,
              replies: const [],
            ),
          )
          .toList(),
      total: 10000,
      maxNumber: 10000,
      targetId: target?.toString(),
      targetNumber: target,
    );
  }
}
