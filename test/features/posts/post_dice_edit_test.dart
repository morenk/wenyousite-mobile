import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_dice_contract.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_dice_node.dart';

import '../../support/deterministic_test_fonts.dart';
import 'post_replies_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('回复页真实工具栏用骰子替换选区，保存、阅读和重开保留同一节点', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = PostRepliesPageTestFakePostRepository();
    final container = await postRepliesPageTestPostContainer(
      repository,
      userId: 'author-1',
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
    await postRepliesPageTestPumpUi(tester);
    Future<QuillEditor> editReply() async {
      await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
      await tester.tap(
        find.byKey(const Key('post-card-action-reply-own-edit')),
      );
      await postRepliesPageTestPumpUi(tester);
      return tester.widget<QuillEditor>(
        find.byKey(const Key('post-composer-body')),
      );
    }

    final editor = await editReply();
    await postRepliesPageTestReplaceComposerText(tester, '前旧名后');
    editor.controller.updateSelection(
      const TextSelection(baseOffset: 3, extentOffset: 1),
      ChangeSource.local,
    );
    await tester.tap(find.byKey(const Key('editor-more')));
    await postRepliesPageTestPumpUi(tester);
    await tester.tap(find.byTooltip('骰子'));
    await postRepliesPageTestPumpUi(tester);
    await tester.enterText(find.widgetWithText(TextField, '骰子数'), '02');
    await tester.tap(find.byKey(const Key('editor-dice-quick-d6')));
    await postRepliesPageTestPumpUi(tester);
    await tester.enterText(find.widgetWithText(TextField, '修正'), '-3');
    await postRepliesPageTestPumpUi(tester);
    expect(find.text('2d6-3 = ? · 0/20'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('editor-dice-insert')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('editor-dice-insert')));
    await postRepliesPageTestPumpUi(tester);
    expect(
      editor.controller.selection,
      const TextSelection.collapsed(offset: 2),
    );
    expect(editor.focusNode.hasFocus, isTrue);
    expect(
      tester.widget<WenyouDiceNode>(find.byType(WenyouDiceNode)).label,
      '2d6-3 = ?',
    );
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
    final saved = repository.replies
        .singleWhere((post) => post.id == 'reply-own')
        .content;
    final node = RegExp(
      r'^前\[\[dice:v1:([0-9a-f-]{36}):2d6-3\]\]后$',
    ).firstMatch(saved);
    expect(node, isNotNull);
    expect(
      tester.widget<WenyouDiceNode>(find.byType(WenyouDiceNode)).label,
      '2d6-3 = ?',
    );
    final reopened = await editReply();
    expect(reopened.controller.document.toPlainText(), '前\uFFFC后\n');
    expect(reopened.controller.document.root.children, hasLength(1));
    final operations = reopened.controller.document.toDelta().operations;
    expect(operations[1].data, {
      MarkdownDiceContract.embedType: {
        'version': 1,
        'nodeId': node!.group(1),
        'notation': '2d6-3',
      },
    });
    expect(operations[1].attributes, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
