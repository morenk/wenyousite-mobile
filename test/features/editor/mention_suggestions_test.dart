import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/features/editor/data/mention_candidate_repository.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_embed_builders.dart';
import 'package:wenyousite_mobile/features/editor/presentation/mention_suggestions.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';
import '../../support/deterministic_test_fonts.dart';

void main() {
  testWidgets('跨行与原子提及后 IME 组合输入保持 Emoji 和插入坐标', (tester) async {
    final session = RichEditorSession(
      initialMarkdown: '第一行\n\n[@旧](/users/user-old) 😀 ',
      onMarkdownChanged: (_) {},
    );
    addTearDown(session.dispose);
    addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
    final controller = session.controller;
    final plainText = controller.document.toPlainText();
    final prefix = plainText.substring(0, plainText.length - 1);
    final repository = _FakeRepository();
    controller.updateSelection(
      TextSelection.collapsed(offset: prefix.length),
      ChangeSource.local,
    );
    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: session.focusNode,
      threadId: 'thread-1',
      withEditorCanvas: true,
    );
    session.focusNode.requestFocus();
    await tester.pump();
    for (final composing in ['a', '爱']) {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '$prefix@$composing\n',
          selection: TextSelection.collapsed(offset: prefix.length + 2),
          composing: TextRange(
            start: prefix.length + 1,
            end: prefix.length + 2,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();
      expect(repository.queries.last, ('thread-1', composing));
      expect(controller.document.toPlainText(), '$prefix@$composing\n');
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(const Key('mention-user-user-default')));
    await tester.pump();
    expect(controller.document.toPlainText(), '$prefix\uFFFC \n');
    expect(controller.selection.baseOffset, prefix.length + 2);
    expect(await session.flush(), isTrue);
    expect(
      session.localMarkdown,
      '第一行\n\n[@旧](/users/user-old) 😀 [@温油用户](/users/user-default)&#32;',
    );
    final reopened = RichEditorSession(
      initialMarkdown: session.localMarkdown,
      onMarkdownChanged: (_) {},
    );
    addTearDown(reopened.dispose);
    expect(reopened.controller.document.toPlainText(), '$prefix\uFFFC \n');
    expect(tester.takeException(), isNull);
    session.focusNode.unfocus();
    await tester.pump();
  });

  for (final cursor in [-1, 8, 80]) {
    testWidgets('文档缩短后的失效光标 $cursor 不查询提及且不改正文', (tester) async {
      final document = Document.fromDelta(
        Delta()
          ..insert('a')
          ..insert('@b', {'bold': true})
          ..insert('\n'),
      );
      final controller = QuillController(
        document: document,
        selection: TextSelection.collapsed(offset: cursor),
      );
      final before = document.toDelta().toJson();
      final repository = _FakeRepository();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      await _pumpPanel(
        tester,
        repository: repository,
        controller: controller,
        focusNode: focusNode,
        threadId: 'thread-1',
      );
      await tester.pump(const Duration(milliseconds: 2));
      expect(tester.takeException(), isNull);
      expect(repository.queries, isEmpty);
      expect(document.toDelta().toJson(), before);
    });
  }

  for (final dark in [false, true]) {
    testWidgets('同名角色明暗菜单只插入第二个稳定目标 $dark', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const roleA = 'c00000000000000000000000a';
      const roleB = 'c00000000000000000000000b';
      final repository = _FakeRepository(
        result: MentionCandidatesResult(
          users: [
            for (final role in [roleA, roleB])
              MentionCandidate(
                id: 'user-peer',
                username: '站内用户',
                relation: MentionCandidateRelation.player,
                candidateKey: 'RP:$role',
                targetIdentityId: role,
                mentionLabel: '同名',
                mentionHref: '/users/user-peer?rpIdentityId=$role',
              ),
          ],
          canMentionAllPlayers: false,
        ),
      );
      final controller = _controller('@');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);
      await _pumpPanel(
        tester,
        repository: repository,
        controller: controller,
        focusNode: focusNode,
        threadId: 'thread-1',
        dark: dark,
      );
      await tester.pump(const Duration(milliseconds: 2));
      expect(find.text('同名'), findsNWidgets(2));
      expect(find.byType(WenyouAvatar), findsNWidgets(2));
      expect(find.textContaining('1/2'), findsOneWidget);
      expect(find.textContaining('2/2'), findsOneWidget);
      await expectLater(
        find.byKey(const Key('mention-floating-panel')),
        matchesGoldenFile(
          'goldens/mention_peers_360_${dark ? 'dark' : 'light'}.png',
        ),
      );
      await tester.tap(
        find.byKey(const Key('mention-user-RP:c00000000000000000000000b')),
      );
      await tester.pump();
      expect(
        MarkdownDeltaCodec.encode(controller.document.toDelta()),
        '[@同名](/users/user-peer?rpIdentityId=$roleB) ',
      );
    });
  }

  setUpAll(loadDeterministicTestFonts);

  testWidgets('候选列表不继承页面顶端安全区造成空白', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 96);
    addTearDown(tester.view.resetPadding);
    final controller = _controller('@');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    await _pumpPanel(
      tester,
      repository: _FakeRepository(
        result: const MentionCandidatesResult(
          users: [],
          canMentionAllPlayers: true,
        ),
      ),
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
    );
    await tester.pump(const Duration(milliseconds: 2));
    final list = find.byKey(const Key('mention-results'));
    final first = find.byKey(const Key('mention-all-players'));
    expect(
      tester.getTopLeft(first).dy - tester.getTopLeft(list).dy,
      lessThanOrEqualTo(4),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('长 RP 名称按 Unicode 字符查询并保留前文插入账号节点', (tester) async {
    final nickname = '😀' * 24;
    final repository = _FakeRepository(
      result: MentionCandidatesResult(
        users: [
          MentionCandidate(
            id: 'user-rp',
            username: '真实账号',
            rpNickname: nickname,
            relation: MentionCandidateRelation.player,
          ),
        ],
        canMentionAllPlayers: false,
      ),
    );
    final controller = _controller('前面的正文 @$nickname');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
    );
    await tester.pump(const Duration(milliseconds: 2));

    expect(repository.queries, [('thread-1', nickname)]);
    expect(find.text('@真实账号 · 帖内玩家'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mention-user-user-rp')));
    await tester.pump();
    expect(
      MarkdownDeltaCodec.encode(controller.document.toDelta()),
      '前面的正文 [@$nickname](/users/user-rp) ',
    );
  });

  testWidgets('输入 @ 后查询主题候选并插入规范用户节点', (tester) async {
    final repository = _FakeRepository(
      result: const MentionCandidatesResult(
        users: [
          MentionCandidate(
            id: 'user-alice',
            username: 'Alice',
            relation: MentionCandidateRelation.following,
          ),
        ],
        canMentionAllPlayers: true,
      ),
    );
    final controller = _controller('你好 @');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
    );
    await tester.pump(const Duration(milliseconds: 2));

    expect(find.byKey(const Key('mention-all-players')), findsOneWidget);
    expect(find.byKey(const Key('mention-user-user-alice')), findsOneWidget);
    expect(repository.queries, [('thread-1', '')]);

    await tester.tap(find.byKey(const Key('mention-user-user-alice')));
    await tester.pump();

    expect(find.byKey(const Key('mention-suggestions')), findsNothing);
    expect(
      MarkdownDeltaCodec.encode(controller.document.toDelta()),
      '你好 [@Alice](/users/user-alice) ',
    );
    expect(controller.selection.baseOffset, 5);
  });

  testWidgets('只有服务端授权时显示并插入全体玩家节点', (tester) async {
    final repository = _FakeRepository(
      result: const MentionCandidatesResult(
        users: [],
        canMentionAllPlayers: true,
      ),
    );
    final controller = _controller('@全');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
    );
    await tester.pump(const Duration(milliseconds: 2));

    await tester.tap(find.byKey(const Key('mention-all-players')));
    await tester.pump();

    expect(MarkdownDeltaCodec.encode(controller.document.toDelta()), '@全体玩家 ');
  });

  testWidgets('新主题没有服务端上下文时明确提示先保存且不请求候选', (tester) async {
    final repository = _FakeRepository();
    final controller = _controller('@');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: null,
    );

    expect(find.byKey(const Key('mention-context-required')), findsOneWidget);
    expect(find.textContaining('先保存到云端草稿'), findsOneWidget);
    expect(repository.queries, isEmpty);
  });

  testWidgets('失败展示请求 ID 并可按同一查询重试', (tester) async {
    final repository = _FakeRepository(failOnce: true);
    final controller = _controller('@温');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
    );
    await tester.pump(const Duration(milliseconds: 2));

    expect(find.textContaining('问题编号：mention-request-id'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mention-retry')));
    await tester.pump();

    expect(find.byKey(const Key('mention-results')), findsOneWidget);
    expect(repository.queries, [('thread-1', '温'), ('thread-1', '温')]);
  });

  for (final width in const [320.0, 360.0, 400.0]) {
    testWidgets('$width dp 提及候选浮在键盘上方且不改变正文画布', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final repository = _FakeRepository(
        result: const MentionCandidatesResult(
          users: [
            MentionCandidate(
              id: 'user-alice',
              username: 'Alice',
              relation: MentionCandidateRelation.following,
            ),
            MentionCandidate(
              id: 'user-bob',
              username: 'Bob',
              relation: MentionCandidateRelation.player,
            ),
            MentionCandidate(
              id: 'user-carol',
              username: 'Carol',
              relation: MentionCandidateRelation.following,
            ),
          ],
          canMentionAllPlayers: true,
        ),
      );
      final controller = _controller('正文');
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await _pumpPanel(
        tester,
        repository: repository,
        controller: controller,
        focusNode: focusNode,
        threadId: 'thread-1',
        withEditorCanvas: true,
      );
      focusNode.requestFocus();
      await tester.pump();
      final canvas = find.byKey(const Key('mention-test-canvas'));
      final canvasSize = tester.getSize(canvas);
      controller.replaceText(
        2,
        0,
        ' @',
        const TextSelection.collapsed(offset: 4),
      );
      await tester.pump(const Duration(milliseconds: 2));

      final panel = find.byKey(const Key('mention-floating-panel'));
      expect(panel, findsOneWidget);
      expect(tester.getSize(canvas), canvasSize);
      expect(tester.getSize(panel).height, lessThanOrEqualTo(200));
      expect(
        tester.getBottomRight(panel).dy,
        lessThanOrEqualTo(640 - 280 - 48 - 16 + 0.1),
      );
      expect(find.bySemanticsLabel(RegExp('提及候选')), findsOneWidget);
      expect(focusNode.hasFocus, isTrue);
      expect(controller.selection.baseOffset, 4);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('mention-dismiss')));
      await tester.pump();
      expect(panel, findsNothing);
      expect(focusNode.hasFocus, isTrue);
      expect(tester.getSize(canvas), canvasSize);
      semantics.dispose();
    });
  }

  testWidgets('360dp 键盘写作的提及候选保持轻量浮层视觉基线', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final repository = _FakeRepository(
      result: const MentionCandidatesResult(
        users: [
          MentionCandidate(
            id: 'user-alice',
            username: 'Alice',
            relation: MentionCandidateRelation.following,
          ),
          MentionCandidate(
            id: 'user-bob',
            username: 'Bob',
            relation: MentionCandidateRelation.player,
          ),
        ],
        canMentionAllPlayers: true,
      ),
    );
    final controller = _controller('接下来交给 @');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
      withEditorCanvas: true,
    );
    focusNode.requestFocus();
    // 先提交焦点变更，再等待提及防抖与候选加载。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();
    expect(find.byKey(const Key('mention-user-user-alice')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await expectLater(
      find.byKey(const Key('mention-floating-panel')),
      matchesGoldenFile('goldens/mention_suggestions_floating_360.png'),
    );
  });

  testWidgets('320dp 大字号提及候选保持可滚动且无布局溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final repository = _FakeRepository(
      result: const MentionCandidatesResult(
        users: [
          MentionCandidate(
            id: 'user-alice',
            username: '很长的关注用户名',
            relation: MentionCandidateRelation.following,
          ),
          MentionCandidate(
            id: 'user-bob',
            username: '很长的玩家用户名',
            relation: MentionCandidateRelation.player,
          ),
          MentionCandidate(
            id: 'user-carol',
            username: '另一位玩家',
            relation: MentionCandidateRelation.player,
          ),
        ],
        canMentionAllPlayers: true,
      ),
    );
    final controller = _controller('@');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);

    await _pumpPanel(
      tester,
      repository: repository,
      controller: controller,
      focusNode: focusNode,
      threadId: 'thread-1',
      textScaler: const TextScaler.linear(2),
    );
    await tester.pump(const Duration(milliseconds: 2));

    expect(find.byKey(const Key('mention-floating-panel')), findsOneWidget);
    expect(find.byKey(const Key('mention-results')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('mention-floating-panel'))).height,
      lessThanOrEqualTo(200),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('320dp 双倍字号查找失败后可以滚动到重试且不溢出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetViewInsets);
    final repository = _FakeRepository(failOnce: true);
    final c = _controller('@温');
    final f = FocusNode();
    addTearDown(c.dispose);
    addTearDown(f.dispose);
    await _pumpPanel(
      tester,
      repository: repository,
      controller: c,
      focusNode: f,
      threadId: 'thread-1',
      textScaler: const TextScaler.linear(2),
    );
    await tester.pump(const Duration(milliseconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('mention-request-id'), findsOneWidget);
    final retry = find.byKey(const Key('mention-retry'));
    await tester.ensureVisible(retry);
    await tester.pump();
    await tester.tap(retry);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('mention-user-user-default')), findsOneWidget);
    expect(repository.queries, [('thread-1', '温'), ('thread-1', '温')]);
    expect(tester.takeException(), isNull);
  });
}

QuillController _controller(String text) {
  final document = Document.fromDelta(MarkdownDeltaCodec.decode(text).delta);
  return QuillController(
    document: document,
    selection: TextSelection.collapsed(offset: text.length),
  );
}

Future<void> _pumpPanel(
  WidgetTester tester, {
  required _FakeRepository repository,
  required QuillController controller,
  required FocusNode focusNode,
  required String? threadId,
  bool withEditorCanvas = false,
  bool dark = false,
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        mentionCandidateRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(textScaler: textScaler),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: Stack(
              children: [
                if (withEditorCanvas)
                  Positioned.fill(
                    child: SizedBox(
                      key: const Key('mention-test-canvas'),
                      child: QuillEditor(
                        controller: controller,
                        focusNode: focusNode,
                        scrollController: ScrollController(),
                        config: QuillEditorConfig(
                          expands: true,
                          scrollable: true,
                          embedBuilders: wenyouEditorEmbedBuilders(),
                        ),
                      ),
                    ),
                  ),
                MentionSuggestions(
                  controller: controller,
                  focusNode: focusNode,
                  threadId: threadId,
                  enabled: true,
                  debounce: Duration.zero,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

class _FakeRepository implements MentionCandidateRepository {
  _FakeRepository({
    this.result = const MentionCandidatesResult(
      users: [
        MentionCandidate(
          id: 'user-default',
          username: '温油用户',
          relation: MentionCandidateRelation.player,
        ),
      ],
      canMentionAllPlayers: false,
    ),
    this.failOnce = false,
  });

  final MentionCandidatesResult result;
  final bool failOnce;
  final List<(String, String)> queries = [];
  int _attempts = 0;

  @override
  Future<MentionCandidatesResult> findCandidates({
    required String threadId,
    required String query,
  }) async {
    queries.add((threadId, query));
    _attempts += 1;
    if (failOnce && _attempts == 1) {
      throw const ApiFailure(
        userMessage: '候选加载失败。',
        requestId: 'mention-request-id',
      );
    }
    return result;
  }
}
