import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_draft_caret.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/memory_pending_media_file_store.dart';
import 'post_replies_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('真实回复编辑器输入长文，中途移动光标后离开重开，继续在原位置输入', (tester) async {
    final repository = PostRepliesPageTestFakePostRepository();
    final container = await postRepliesPageTestPostContainer(
      repository,
      userId: 'author-1',
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
    await postRepliesPageTestPumpUi(tester);
    Future<QuillController> open() async {
      await tester.tap(find.byKey(const Key('post-reply-compose')));
      await postRepliesPageTestPumpUi(tester);
      return tester
          .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
          .controller;
    }

    final first = await open();
    final prefix = '灯下😀' * 60;
    final suffix = '夜色渐深' * 80;
    await postRepliesPageTestReplaceComposerText(tester, '$prefix$suffix');
    first.updateSelection(
      TextSelection.collapsed(offset: prefix.length),
      ChangeSource.local,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await postRepliesPageTestDismissPostComposerFromOutside(tester);
    final store =
        container.read(pendingMediaFileStoreProvider)
            as MemoryPendingMediaFileStore;
    expect(
      (store.drafts.values.single['caret'] as Map)['offset'],
      prefix.length,
    );
    final second = await open();
    expect(second.selection.extentOffset, prefix.length);
    second.replaceText(
      second.selection.extentOffset,
      0,
      '月',
      TextSelection.collapsed(offset: prefix.length + 1),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(second.document.toPlainText(), '$prefix月$suffix\n');
    await postRepliesPageTestDismissPostComposerFromOutside(tester);
    final record = store.drafts.values.single;
    record['markdown'] = '另一份正文' * 100;
    expect((await open()).selection.extentOffset, 500);
    await postRepliesPageTestDismissPostComposerFromOutside(tester);
    expect(repository.createInputs, isEmpty);
  });

  test('拒绝跨账号、主题、回复对象、版本和无效 UTF-16 偏移', () {
    final editor = RichEditorSession(
      initialMarkdown: '甲😀乙',
      onMarkdownChanged: (_) {},
    );
    addTearDown(editor.dispose);
    const caret = EditorDraftCaret(
      owner: 'a',
      target: 'thread1',
      destination: 'reply1',
    );
    editor.controller.updateSelection(
      const TextSelection.collapsed(offset: 3),
      ChangeSource.local,
    );
    final saved = caret.capture(editor)!;
    editor.controller.updateSelection(
      const TextSelection.collapsed(offset: 0),
      ChangeSource.local,
    );
    for (final mismatch in [
      const EditorDraftCaret(
        owner: 'b',
        target: 'thread1',
        destination: 'reply1',
      ),
      const EditorDraftCaret(
        owner: 'a',
        target: 'thread2',
        destination: 'reply1',
      ),
      const EditorDraftCaret(
        owner: 'a',
        target: 'thread1',
        destination: 'reply2',
      ),
    ]) {
      mismatch.restore(editor, saved);
      expect(editor.controller.selection.extentOffset, 0);
    }
    for (final invalid in [
      null,
      {'version': 1},
      {...saved, 'version': 2},
      for (final offset in [-1, 2, 5, '1']) {...saved, 'offset': offset},
    ]) {
      caret.restore(editor, invalid);
      expect(editor.controller.selection.extentOffset, 0);
    }
    caret.restore(editor, saved);
    expect(editor.controller.selection.extentOffset, 3);
  });
}
