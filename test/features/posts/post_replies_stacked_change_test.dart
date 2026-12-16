import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_controllers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_thread_context_ports.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_replies_content.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_replies_page.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/scripted_http_client_adapter.dart';
import 'post_replies_page_discussion_fixtures.dart';
import 'post_replies_resume_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  const permission = PostThreadContext(isPrivate: false, canManageThread: true);
  for (final pin in [false, true]) {
    testWidgets('同父楼${pin ? '置顶' : '删除'}请求成功前已退出第二页，前页仍同步结果', (tester) async {
      final h = RepliesResumeHarness(
        threadContextLookup: (_) async => permission,
      );
      addTearDown(h.close);
      await h.mount(tester);
      final before = await h.readAt(tester, 14);
      final navigator = Navigator.of(
        tester.element(find.byType(PostRepliesPage)),
      );
      final popped = navigator.push<void>(
        MaterialPageRoute(
          builder: (context) =>
              const PostRepliesPage(threadId: 'thread', rootPostId: 'root'),
        ),
      );
      await pumpReplies(tester);
      await pumpReplies(tester);
      final gate = h.pendingMutation = Completer<ScriptedHttpResponse>();
      final list = tester.widget<PostDiscussionList>(
        find.byType(PostDiscussionList),
      );
      if (pin) {
        list.onTogglePin(list.state.root!);
      } else {
        list.onDelete(
          list.state.replies.singleWhere((reply) => reply.id == 'reply-13'),
          false,
        );
        await pumpReplies(tester);
        await tester.tap(find.text('删除').last);
      }
      await pumpReplies(tester);
      final actions = postActionControllerProvider('thread');
      expect(h.container.read(actions).isBusy, isTrue);
      navigator.pop();
      await pumpReplies(tester);
      await popped;
      expect(find.byType(PostRepliesPage, skipOffstage: false), findsOneWidget);
      if (pin) {
        h.pinned = true;
      } else {
        h.removed.add(13);
      }
      gate.complete(
        ScriptedHttpResponse.json(
          RepliesResumeHarness.envelope({'message': 'ok'}),
        ),
      );
      await pumpReplies(tester);
      await pumpReplies(tester);
      expect(
        h.postRequests.where((request) => request.method != 'GET'),
        hasLength(1),
      );
      expect(h.container.read(actions).isBusy, isFalse);
      expect(h.container.read(actions).failure, isNull);
      if (pin) {
        expect(h.state.root?.isPinned, isTrue);
      } else {
        expect(h.state.replies.any((reply) => reply.id == 'reply-13'), isFalse);
      }
      h.expectBookmark(tester, before);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('同一楼层切换账号后，权限尚未就绪或临时失败时不沿用原账号管理入口', (tester) async {
    final next = Completer<PostThreadContext>();
    var switched = false;
    final h = RepliesResumeHarness(
      threadContextLookup: (_) =>
          switched ? next.future : Future.value(permission),
    );
    addTearDown(h.close);
    await h.mount(tester);
    PostDiscussionList list() =>
        tester.widget<PostDiscussionList>(find.byType(PostDiscussionList));
    expect(list().canManageThread, isTrue);
    switched = true;
    await h.container
        .read(sessionControllerProvider.notifier)
        .authenticate(postRepliesPageTestTokensFor('author-2'));
    await pumpReplies(tester);
    final during = list().canManageThread;
    next.completeError(StateError('新账号读取失败'));
    await pumpReplies(tester);
    expect([during, list().canManageThread], [false, false]);
  });
}
