import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/features/editor/application/mention_candidate_repository_ports.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_embed_builders.dart';
import 'package:wenyousite_mobile/features/editor/presentation/mention_suggestions.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

void main() {
  for (final mark in [
    {'code': true},
    {'link': 'https://example.com'},
  ]) {
    testWidgets('提及的查询不能跨过 $mark 保护的文字', (tester) async {
      final h = await _harness(tester);
      h.c.compose(
        Delta()
          ..insert('@')
          ..insert('阿', mark)
          ..insert('明'),
        const TextSelection.collapsed(offset: 3),
        ChangeSource.local,
      );
      h.c.updateSelection(
        const TextSelection.collapsed(offset: 3),
        ChangeSource.local,
      );
      await h.show();
      expect(h.repository.queries, isEmpty);
      expect(h.panel, findsNothing);
    });
  }

  testWidgets('超长姓名前的非 BMP 汉字仍是单词边界', (tester) async {
    final h = await _harness(tester);
    h.type('之前𠮷@${'😀' * 24}');
    await h.show();
    expect(h.repository.queries, isEmpty);
    expect(h.panel, findsNothing);
  });

  for (final all in [false, true]) {
    for (final spaces in ['', ' ', '  ']) {
      testWidgets('提及全体 $all 只补缺失分隔符并可单独撤销、重做，原空格数 ${spaces.length}', (
        tester,
      ) async {
        final h = await _harness(tester, initial: '前$spaces后');
        h.c.updateSelection(
          const TextSelection.collapsed(offset: 1),
          ChangeSource.local,
        );
        h.type(all ? ' @全' : ' @阿');
        await h.show();
        expect(h.panel, findsOneWidget);
        final before = h.c.document.toDelta().toJson();
        final key = all ? 'mention-all-players' : 'mention-user-u1';
        await tester.tap(find.byKey(Key(key)));
        await tester.pump();
        final extra = spaces.length > 1 ? ' ' : '';
        final text = '前 \uFFFC $extra后';
        expect(h.c.document.toPlainText(), '$text\n');
        expect(h.c.selection.baseOffset, 4);
        final atom = all ? '@全体玩家' : '[@阿明](/users/u1)';
        expect(await h.session.flush(), isTrue);
        expect(
          h.session.localMarkdown.replaceAll('&#32;', ' '),
          '前 $atom $extra后',
        );
        h.type('续');
        await h.show();
        expect(h.panel, findsNothing);
        expect(h.c.document.history.stack.undo, hasLength(3));
        h.c.undo();
        expect(h.c.document.toPlainText(), '$text\n');
        h.c.undo();
        expect(h.c.document.toDelta().toJson(), before);
        expect(h.c.selection.baseOffset, 4);
        h.c.undo();
        expect(h.c.document.toPlainText(), '前$spaces后\n');
        h.c.redo();
        h.c.redo();
        expect(h.c.selection.baseOffset, 4);
        expect(h.c.document.toPlainText(), '$text\n');
        h.c.redo();
        expect(h.c.document.toPlainText(), '前 \uFFFC 续$extra后\n');
        await h.show();
      });
    }
  }

  testWidgets('旧候选回调不能在新关键词等待时替换新文字', (tester) async {
    final h = await _harness(tester);
    h.type('@');
    await h.show();
    final old = h.userTap;
    h.type('甲');
    old();
    expect(h.c.document.toPlainText(), '@甲\n');
    await h.show();
    expect(h.panel, findsOneWidget);
  });
  testWidgets('可见性变化重新加载，旧角色和全体玩家均不可插入', (tester) async {
    final h = await _harness(tester);
    h.type('@');
    await h.show();
    final old = h.userTap;
    final oldAll = h.tile('mention-all-players').onTap!;
    h.repository.result = const MentionCandidatesResult.empty();
    h.container.read(contentVisibilityRevisionProvider.notifier).advance();
    await h.show();
    oldAll();
    old();
    expect(h.c.document.toPlainText(), '@\n');
    expect(h.repository.queries, hasLength(2));
    expect(find.byKey(const Key('mention-empty')), findsOneWidget);
  });
  testWidgets('提及新写暂停时，残留角色不展示，全体玩家仍按服务端授权', (tester) async {
    final h = await _harness(tester);
    h.repository.result = const MentionCandidatesResult(
      users: [_user],
      canMentionAllPlayers: true,
      identitiesUnavailable: true,
    );
    h.type('@');
    await h.show();
    expect(find.byKey(const Key('mention-user-u1')), findsNothing);
    expect(find.byKey(const Key('mention-all-players')), findsOneWidget);
  });
  testWidgets('按名称中间的“玩家”可找到并插入获准的全体玩家', (tester) async {
    final h = await _harness(tester);
    h.type('@玩家');
    await h.show();
    await tester.tap(find.byKey(const Key('mention-all-players')));
    await h.show();
    expect(h.c.document.toPlainText(), '\uFFFC \n');
    expect(h.session.localMarkdown, '@全体玩家&#32;');
  });
  testWidgets('失焦后关闭，不接受旧点击，不抢回焦点', (tester) async {
    final h = await _harness(tester);
    h.type('@');
    await h.show();
    final old = h.userTap;
    h.session.focusNode.unfocus();
    await h.show();
    expect(h.session.focusNode.hasFocus, isFalse);
    expect(h.panel, findsNothing);
    old();
    await tester.pump();
    expect(h.c.document.toPlainText(), '@\n');
    expect(h.session.focusNode.hasFocus, isFalse);
  });
  testWidgets('关闭后同查询不重开，删除再输入相同 @ 能重开', (tester) async {
    final h = await _harness(tester);
    h.type('@');
    await h.show();
    await tester.tap(find.byKey(const Key('mention-dismiss')));
    h.c.updateSelection(h.c.selection, ChangeSource.local);
    h.session.focusNode.unfocus();
    await h.show();
    h.session.focusNode.requestFocus();
    await h.show();
    expect(h.panel, findsNothing);
    h.c.replaceText(0, 1, '', const TextSelection.collapsed(offset: 0));
    h.type('@');
    await h.show();
    expect(h.panel, findsOneWidget);
  });

  testWidgets('账号变化时关闭旧候选，不用新身份发送上一份查询', (tester) async {
    final h = await _harness(tester);
    h.type('@阿');
    await h.show();
    final old = h.userTap;
    h.container.updateOverrides([
      mentionCandidateRepositoryProvider.overrideWithValue(h.repository),
      sessionScopeProvider.overrideWithValue(
        const SessionScope(accountId: 'other', generation: 2),
      ),
    ]);
    await h.show();
    old();
    expect(h.repository.queries, ['阿']);
    expect(h.c.document.toPlainText(), '@阿\n');
    expect(h.panel, findsNothing);
  });

  testWidgets('切换主题并刷新相同关键词时不响应旧菜单回调', (tester) async {
    final thread = ValueNotifier<String>('first');
    addTearDown(thread.dispose);
    final h = await _harness(tester, thread: thread);
    h.type('@阿');
    await h.show();
    final old = h.userTap;
    thread.value = 'second';
    await h.show();
    expect(h.repository.threads, ['first', 'second']);
    old();
    expect(h.c.document.toPlainText(), '@阿\n');
    h.userTap();
    await h.show();
    expect(h.c.document.toPlainText(), '\uFFFC \n');
  });

  testWidgets('切到只读状态或移动光标后旧点击不可替换新正文', (tester) async {
    final h = await _harness(tester);
    h.type('@阿');
    await h.show();
    final old = h.userTap;
    h.c.readOnly = true;
    old();
    expect(h.c.document.toPlainText(), '@阿\n');
    h.c.readOnly = false;
    h.c.updateSelection(
      const TextSelection.collapsed(offset: 1),
      ChangeSource.local,
    );
    old();
    await h.show();
    expect(h.c.document.toPlainText(), '@阿\n');
    expect(h.c.selection.baseOffset, 1);
    expect(h.repository.queries, ['阿', '']);
  });
}

const _user = MentionCandidate(
  id: 'u1',
  username: '阿明',
  relation: MentionCandidateRelation.player,
);

class _Repository implements MentionCandidateRepository {
  final queries = <String>[];
  final threads = <String>[];
  MentionCandidatesResult result = const MentionCandidatesResult(
    users: [_user],
    canMentionAllPlayers: true,
  );
  @override
  Future<MentionCandidatesResult> findCandidates({
    required String threadId,
    required String query,
  }) async {
    threads.add(threadId);
    queries.add(query);
    return result;
  }
}

class _Harness {
  _Harness(this.tester, this.session, this.container, this.repository);
  final WidgetTester tester;
  final RichEditorSession session;
  final ProviderContainer container;
  final _Repository repository;
  QuillController get c => session.controller;
  Finder get panel => find.byKey(const Key('mention-floating-panel'));
  WenyouSelectionTile tile(String id) =>
      tester.widget<WenyouSelectionTile>(find.byKey(Key(id)));
  VoidCallback get userTap => tile('mention-user-u1').onTap!;
  void type(String text) {
    final pos = c.selection.baseOffset;
    c.replaceText(
      pos,
      0,
      text,
      TextSelection.collapsed(offset: pos + text.length),
    );
  }

  Future<void> show() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 15));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
  }
}

Future<_Harness> _harness(
  WidgetTester tester, {
  String initial = '',
  ValueNotifier<String>? thread,
}) async {
  final currentThread = thread ?? ValueNotifier('thread');
  if (thread == null) {
    addTearDown(currentThread.dispose);
  }
  final repo = _Repository();
  final container = ProviderContainer(
    overrides: [
      mentionCandidateRepositoryProvider.overrideWithValue(repo),
      sessionScopeProvider.overrideWithValue(
        const SessionScope(accountId: 'author', generation: 1),
      ),
    ],
  );
  final s = RichEditorSession(
    initialMarkdown: initial,
    onMarkdownChanged: (_) {},
  );
  addTearDown(container.dispose);
  addTearDown(s.dispose);
  addTearDown(() async => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates:
            FlutterQuillLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: QuillEditor(
                  controller: s.controller,
                  focusNode: s.focusNode,
                  scrollController: s.scrollController,
                  config: QuillEditorConfig(
                    expands: true,
                    scrollable: true,
                    embedBuilders: wenyouEditorEmbedBuilders(),
                  ),
                ),
              ),
              ValueListenableBuilder<String>(
                valueListenable: currentThread,
                builder: (context, id, _) => MentionSuggestions(
                  controller: s.controller,
                  focusNode: s.focusNode,
                  threadId: id,
                  enabled: true,
                  debounce: const Duration(milliseconds: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  s.focusNode.requestFocus();
  await tester.pump();
  return _Harness(tester, s, container, repo);
}
