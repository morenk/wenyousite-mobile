import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_embed_builders.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_text_styles.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

Future<void> openToolbarLink(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('editor-more')));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('链接'));
  await tester.pumpAndSettle();
}

Future<void> insertToolbarLink(
  WidgetTester tester,
  String label,
  String url,
) async {
  await openToolbarLink(tester);
  await tester.enterText(find.widgetWithText(TextField, '链接地址'), url);
  await tester.enterText(find.widgetWithText(TextField, '显示文字'), label);
  await tester.tap(find.byKey(const Key('editor-link-insert')));
  await tester.pumpAndSettle();
}

Future<void> pumpLinkEditor(
  WidgetTester tester,
  RichEditorSession session, {
  bool dark = false,
  String? reader,
}) => tester.pumpWidget(
  MaterialApp(
    theme: dark ? AppTheme.dark : AppTheme.light,
    home: Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            RepaintBoundary(
              key: const Key('link-preview'),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('编辑态'),
                      SizedBox(
                        height: 100,
                        child: QuillEditor(
                          controller: session.controller,
                          focusNode: session.focusNode,
                          scrollController: session.scrollController,
                          config: QuillEditorConfig(
                            customStyles: wenyouEditorTextStyles(context),
                            embedBuilders: wenyouEditorEmbedBuilders(),
                          ),
                        ),
                      ),
                      if (reader != null) ...[
                        const Text('阅读态'),
                        WenyouMarkdown(data: reader),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
            WenyouEditorToolbar(
              controller: session.controller,
              onInsertImage: () async {},
              onSaveDraft: () async {},
              enabled: true,
            ),
          ],
        ),
      ),
    ),
  ),
);
