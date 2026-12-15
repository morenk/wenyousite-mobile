import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/features/editor/application/mention_candidate_repository_ports.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';
import '../../support/deterministic_test_fonts.dart';
import 'post_replies_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.tab]) {
    testWidgets('半屏编辑用方向键选同名角色，$key 确认不换行或缩进，保存后重开', (tester) async {
      final repo = await _pump(tester);
      final c = await _open(tester);
      await postRepliesPageTestReplaceComposerText(tester, '前，@同');
      await postRepliesPageTestPumpUi(tester);
      expect(find.text('同名'), findsNWidgets(2));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final item = find.byKey(const Key('mention-user-RP:$_roleB'));
      expect(tester.widget<WenyouSelectionTile>(item).selected, isTrue);
      await tester.sendKeyEvent(key);
      await postRepliesPageTestPumpUi(tester);
      expect(c.document.toPlainText(), '前，\uFFFC \n');
      expect(c.selection.baseOffset, 4);
      expect(find.byKey(const Key('mention-floating-panel')), findsNothing);
      c.replaceText(4, 0, '后', const TextSelection.collapsed(offset: 5));
      await tester.pump();
      await tester.tap(find.byKey(const Key('editor-submit')));
      await postRepliesPageTestPumpUi(tester);
      expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
      final saved = repo.replies.singleWhere((p) => p.id == 'reply-own');
      expect(
        saved.content.replaceAll('&#32;', ' '),
        '前，[@同名](/users/user-peer?rpIdentityId=$_roleB) 后',
      );
      expect(find.text('@同名', findRichText: true), findsOneWidget);
      final reopened = await _open(tester);
      expect(reopened.document.toPlainText(), '前，\uFFFC 后\n');
      expect(reopened.document.root.children, hasLength(1));
      expect(find.byKey(const Key('editor-mention')), findsOneWidget);
      expect(
        reopened.document.toDelta().operations[1].data.toString(),
        contains('?rpIdentityId=$_roleB'),
      );
    });
  }

  testWidgets('半屏编辑 Esc 仅关闭候选，正文和光标不动，再按左键仍能移动', (tester) async {
    await _pump(tester);
    final c = await _open(tester);
    await postRepliesPageTestReplaceComposerText(tester, '前，@同');
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('mention-floating-panel')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('mention-floating-panel')), findsNothing);
    expect(find.byKey(const Key('post-composer-sheet')), findsOneWidget);
    expect(c.document.toPlainText(), '前，@同\n');
    expect(c.selection.baseOffset, 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(c.selection.baseOffset, 3);
  });

  testWidgets('半屏编辑中文组合态按回车不确认提及，提交组词后才允许选中', (tester) async {
    await _pump(tester);
    final c = await _open(tester);
    await postRepliesPageTestReplaceComposerText(tester, '前，@');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '前，@t\n',
        selection: TextSelection.collapsed(offset: 4),
        composing: TextRange(start: 3, end: 4),
      ),
    );
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('mention-floating-panel')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(c.document.toPlainText(), isNot(contains('\uFFFC')));
    await postRepliesPageTestReplaceComposerText(tester, '前，@同');
    await postRepliesPageTestPumpUi(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(c.document.toPlainText(), '前，\uFFFC \n');
    expect(
      c.document.toDelta().operations[1].data.toString(),
      contains('?rpIdentityId=$_roleA'),
    );
  });

  for (final allowed in [false, true]) {
    testWidgets('候选中的“玩家”按服务端授权 $allowed 响应硬键盘，不用旧权限', (tester) async {
      await _pump(
        tester,
        result: MentionCandidatesResult(
          users: const [],
          canMentionAllPlayers: allowed,
        ),
      );
      final c = await _open(tester);
      await postRepliesPageTestReplaceComposerText(tester, '前，@玩家');
      await postRepliesPageTestPumpUi(tester);
      expect(
        find.byKey(const Key('mention-all-players')),
        allowed ? findsOneWidget : findsNothing,
      );
      if (allowed) {
        expect(find.text('仅楼主/协作者'), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      if (allowed) {
        expect(c.document.toPlainText(), '前，\uFFFC \n');
        expect(
          c.document.toDelta().operations[1].data.toString(),
          contains('all_players'),
        );
        expect(find.byKey(const Key('mention-floating-panel')), findsNothing);
      } else {
        expect(c.document.toPlainText(), isNot(contains('\uFFFC')));
        expect(c.document.toPlainText(), contains('@玩家'));
      }
    });
  }

  testWidgets('实体键盘能首尾循环并让长列表当前候选进入可见区', (tester) async {
    final users = List.generate(
      20,
      (index) => MentionCandidate(
        id: 'user-$index',
        username: '用户$index',
        relation: MentionCandidateRelation.player,
      ),
    );
    await _pump(
      tester,
      result: MentionCandidatesResult(
        users: users,
        canMentionAllPlayers: false,
      ),
    );
    final c = await _open(tester);
    await postRepliesPageTestReplaceComposerText(tester, '@');
    await postRepliesPageTestPumpUi(tester);
    for (final (key, index) in [
      (LogicalKeyboardKey.arrowUp, 19),
      (LogicalKeyboardKey.arrowDown, 0),
      (LogicalKeyboardKey.arrowDown, 1),
      (LogicalKeyboardKey.arrowDown, 2),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump();
      final row = find.byKey(Key('mention-user-user-$index'));
      expect(row.hitTestable(), findsOneWidget);
      expect(tester.widget<WenyouSelectionTile>(row).selected, isTrue);
      expect(c.document.toPlainText(), '@\n');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      c.document.toDelta().operations.first.data.toString(),
      contains('user-2'),
    );
  });

  for (final (viewport, inset) in [
    (const Size(360, 850), 0.0),
    (const Size(360, 850), 280.0),
    (const Size(320, 640), 280.0),
  ]) {
    testWidgets('提及候选在 $viewport 留出首行，避开 $inset 键盘和实际编辑工具栏', (tester) async {
      await _pump(tester, viewport: viewport);
      await _open(tester);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.resetViewInsets);
      await postRepliesPageTestPumpUi(tester);
      final dock = find.byKey(const Key('editor-toolbar-dock'));
      final before = tester.getRect(dock);
      await postRepliesPageTestReplaceComposerText(tester, '正文，@同');
      await postRepliesPageTestPumpUi(tester);
      final menu = tester.getRect(
        find.byKey(const Key('mention-floating-panel')),
      );
      expect(menu.bottom, lessThanOrEqualTo(tester.getTopLeft(dock).dy));
      expect(tester.getRect(dock), before);
      final body = find.byKey(const Key('post-composer-body'));
      expect(menu.top, greaterThanOrEqualTo(tester.getTopLeft(body).dy + 48));
      expect(
        find.byKey(const Key('mention-dismiss')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('mention-user-RP:$_roleA')).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (viewport, inset) in [
    (const Size(360, 850), 0.0),
    (const Size(360, 850), 280.0),
    (const Size(412, 820), 310.0),
    (const Size(320, 640), 280.0),
  ]) {
    testWidgets('长文滚动到不同段落后候选让开光标 $viewport 键盘 $inset', (tester) async {
      await _pump(tester, viewport: viewport);
      final c = await _open(tester);
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      addTearDown(tester.view.resetViewInsets);
      await postRepliesPageTestPumpUi(tester);
      for (final n in [0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 36, 68]) {
        final text = '${'第几行正文\n' * n}接着输入，@同';
        await postRepliesPageTestReplaceComposerText(tester, text);
        await postRepliesPageTestPumpUi(tester, 9);
        _expectClearCaret(tester, c, reason: '前面已有 $n 行');
      }
      await tester.tap(find.byKey(const Key('mention-user-RP:$_roleA')));
      await postRepliesPageTestPumpUi(tester);
      expect(c.document.toPlainText(), endsWith('接着输入，\uFFFC \n'));
      expect(find.byKey(const Key('mention-floating-panel')), findsNothing);
    });
  }

  testWidgets('提及查询保持不变时手动滚动和光标换行不用旧悬浮位置', (tester) async {
    await _pump(tester);
    final c = await _open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.resetViewInsets);
    await postRepliesPageTestPumpUi(tester);
    final first = '${'已有上一段\n' * 15}第一处，@同';
    final text = '$first${'\n中间文字' * 14}\n第二处，@同';
    await postRepliesPageTestReplaceComposerText(tester, text);
    await postRepliesPageTestPumpUi(tester, 9);
    _expectClearCaret(tester, c, reason: '文末');
    c.updateSelection(
      TextSelection.collapsed(offset: first.length),
      ChangeSource.local,
    );
    await postRepliesPageTestPumpUi(tester, 9);
    _expectClearCaret(tester, c, reason: '光标回到相同的关键词');
    final raw = tester.state<QuillRawEditorState>(find.byType(QuillRawEditor));
    final render = raw.renderEditor;
    final local = render.getLocalRectForCaret(c.selection.extent);
    final canvas = tester.getRect(find.byKey(const Key('post-composer-body')));
    for (final y in [
      canvas.bottom - 40,
      canvas.top + 24,
      canvas.bottom - 80,
      canvas.center.dy,
      canvas.bottom - 44,
    ]) {
      final current = render.localToGlobal(local.topLeft).dy;
      raw.scrollController.jumpTo(raw.scrollController.offset + current - y);
      await tester.pump();
      expect(render.localToGlobal(local.topLeft).dy, closeTo(y, 1));
      _expectClearCaret(tester, c, reason: '同一查询滚动到 $y');
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await postRepliesPageTestPumpUi(tester);
    expect(c.document.toPlainText(), contains('第一处，\uFFFC \n'));
    expect(c.document.toPlainText(), endsWith('第二处，@同\n'));
  });

  testWidgets('双倍字号的半屏长文还能选择候选并让开光标', (tester) async {
    await _pump(tester);
    final c = await _open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.resetViewInsets);
    await postRepliesPageTestPumpUi(tester);
    await postRepliesPageTestReplaceComposerText(
      tester,
      '${'第几行正文\n' * 18}接着输入，@同',
    );
    await postRepliesPageTestPumpUi(tester, 9);
    _expectClearCaret(tester, c, reason: '双倍字号');
    await tester.tap(find.byKey(const Key('mention-user-RP:$_roleA')));
    await postRepliesPageTestPumpUi(tester);
    expect(c.document.toPlainText(), endsWith('接着输入，\uFFFC \n'));
  });
}

void _expectClearCaret(
  WidgetTester tester,
  QuillController c, {
  required String reason,
}) {
  final render = tester
      .state<QuillRawEditorState>(find.byType(QuillRawEditor))
      .renderEditor;
  final local = render.getLocalRectForCaret(c.selection.extent);
  final caret = local.shift(render.localToGlobal(Offset.zero));
  final menu = tester.getRect(find.byKey(const Key('mention-floating-panel')));
  final dock = tester.getRect(find.byKey(const Key('editor-toolbar-dock')));
  expect(menu.overlaps(caret), isFalse, reason: '$reason，光标 $caret，候选 $menu');
  expect(menu.bottom, lessThanOrEqualTo(dock.top));
  expect(menu.top, greaterThanOrEqualTo(0));
  expect(
    find.byKey(const Key('mention-dismiss')).hitTestable(),
    findsOneWidget,
  );
  expect(
    find.byKey(const Key('mention-user-RP:$_roleA')).hitTestable(),
    findsOneWidget,
  );
  expect(tester.takeException(), isNull);
}

const _roleA = 'c00000000000000000000000a';
const _roleB = 'c00000000000000000000000b';

class _Candidates implements MentionCandidateRepository {
  const _Candidates(this.result);
  final MentionCandidatesResult? result;
  @override
  Future<MentionCandidatesResult> findCandidates({
    required String threadId,
    required String query,
  }) async =>
      result ??
      MentionCandidatesResult(
        users: [
          for (final id in [_roleA, _roleB])
            MentionCandidate(
              id: 'user-peer',
              username: '站内用户',
              relation: MentionCandidateRelation.player,
              candidateKey: 'RP:$id',
              targetIdentityId: id,
              mentionLabel: '同名',
              mentionHref: '/users/user-peer?rpIdentityId=$id',
            ),
        ],
        canMentionAllPlayers: false,
      );
}

Future<PostRepliesPageTestFakePostRepository> _pump(
  WidgetTester tester, {
  MentionCandidatesResult? result,
  Size viewport = const Size(360, 850),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final repo = PostRepliesPageTestFakePostRepository();
  final container = await postRepliesPageTestPostContainer(
    repo,
    userId: 'author-1',
    extraOverrides: [
      mentionCandidateRepositoryProvider.overrideWithValue(_Candidates(result)),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
  await postRepliesPageTestPumpUi(tester);
  return repo;
}

Future<QuillController> _open(WidgetTester tester) async {
  await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
  await postRepliesPageTestPumpUi(tester);
  await tester.tap(find.byKey(const Key('post-card-action-reply-own-edit')));
  await postRepliesPageTestPumpUi(tester);
  return tester
      .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
      .controller;
}
