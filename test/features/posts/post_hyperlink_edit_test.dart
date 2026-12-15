import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_delta_codec.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_internal_reference_text.dart';

import '../../support/deterministic_test_fonts.dart';
import '../../support/editor_link_toolbar.dart';
import 'post_replies_page_test_support.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('网页多参数链接在回复页可阅读、改名、保存并重开', (tester) async {
    const source = r'前[章节 \[二\]](https://example.com/read?part=2\&x=abc#q)后';
    const href = 'https://example.com/read?part=2&x=abc#q';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = PostRepliesPageTestFakePostRepository(
      initialReplies: [
        postRepliesPageTestReply(
          'reply-own',
          source,
          postRepliesPageTestAuthor,
        ),
      ],
    );
    final container = await postRepliesPageTestPostContainer(
      repository,
      userId: 'author-1',
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(postRepliesPageTestPostRepliesApp(container));
    await postRepliesPageTestPumpUi(tester);
    expect(find.text('前章节 [二]后', findRichText: true), findsOneWidget);

    Future<void> open(String name) async {
      await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
      await postRepliesPageTestPumpUi(tester);
      await tester.tap(
        find.byKey(const Key('post-card-action-reply-own-edit')),
      );
      await postRepliesPageTestPumpUi(tester);
      final body = tester
          .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
          .controller;
      expect(body.document.toPlainText(), '前$name后\n');
      body.updateSelection(
        TextSelection(baseOffset: name.length + 1, extentOffset: 1),
        ChangeSource.local,
      );
      await openToolbarLink(tester);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, '链接地址'))
            .controller!
            .text,
        href,
      );
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, '显示文字'))
            .controller!
            .text,
        name,
      );
    }

    await open('章节 [二]');
    await tester.enterText(find.widgetWithText(TextField, '显示文字'), '新名字');
    await tester.tap(find.byKey(const Key('editor-link-insert')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    expect(repository.replies.single.content, '前[新名字]($href)后');
    expect(find.text('前新名字后', findRichText: true), findsOneWidget);
    await open('新名字');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('真实回复页面插入抖音分享链接后可保存、阅读并重开', (tester) async {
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
    Future<QuillController> openEditor() async {
      await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
      await postRepliesPageTestPumpUi(tester);
      await tester.tap(
        find.byKey(const Key('post-card-action-reply-own-edit')),
      );
      await postRepliesPageTestPumpUi(tester);
      return tester
          .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
          .controller;
    }

    final controller = await openEditor();
    await postRepliesPageTestReplaceComposerText(tester, '旧称呼');
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 3),
      ChangeSource.local,
    );
    await insertToolbarLink(
      tester,
      '希尔薇',
      'https://v.douyin.com/QIwpF-JdM4A/ :6pm mDu:/ H@V.Yz 08/08',
    );
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
    expect(
      repository.replies.singleWhere((post) => post.id == 'reply-own').content,
      '[希尔薇](https://v.douyin.com/QIwpF-JdM4A/)',
    );
    expect(find.text('希尔薇', findRichText: true), findsOneWidget);
    expect(find.byType(WenyouInternalReferenceSurface), findsNothing);
    final reopened = await openEditor();
    expect(reopened.document.toPlainText(), '希尔薇\n');
    expect(reopened.document.root.children, hasLength(1));
    expect(
      reopened.document.toDelta().operations.first.attributes?['link'],
      'https://v.douyin.com/QIwpF-JdM4A/',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('真实回复页面输入站内楼层链接，保存后阅读和重开编辑均保留传送门', (tester) async {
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
    Future<void> openEditor() async {
      await postRepliesPageTestLongPressPostMetadata(tester, 'reply-own');
      await postRepliesPageTestPumpUi(tester);
      await tester.tap(
        find.byKey(const Key('post-card-action-reply-own-edit')),
      );
      await postRepliesPageTestPumpUi(tester);
    }

    await openEditor();
    await postRepliesPageTestReplaceComposerText(tester, '旧名');
    final controller = tester
        .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
        .controller;
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 2),
      ChangeSource.local,
    );
    const target =
        '/threads/cmsewdo0h000x7qv6aa77ll1v?post=cmsewdqcr001a7qv6cy0y38bd';
    await insertToolbarLink(tester, '你好', 'https://wenyou.site$target');
    expect(find.byKey(const Key('editor-internal-reference')), findsOneWidget);
    expect(find.textContaining('正文无法安全保存'), findsNothing);
    await tester.tap(find.byKey(const Key('editor-submit')));
    await postRepliesPageTestPumpUi(tester);
    expect(find.byKey(const Key('post-composer-sheet')), findsNothing);
    expect(
      repository.replies.singleWhere((post) => post.id == 'reply-own').content,
      '[你好]($target)',
    );
    expect(find.byType(WenyouInternalReferenceSurface), findsOneWidget);
    expect(find.text('你好'), findsOneWidget);
    await openEditor();
    final reopened = tester
        .widget<QuillEditor>(find.byKey(const Key('post-composer-body')))
        .controller;
    expect(reopened.document.toPlainText(), '\uFFFC\n');
    expect(reopened.document.root.children, hasLength(1));
    expect(
      MarkdownDeltaCodec.encode(reopened.document.toDelta()),
      '[你好]($target)',
    );
    expect(find.byKey(const Key('editor-internal-reference')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
