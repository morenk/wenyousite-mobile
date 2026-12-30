import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/application/editor_toolbar_layout.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_feedback.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_dice_presets.dart';
import 'package:wenyousite_mobile/features/editor/presentation/editor_toolbar.dart';
import 'package:wenyousite_mobile/features/editor/presentation/rich_editor_session.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('常用骰子读取失败用统一反馈，手动重试后恢复列表和待保存组合', (tester) async {
    const key = 'editor_dice_presets_v1:owner';
    SharedPreferences.setMockInitialValues({key: 'invalid'});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionScopeProvider.overrideWithValue(
            const SessionScope(accountId: 'owner', generation: 1),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const Scaffold()),
      ),
    );
    final selected = showEditorDicePresets(
      tester.element(find.byType(Scaffold)),
      'owner',
      '3d12-5',
    );
    await tester.pumpAndSettle();
    expect(find.byType(WenyouFailureView), findsOneWidget);
    expect(find.text('加载失败'), findsOneWidget);
    expect(find.byKey(const Key('dice-save-preset')), findsNothing);

    SharedPreferences.setMockInitialValues({
      key: <String>['1d20'],
    });
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.byType(WenyouFailureView), findsNothing);
    expect(find.text('保存 3d12-5'), findsOneWidget);
    await tester.tap(find.text('1d20'));
    await tester.pumpAndSettle();
    expect(await selected, '1d20');
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('常用骰子按账号保存、去重、回填，确认后才插入 320 $mode', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      SharedPreferences.setMockInitialValues({
        'editor_dice_presets_v1:owner': <String>[
          '1d20',
          'd20',
          '1d1',
          '3d6+10001',
          '99d1001',
        ],
      });
      final session = RichEditorSession(
        initialMarkdown: '投掷',
        onMarkdownChanged: (_) {},
      );
      addTearDown(session.dispose);
      Future<void> open(String account) async {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(account),
            overrides: [
              sessionScopeProvider.overrideWithValue(
                SessionScope(accountId: account, generation: 1),
              ),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark : AppTheme.light,
              home: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: WenyouEditorToolbar(
                    accountId: account,
                    controller: session.controller,
                    enabled: true,
                    onSaveDraft: () async {},
                    onInsertImage: () async {},
                    layout: EditorToolbarLayout.custom(
                      primary: [EditorTool.dice],
                      expanded: [],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('editor-dice')));
        await tester.pumpAndSettle();
      }

      Future<void> presets() async {
        await tester.tap(find.byTooltip('常用骰子'));
        await tester.pumpAndSettle();
      }

      Finder field(String name) => find.descendant(
        of: find.byKey(Key('editor-dice-$name')),
        matching: find.byType(TextField),
      );
      await open('owner');
      await tester.enterText(field('quantity'), '3');
      await tester.enterText(field('sides'), '12');
      await tester.enterText(field('modifier'), '-5');
      await presets();
      expect(find.text('1d20'), findsOneWidget);
      expect(find.text('1d1'), findsNothing);
      await tester.tap(find.byKey(const Key('dice-save-preset')));
      await tester.pumpAndSettle();
      expect(find.text('3d12-5'), findsOneWidget);
      expect(find.byKey(const Key('dice-save-preset')), findsNothing);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/dice_presets_320_$mode.png'),
      );
      await tester.tap(find.text('1d20'));
      await tester.pumpAndSettle();
      expect(find.text('1d20 = ? · 0/20'), findsOneWidget);
      await presets();
      await tester.tap(find.text('3d12-5'));
      await tester.pumpAndSettle();
      expect(find.text('3d12-5 = ? · 0/20'), findsOneWidget);
      expect(session.localMarkdown, '投掷');
      await tester.tap(find.byKey(const Key('editor-dice-insert')));
      await tester.pumpAndSettle();
      expect(session.localMarkdown, contains(':3d12-5]]'));
      await open('other');
      await presets();
      expect(find.text('3d12-5'), findsNothing);
      await tester.tap(find.byTooltip('关闭常用骰子'));
      await tester.pumpAndSettle();
      await open('owner');
      await presets();
      await tester.tap(find.byTooltip('移除 3d12-5'));
      await tester.pumpAndSettle();
      expect(find.text('3d12-5'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
