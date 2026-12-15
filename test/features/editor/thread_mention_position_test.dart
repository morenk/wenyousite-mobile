import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/deterministic_test_fonts.dart';
import 'thread_compose_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  for (final scale in [1.0, 2.0]) {
    testWidgets('新主题未保存时的提及提示让开长文和键盘，字号 $scale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final controller = await threadComposePageTestReadyController(
        ThreadComposePageTestMemorySnapshotStore(),
      );
      await threadComposePageTestPumpPage(tester, controller, textScale: scale);
      final body = find.byKey(const Key('compose-body'));
      final editor = tester.widget<QuillEditor>(body);
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isTrue);
      for (final n in [0, 1, 3, 18]) {
        final text = '${'新的段落\n' * n}我想说，@同';
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '$text\n',
            selection: TextSelection.collapsed(offset: text.length),
          ),
        );
        await tester.pumpAndSettle();
        final render = tester
            .state<QuillRawEditorState>(find.byType(QuillRawEditor))
            .renderEditor;
        final local = render.getLocalRectForCaret(
          editor.controller.selection.extent,
        );
        final caret = local.shift(render.localToGlobal(Offset.zero));
        final menu = tester.getRect(
          find.byKey(const Key('mention-floating-panel')),
        );
        final dock = tester.getRect(find.byKey(const Key('compose-toolbar')));
        expect(
          menu.overlaps(caret),
          isFalse,
          reason: '前面已有 $n 行，光标 $caret，提示 $menu',
        );
        expect(menu.bottom, lessThanOrEqualTo(dock.top));
        expect(
          find.byKey(const Key('mention-dismiss')).hitTestable(),
          findsOneWidget,
        );
        expect(find.text('请先保存到云端草稿'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byKey(const Key('mention-dismiss')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mention-floating-panel')), findsNothing);
      expect(editor.focusNode.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
