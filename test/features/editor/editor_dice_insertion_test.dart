import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_layout.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  final more = find.byKey(const Key('editor-more'));
  final dice = find.byKey(const Key('editor-dice'));
  final insert = find.byKey(const Key('editor-dice-insert'));
  final tray = find.byKey(const Key('editor-dice-tray'));
  Finder field(String id) => find.descendant(
    of: find.byKey(Key('editor-dice-$id')),
    matching: find.byType(TextField),
  );
  TextField input(WidgetTester tester, String id) =>
      tester.widget<TextField>(field(id));

  RichEditorSession create([String text = '前旧名后']) {
    final session = RichEditorSession(
      initialMarkdown: text,
      onMarkdownChanged: (_) {},
    );
    addTearDown(session.dispose);
    return session;
  }

  Future<void> pump(
    WidgetTester tester,
    RichEditorSession session, {
    bool primary = false,
    bool enabled = true,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: WenyouEditorToolbar(
              controller: session.controller,
              editorFocusNode: session.focusNode,
              enabled: enabled,
              onSaveDraft: () async {},
              onInsertImage: () async {},
              layout: primary
                  ? EditorToolbarLayout.custom(
                      primary: [EditorTool.dice],
                      expanded: [],
                    )
                  : const EditorToolbarLayout.defaults(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    if (dice.evaluate().isEmpty) {
      await tester.tap(more);
      await tester.pumpAndSettle();
    }
    await tester.tap(dice);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(insert);
    await tester.pumpAndSettle();
  }

  for (final (id, value, message) in const [
    ('quantity', '1.2', '骰子数需为 1～100'),
    ('quantity', '1e2', '骰子数需为 1～100'),
    ('quantity', '-2', '骰子数需为 1～100'),
    ('sides', '10000', '面数需为 2～1000'),
    ('sides', '0x20', '面数需为 2～1000'),
    ('modifier', '-100001', '修正需为 -10000～10000'),
    ('modifier', '+3.5', '修正需为 -10000～10000'),
  ]) {
    testWidgets('$id 非整数或越界 $value 不得变成另一个有效值，焦点返回出错字段', (tester) async {
      final session = create();
      await pump(tester, session);
      await open(tester);
      await tester.enterText(field(id), value);
      await tester.tap(field(id == 'quantity' ? 'sides' : 'quantity'));
      await confirm(tester);
      expect(tray, findsOneWidget);
      expect(find.text(message), findsOneWidget);
      expect(input(tester, id).controller!.text, value);
      expect(input(tester, id).focusNode!.hasFocus, isTrue);
      expect(session.controller.document.history.hasUndo, isFalse);
    });
  }

  testWidgets('可粘贴前导零和首尾空格，修正留空为零，键盘提交只记规范值', (tester) async {
    final session = create();
    await pump(tester, session, primary: true);
    await open(tester);
    expect(
      input(tester, 'quantity').controller!.selection,
      const TextSelection(baseOffset: 0, extentOffset: 1),
    );
    tester.testTextInput.enterText(' 0002 ');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(input(tester, 'sides').focusNode!.hasFocus, isTrue);
    tester.testTextInput.enterText(' 00006 ');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(input(tester, 'modifier').focusNode!.hasFocus, isTrue);
    tester.testTextInput.enterText(' ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(await session.flush(), isTrue);
    expect(
      session.localMarkdown,
      matches(RegExp(r'^\[\[dice:v1:[0-9a-f-]{36}:2d6\]\]前旧名后$')),
    );
    await open(tester);
    expect(find.text('2d6 = ? · 1/20'), findsOneWidget);
    expect(input(tester, 'modifier').controller!.text, '0');
  });

  testWidgets('粘贴跨行数字不能把两行拼成一枚有效的骰子', (tester) async {
    final session = create();
    await pump(tester, session);
    await open(tester);
    await tester.enterText(field('quantity'), '1\n2');
    await confirm(tester);
    expect(input(tester, 'quantity').controller!.text, '1 2');
    expect(find.text('骰子数需为 1～100'), findsOneWidget);
    expect(session.controller.document.history.hasUndo, isFalse);
  });

  testWidgets('修正多项错误时依次提示剩余字段，保留输入并接受合法边界', (tester) async {
    final session = create();
    await pump(tester, session);
    await open(tester);
    await tester.enterText(field('quantity'), '2.5');
    await tester.enterText(field('sides'), '1001');
    await tester.enterText(field('modifier'), '-10001');
    await confirm(tester);
    expect(find.text('骰子数需为 1～100'), findsOneWidget);
    await tester.enterText(field('quantity'), '100');
    await tester.pumpAndSettle();
    expect(find.text('面数需为 2～1000'), findsOneWidget);
    await confirm(tester);
    expect(input(tester, 'sides').focusNode!.hasFocus, isTrue);
    await tester.enterText(field('sides'), '1000');
    await tester.pumpAndSettle();
    expect(find.text('修正需为 -10000～10000'), findsOneWidget);
    await confirm(tester);
    expect(input(tester, 'modifier').focusNode!.hasFocus, isTrue);
    await tester.enterText(field('modifier'), '-10000');
    await tester.pumpAndSettle();
    expect(find.text('100d1000-10000 = ? · 0/20'), findsOneWidget);
    await confirm(tester);
    expect(await session.flush(), isTrue);
    expect(session.localMarkdown, contains(':100d1000-10000]]'));
  });

  testWidgets('360dp 默认字号可直接点到 d100，七项面数都保留 48dp 触控区域', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = create();
    await pump(tester, session);
    await open(tester);
    final rail = tester.getRect(
      find.byKey(const Key('editor-dice-quick-sides')),
    );
    for (final sides in [4, 6, 8, 10, 12, 20, 100]) {
      final chip = find.byKey(Key('editor-dice-quick-d$sides'));
      expect(tester.getSize(chip).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));
      expect(tester.getTopRight(chip).dx, lessThanOrEqualTo(rail.right + 0.01));
      expect(chip.hitTestable(), findsOneWidget);
    }
    await tester.tap(find.byKey(const Key('editor-dice-quick-d100')));
    await tester.pumpAndSettle();
    expect(find.text('1d100 = ? · 0/20'), findsOneWidget);
  });

  for (final method in ['下一项', '触摸', '提交', '滚离后再次提交']) {
    testWidgets('320dp 两倍字号，$method 可把修正字段滚入键盘上方', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 440);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final session = create();
      await pump(tester, session, textScale: 2);
      await open(tester);
      final scroll = find.byKey(const Key('editor-task-tray-scroll'));
      final modifier = field('modifier');
      switch (method) {
        case '下一项':
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          await tester.testTextInput.receiveAction(TextInputAction.next);
        case '触摸':
          final visible = tester
              .getRect(scroll)
              .intersect(tester.getRect(modifier));
          expect(visible.height, greaterThan(0));
          await tester.tapAt(visible.center);
        case '提交':
          input(tester, 'modifier').controller!.text = '-10001';
          await tester.pumpAndSettle();
          await confirm(tester);
        case '滚离后再次提交':
          await tester.enterText(modifier, '-10001');
          await confirm(tester);
          await tester.drag(scroll, const Offset(0, 200));
          await tester.pumpAndSettle();
          await confirm(tester);
      }
      await tester.pumpAndSettle();
      expect(input(tester, 'modifier').focusNode!.hasFocus, isTrue);
      expect(
        tester.getTopLeft(modifier).dy,
        greaterThanOrEqualTo(tester.getTopLeft(scroll).dy),
      );
      expect(
        tester.getBottomLeft(modifier).dy,
        lessThanOrEqualTo(tester.getBottomLeft(scroll).dy),
      );
      expect(tester.getBottomLeft(modifier).dy, lessThanOrEqualTo(360));
      expect(tester.takeException(), isNull);
    });
  }

  for (final kind in ['选区', '选区移开后返回', '正文', '同文档换稿', '只读', '禁用', '重新启用']) {
    testWidgets('打开插入面板后$kind，旧表单不能写入正文', (tester) async {
      final session = create();
      final controller = session.controller;
      const original = TextSelection(baseOffset: 3, extentOffset: 1);
      controller.updateSelection(original, ChangeSource.local);
      await pump(tester, session);
      await open(tester);
      await tester.enterText(field('quantity'), '9');
      switch (kind) {
        case '选区':
        case '选区移开后返回':
          controller.updateSelection(
            const TextSelection.collapsed(offset: 4),
            ChangeSource.local,
          );
          if (kind == '选区移开后返回') {
            controller.updateSelection(original, ChangeSource.local);
          }
        case '正文':
          controller.replaceText(1, 2, '新名', original);
        case '同文档换稿':
          session.applyExternalMarkdown('前旧名后');
        case '只读':
          session.readOnly = true;
        case '禁用':
        case '重新启用':
          await pump(tester, session, enabled: false);
          if (kind == '重新启用') await pump(tester, session);
      }
      final before = controller.document.toDelta().toJson();
      final originalLength = controller.document.history.stack.undo.length;
      final selection = controller.selection;
      await tester.pumpAndSettle();
      await confirm(tester);
      expect(controller.document.toDelta().toJson(), before);
      expect(controller.selection, selection);
      expect(controller.document.history.stack.undo, hasLength(originalLength));
      expect(tray, findsOneWidget);
      if (kind != '只读' && kind != '禁用') {
        expect(find.text('正文已发生变化，请重新选择文字'), findsOneWidget);
      } else {
        expect(find.text('当前不可编辑'), findsOneWidget);
      }
      await tester.tap(find.byTooltip('返回格式工具'));
      await tester.pumpAndSettle();
      expect(controller.selection, selection);
    });
  }

  testWidgets('同一控制器切换文档后不沿用上一份的骰子参数', (tester) async {
    final session = create();
    await pump(tester, session);
    await open(tester);
    await tester.enterText(field('quantity'), '4');
    await confirm(tester);
    await open(tester);
    expect(find.text('4d20 = ? · 1/20'), findsOneWidget);
    await tester.tap(find.byTooltip('返回格式工具'));
    await tester.pumpAndSettle();
    session.applyExternalMarkdown('另一份草稿');
    await tester.pumpAndSettle();
    await open(tester);
    expect(find.text('1d20 = ? · 0/20'), findsOneWidget);
  });

  for (final primary in [true, false]) {
    testWidgets('主栏=$primary 连续输入、反向选区插入和后续输入各可独立撤销，重做保持节点身份', (tester) async {
      final session = create('前后');
      final controller = session.controller;
      await pump(tester, session, primary: primary);
      const original = TextSelection(baseOffset: 3, extentOffset: 1);
      controller.replaceText(1, 0, '旧名', original);
      await open(tester);
      await tester.enterText(field('quantity'), '2');
      await tester.tap(find.byKey(const Key('editor-dice-quick-d6')));
      await confirm(tester);
      const after = TextSelection.collapsed(offset: 2);
      expect(controller.selection, after);
      expect(await session.flush(), isTrue);
      final inserted = session.localMarkdown;
      expect(
        inserted,
        matches(RegExp(r'^前\[\[dice:v1:[0-9a-f-]{36}:2d6\]\]后$')),
      );
      controller.replaceText(
        2,
        0,
        '续',
        const TextSelection.collapsed(offset: 3),
      );
      expect(controller.document.toPlainText(), '前\uFFFC续后\n');
      controller.undo();
      expect(controller.document.toPlainText(), '前\uFFFC后\n');
      expect(controller.selection, after);
      controller.undo();
      expect(controller.document.toPlainText(), '前旧名后\n');
      expect(controller.selection, original);
      controller.undo();
      expect(controller.document.toPlainText(), '前后\n');
      controller.redo();
      controller.redo();
      expect(controller.selection, after);
      expect(await session.flush(), isTrue);
      expect(session.localMarkdown, inserted);
      controller.redo();
      expect(controller.document.toPlainText(), '前\uFFFC续后\n');
      expect(await session.flush(), isTrue);
    });
  }

  testWidgets('输入法组合中不插入，取消后恢复原选区和上次成功值', (tester) async {
    final session = create();
    final controller = session.controller;
    const original = TextSelection(baseOffset: 1, extentOffset: 3);
    controller.updateSelection(original, ChangeSource.local);
    await pump(tester, session);
    await open(tester);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '3',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      ),
    );
    await tester.pump();
    await confirm(tester);
    expect(tray, findsOneWidget);
    tester.testTextInput.enterText('5');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tray, findsNothing);
    expect(controller.selection, original);
    expect(controller.document.history.hasUndo, isFalse);
    await open(tester);
    expect(find.text('1d20 = ? · 0/20'), findsOneWidget);
  });
}
