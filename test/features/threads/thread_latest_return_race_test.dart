import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/models/discussion_window.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_detail_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final latestFirst in [true, false]) {
    for (final replyFirst in [true, false]) {
      final first = replyFirst ? '先收到最新回复' : '先读到原楼';
      testWidgets(
        latestFirst ? '查找最新发言时选择回到刚才，$first也不再打开回复' : '回到刚才时再次选择最新，$first也不再换楼',
        (tester) async {
          final repository = _PendingRepository();
          await tester.pumpWidget(
            threadDetailPageTestDetailRouterApp(repository),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('第一层内容'));
          await tester.pumpAndSettle();
          final latest = find.byKey(const Key('thread-detail-latest'));
          await tester.tap(latest);
          await tester.pumpAndSettle();
          final back = find.text('回到刚才');
          expect(back, findsOneWidget);
          expect(find.text('目标楼层内容'), findsOneWidget);
          await tester.tap(latestFirst ? latest : back);
          await tester.pump();
          await tester.tap(latestFirst ? back : latest);
          await tester.pump();
          expect(repository.returnReads, 1);
          expect(repository.latestThreadIds, ['thread-1', 'thread-1']);
          void finishLatest() => repository.secondLatest.complete(
            ThreadLatestPostModel(
              id: 'reply-latest',
              threadId: 'thread-1',
              subthreadId: 'subthread-1',
              parentPostId: 'floor-1',
              createdAt: threadDetailPageTestRecentFixtureTime,
            ),
          );
          if (replyFirst) {
            finishLatest();
          } else {
            repository.returnToFloor.complete();
          }
          await tester.pump();
          for (var frame = 0; frame < 32; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          if (replyFirst) {
            repository.returnToFloor.complete();
          } else {
            finishLatest();
          }
          await tester.pumpAndSettle();
          final reply = find.text('thread-1/floor-1/reply-latest');
          if (latestFirst) {
            expect(reply, findsNothing);
            expect(find.text('第一层内容'), findsOneWidget);
          } else {
            expect(reply, findsOneWidget);
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            expect(find.text('目标楼层内容'), findsOneWidget);
          }
        },
      );
    }
  }
}

class _PendingRepository
    extends ThreadDetailPageTestFakeThreadDetailRepository {
  _PendingRepository() : super(sideFloors: [threadDetailPageTestTargetFloor]);

  final returnToFloor = Completer<void>();
  final secondLatest = Completer<ThreadLatestPostModel>();
  int returnReads = 0;

  @override
  Future<ThreadLatestPostModel> fetchLatestPost(String threadId) {
    if (latestThreadIds.isEmpty) return super.fetchLatestPost(threadId);
    latestThreadIds.add(threadId);
    return secondLatest.future;
  }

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
    if (postId == 'floor-1') {
      returnReads++;
      await returnToFloor.future;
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
