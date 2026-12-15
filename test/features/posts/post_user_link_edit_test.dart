import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:wenyousite_mobile/core/markdown/markdown_clipboard_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_inline_text_elements.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/inline_combination_assertions.dart';
import 'post_replies_page_test_support.dart';

const _href = '/users/user-peer?rpIdentityId=c00000000000000000000000b';
const _source = '甲[**@同名**]($_href)乙\n<br />\n[普通昵称]($_href)';

class _Repository extends PostRepliesPageTestFakePostRepository {
  PostItem root = postRepliesPageTestRootWithContent(_source);

  @override
  Future<PostItem> fetchPost(String postId) =>
      postId == 'root' ? Future.value(root) : super.fetchPost(postId);

  @override
  Future<PostItem> update({
    required String postId,
    required String content,
    required int version,
  }) async {
    expect(postId, 'root');
    updateRequests.add((id: postId, content: content, version: version));
    return root = postRepliesPageTestRootWithContent(content);
  }
}

void main() {
  setUpAll(loadDeterministicTestFonts);
  Future<void> mount(WidgetTester tester, _Repository repository) async {
    final container = await postRepliesPageTestPostContainer(
      repository,
      userId: 'root-author',
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
    await postRepliesPageTestPumpUi(tester);
  }

  Future<QuillController> open(WidgetTester tester) async {
    await postRepliesPageTestLongPressPostMetadata(tester, 'root');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('post-card-action-root-edit')));
    await postRepliesPageTestPumpUi(tester);
    return tester
        .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
        .controller;
  }

  testWidgets('楼层普通用户链接打开、追加相邻文字并加粗，保存重开不显示地址或升级为提及', (tester) async {
    final repository = _Repository();
    await mount(tester, repository);

    void check(Document doc, {required bool edited}) {
      final prefix = edited ? '首' : '';
      expect(doc.root.children, hasLength(3));
      expect(doc.toPlainText(), '$prefix甲@同名乙\n\n普通昵称\n');
      expect(
        doc.collectStyle(prefix.length + 1, 3).attributes['bold']?.value,
        true,
      );
      expect(
        doc.collectStyle(prefix.length + 1, 3).attributes['link']?.value,
        _href,
      );
      expect(
        doc.collectStyle(prefix.length + 7, 4).attributes['link']?.value,
        _href,
      );
      expect(doc.collectStyle(prefix.length, 1).attributes['link'], isNull);
      if (edited) {
        expect(doc.collectStyle(0, 1).attributes['bold']?.value, true);
      }
    }

    final c = await open(tester);
    check(c.document, edited: false);
    c.replaceText(0, 0, '首', const TextSelection.collapsed(offset: 1));
    c.updateSelection(
      const TextSelection(baseOffset: 1, extentOffset: 0),
      ChangeSource.local,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('editor-bold')));
    await tester.pump();
    check(c.document, edited: true);
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
    final saved = repository.updateRequests.single.content;
    expect(saved, isNot(contains('[@同名]')));
    expect(MarkdownClipboardText.project(saved), '首甲@同名乙\n\n普通昵称');
    final lines = saved.split('\n');
    expect(lines, hasLength(3));
    expect(lines[1], '<br />');
    List<Object> read(String source) => inlineReadingUnits(
      md.Document(
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
      ).parseLines([source]),
    );
    expect(read(lines.first), read('**首**甲[**@同名**]($_href)乙'));
    expect(read(lines.last), read('[普通昵称]($_href)'));
    expect(find.textContaining('/users/', findRichText: true), findsNothing);
    expect(find.textContaining('首甲@同名乙', findRichText: true), findsOneWidget);
    check((await open(tester)).document, edited: true);
    expect(repository.updateRequests, hasLength(1));
    await postRepliesPageTestDismissPostComposerFromOutside(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('楼层带格式提及后续写，阅读与重开不出现星号', (tester) async {
    const wrapped = '**[@同名](/users/user-peer)**';
    final repository = _Repository()
      ..root = postRepliesPageTestRootWithContent(wrapped);
    await mount(tester, repository);
    expect(find.byType(WenyouMentionLink), findsOneWidget);
    final c = await open(tester);
    expect(c.document.toPlainText(), '\uFFFC\n');
    c.replaceText(1, 0, '续', const TextSelection.collapsed(offset: 2));
    await tester.pump();
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    final saved = repository.updateRequests.single.content;
    expect(saved, contains(wrapped));
    expect(MarkdownClipboardText.project(saved), '@同名续');
    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(find.byType(WenyouMentionLink), findsOneWidget);
    final reopened = await open(tester);
    expect(reopened.document.toPlainText(), '\uFFFC续\n');
    expect(reopened.document.root.children, hasLength(1));
    await postRepliesPageTestDismissPostComposerFromOutside(tester);
    expect(tester.takeException(), isNull);
  });
}
