import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_scope.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';
import 'package:wenyousite_mobile/features/editor/presentation/text_font_quill_editor.dart';

import '../../core/text_fonts/font_test_fixture.dart';

class _Document extends Document {
  _Document()
    : super.fromJson([
        {
          'insert': '甲',
          'attributes': {'font': 'wenkai'},
        },
        {'insert': '中'},
        {
          'insert': '乙',
          'attributes': {'font': 'wenkai', 'bold': true},
        },
        {'insert': '\n'},
      ]);

  int reads = 0;
  @override
  Delta toDelta() {
    reads++;
    return super.toDelta();
  }
}

class _Service extends TextFontService {
  _Service() : super(WenyouApi(), observePlatform: false);
  final runtime = TextFontRuntime(
    cache: MemoryFontCache(),
    download: (_) async => throw StateError('离线编辑不应下载字体'),
  )..requiresRuntimePolicy = true;
  @override
  Future<TextFontRuntime> load() async => runtime;
}

void main() {
  testWidgets('移动光标与父组件刷新不复制 Delta，修改和切换文档仍刷新字体范围', (tester) async {
    final document = _Document();
    final controller = QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
    );
    final focus = FocusNode(), scroll = ScrollController();
    final service = _Service();
    addTearDown(() {
      controller.dispose();
      service.runtime.dispose();
      service.dispose();
      focus.dispose();
      scroll.dispose();
    });

    Future<void> show() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [textFontServiceProvider.overrideWithValue(service)],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: TextFontQuillEditor(
                controller: controller,
                focusNode: focus,
                scrollController: scroll,
                config: const QuillEditorConfig(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Map<String, String> demands() =>
        tester.widget<TextFontScope>(find.byType(TextFontScope)).texts;

    await show();
    expect(demands(), {'wenkai': '甲乙'});
    document.reads = 0;
    for (var i = 0; i < 40; i++) {
      controller.updateSelection(
        TextSelection.collapsed(offset: i % 4),
        ChangeSource.local,
      );
    }
    await show();
    expect(document.reads, 0);
    controller.formatText(1, 1, Attribute.clone(Attribute.font, 'zhuque'));
    await tester.pump();
    await tester.pump();
    expect(demands(), {'wenkai': '甲乙', 'zhuque': '中'});
    controller.document = Document.fromJson([
      {
        'insert': '丙',
        'attributes': {'font': 'wenkai'},
      },
      {'insert': '\n'},
    ]);
    await tester.pump();
    expect(demands(), {'wenkai': '丙'});
    controller.formatText(0, 1, Attribute.clone(Attribute.font, null));
    await tester.pump();
    await tester.pump();
    expect(demands(), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
