import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/discussion_window.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';
import 'package:wenyousite_mobile/features/posts/application/post_identity_preference_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_thread_context_ports.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_replies_page.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_ports.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/thread_identity_fixtures.dart';
import 'post_replies_page_test_support.dart';

const _role = PostAuthor(
  id: 'author-1',
  username: '自己',
  level: 3,
  rpIdentity: RpIdentity(id: 'rp-1', nickname: '星海领航员'),
);
PostItem _reply(int number, {String parent = 'root'}) {
  final created = DateTime.utc(2026, 8, 20, 12, number);
  return PostItem(
    id: 'r$number',
    threadId: 'thread',
    subthreadId: 'subthread',
    author: number == 1 ? postRepliesPageTestOtherAuthor : _role,
    content: number == 1 ? '远处的信标终于亮起。' : '收到，准备出发。',
    version: 1,
    createdAt: created,
    updatedAt: created,
    isBody: false,
    isDeleted: false,
    replyNumber: number,
    parentPostId: parent,
    replyToPostId: number == 1 ? 'root' : 'r1',
    replyToAuthor: number == 1
        ? postRepliesPageTestRootAuthor
        : postRepliesPageTestOtherAuthor,
  );
}

class _Repository extends PostRepliesPageTestFakePostRepository {
  _Repository() : super(initialReplies: [_reply(1), _reply(2)]);
  final lookups = <String>[];
  bool missing = false;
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
    if (postId != null) {
      lookups.add(postId);
      if (missing) {
        throw const ApiFailure(httpStatus: 404, userMessage: '原回复已不可见');
      }
    }
    return super.fetchReplyWindow(
      rootPostId: rootPostId,
      number: number,
      postId: postId,
      cursor: cursor,
      limit: limit,
      order: order,
      authorId: authorId,
    );
  }
}

const _page = Key('discussion');

class _Roles extends Mock implements ThreadIdentityRepository {
  @override
  Future<ThreadIdentityCollection> list(String threadId) async =>
      identityTestCollection(
        ThreadIdentityState(
          threadId: threadId,
          userId: 'author-1',
          enabled: true,
          eligible: true,
          canEdit: true,
          accountName: '站内用户',
          identityToken: 'confirmed',
          display: const RpIdentity(id: 'my-role', nickname: '白夜'),
        ),
      );
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  PostRepliesPageTestFakePostRepository repository, {
  bool dark = false,
  bool guest = false,
  bool roles = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(dark ? 320 : 360, 720);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final container = await postRepliesPageTestPostContainer(
    repository,
    userId: guest ? null : 'author-1',
    identityRepository: roles ? _Roles() : null,
    extraOverrides: [
      if (roles)
        postThreadContextProvider('thread').overrideWith(
          (ref) async => const PostThreadContext(
            isPrivate: false,
            canManageThread: false,
            supportsRpIdentity: true,
          ),
        ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: RepaintBoundary(
        key: _page,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark : AppTheme.light,
          home: PostRepliesPage(
            threadId: 'thread',
            rootPostId: 'root',
            timeReference: DateTime(2026, 12, 29),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<QuillEditor> _compose(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('post-card-r2')));
  await tester.pumpAndSettle();
  expect(find.text('回复 @星海领航员'), findsOneWidget);
  expect(find.text('#8 楼 · 回复 #2'), findsOneWidget);
  expect(find.widgetWithText(OutlinedButton, '查看原文'), findsOneWidget);
  await postRepliesPageTestReplaceComposerText(tester, '我在这里，继续向前。');
  await tester.pumpAndSettle();
  return tester.widget<QuillEditor>(
    find.byKey(const Key('post-composer-body')),
  );
}

void main() {
  setUpAll(loadDeterministicTestFonts);
  testWidgets('双倍字回复同时看清对方和自身扮演身份', (tester) async {
    final container = await _open(
      tester,
      _Repository(),
      dark: true,
      roles: true,
      scale: 2,
    );
    await container
        .read(postIdentityPreferenceStoreProvider)
        .write('author-1', 'thread', 'my-role');
    await tester.ensureVisible(find.byKey(const Key('post-card-r2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('post-card-r2')));
    await tester.pumpAndSettle();
    expect(find.text('回复 @星海领航员'), findsOneWidget);
    expect(find.text('我的身份'), findsOneWidget);
    expect(find.text('白夜'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '查看原文'), findsOneWidget);
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('post-composer-body')),
    );
    editor.focusNode.unfocus();
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(_page),
      matchesGoldenFile('goldens/reply-role-dark-320-2x.png'),
    );
    expect(tester.takeException(), isNull);
  });
  for (final dark in [false, true]) {
    final mode = dark ? 'dark-320' : 'light-360';
    testWidgets('回复标题显示当前历史身份与固定编号，临时展开原文不丢内容和选区 $mode', (tester) async {
      final repository = _Repository();
      await _open(tester, repository, dark: dark);
      await expectLater(
        find.byKey(_page),
        matchesGoldenFile('goldens/reply-reference-$mode.png'),
      );
      final editor = await _compose(tester);
      final selection = editor.controller.selection;
      expect(editor.focusNode.hasFocus, isTrue);
      await tester.tap(find.byKey(const Key('post-reply-target')));
      await tester.pumpAndSettle();
      expect(find.text('原文'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(WenyouSheetBody),
          matching: find.textContaining('收到，准备出发。', findRichText: true),
        ),
        findsWidgets,
      );
      await expectLater(
        find.byKey(_page),
        matchesGoldenFile('goldens/reply-original-$mode.png'),
      );
      await tester.tap(find.byTooltip('关闭原文'));
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.controller.selection, selection);
      expect(editor.controller.document.toPlainText().trim(), '我在这里，继续向前。');
      expect(repository.createInputs, isEmpty);
      editor.focusNode.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(_page),
        matchesGoldenFile('goldens/reply-destination-$mode.png'),
      );
    });
  }
  testWidgets('游客可定位原回复并返回，长按账号只看可取消，不会发帖', (tester) async {
    final repository = _Repository();
    await _open(tester, repository, guest: true);
    await tester.longPress(find.byKey(const Key('post-author-avatar-r2')));
    await tester.pumpAndSettle();
    expect(find.text('只看 @自己'), findsOneWidget);
    expect(find.byKey(const Key('post-card-r1')), findsNothing);
    await tester.tap(find.text('回复 @他人'));
    await tester.pumpAndSettle();
    expect(repository.lookups, ['r1', 'r1']);
    expect(find.text('回到刚才'), findsOneWidget);
    await tester.tap(find.text('回到刚才'));
    await tester.pumpAndSettle();
    expect(repository.lookups.last, 'r2');
    expect(find.text('只看 @自己'), findsOneWidget);
    await tester.tap(find.byTooltip('取消只看'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('post-card-r1')), findsOneWidget);
    expect(repository.createInputs, isEmpty);
  });

  testWidgets('被回复内容删除不注入相邻回复，当前页仍可编辑', (tester) async {
    final repository = _Repository()..missing = true;
    await _open(tester, repository);
    await tester.tap(find.text('回复 @他人'));
    await tester.pumpAndSettle();
    expect(find.text('原回复已不可见'), findsOneWidget);
    expect(find.byKey(const Key('post-card-r2')), findsOneWidget);
    expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
  });

  testWidgets('查看原文独立重试，父楼不符时不展示，切换可见范围立即移除原文', (tester) async {
    var requests = 0;
    final repository = PostRepliesPageTestFakePostRepository(
      initialReplies: [_reply(2)],
      onFetchPost: (id) async {
        if (id == 'root') return postRepliesPageTestRoot;
        requests++;
        if (requests == 1) throw const ApiFailure(userMessage: '加载失败');
        return _reply(2, parent: requests == 2 ? 'other' : 'root');
      },
    );
    final container = await _open(tester, repository);
    final editor = await _compose(tester);
    await tester.tap(find.byKey(const Key('post-reply-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('加载失败，重试'));
    await tester.pumpAndSettle();
    expect(find.text('原文已不可见'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭原文'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('post-reply-target')));
    await tester.pumpAndSettle();
    expect(find.text('原文已不可见'), findsNothing);
    expect(requests, 3);
    container.read(visibilityCacheInvalidatorProvider)();
    await tester.pumpAndSettle();
    expect(find.text('原文已不可见'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭原文'));
    await tester.pumpAndSettle();
    expect(editor.controller.document.toPlainText().trim(), '我在这里，继续向前。');
  });
}
