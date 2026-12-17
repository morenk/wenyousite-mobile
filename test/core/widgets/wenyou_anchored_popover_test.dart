import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_anchored_popover.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('五项保持单行，第六项换行且浮层不越过窄屏安全边界', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    int? selected;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: WenyouAnchoredActionBubble<int>(
              actions: [
                for (var index = 0; index < 6; index++)
                  WenyouPopoverAction(
                    value: index,
                    icon: WenyouIconIds.actionCopy,
                    label: '操作${index + 1}',
                    key: ValueKey('popover-action-$index'),
                  ),
              ],
              onSelected: (value) => selected = value,
              anchorBuilder: (context, handle) => FilledButton(
                key: const Key('popover-trigger'),
                onPressed: handle.toggle,
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('popover-trigger')));
    await tester.pump();
    final action = find.byKey(const ValueKey('popover-action-0'));
    expect(action.hitTestable(), findsOneWidget);
    expect(tester.getSize(action), const Size(56, 72));
    final start = tester.getRect(action);
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getRect(action).width, inExclusiveRange(start.width, 56));
    await tester.pumpAndSettle();

    final first = tester.getRect(
      find.byKey(const ValueKey('popover-action-0')),
    );
    final fifth = tester.getRect(
      find.byKey(const ValueKey('popover-action-4')),
    );
    final sixth = tester.getRect(
      find.byKey(const ValueKey('popover-action-5')),
    );
    expect(first.size, const Size(56, 72));
    expect(first.top, fifth.top);
    expect(sixth.top, greaterThan(first.top));
    expect(first.left, greaterThanOrEqualTo(8));
    expect(fifth.right, lessThanOrEqualTo(312));

    await tester.tap(find.byKey(const ValueKey('popover-action-0')));
    await tester.pump();
    expect(selected, 0);
    expect(find.byKey(const ValueKey('popover-action-0')), findsNothing);
  });

  for (final (size, scale, keyboard) in [
    (const Size(320, 480), 1.5, 0.0),
    (const Size(320, 480), 2.0, 0.0),
    (const Size(300, 480), 1.0, 0.0),
    (const Size(226, 205), 3.0, 0.0),
    (const Size(240, 400), 3.0, 0.0),
    (const Size(568, 270), 2.0, 120.0),
  ]) {
    testWidgets('$size 字号$scale 键盘$keyboard 长标签完整且末项可点', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      const side = 16.0;
      tester.view.padding = const FakeViewPadding(left: side, right: side);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final selected = <String>[];
      const labels = ['保存当前主题', '打开云端草稿', '分享', '收藏', '复制链接', '删除'];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SafeArea(
              child: Align(
                alignment: Alignment.bottomRight,
                child: WenyouAnchoredActionBubble<String>(
                  actions: [
                    for (final label in labels)
                      WenyouPopoverAction(
                        value: label,
                        label: label,
                        key: Key(label),
                        icon: WenyouIconIds.actionCopy,
                      ),
                  ],
                  onSelected: selected.add,
                  anchorBuilder: (context, handle) => IconButton(
                    onPressed: handle.toggle,
                    icon: const WenyouIcon(WenyouIconIds.actionMore),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      if (keyboard > 0) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(IconButton));
        await tester.pumpAndSettle();
      }

      for (final label in labels) {
        final action = find.byKey(Key(label));
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        final rect = tester.getRect(action);
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.left, greaterThanOrEqualTo(side + 8));
        expect(rect.right, lessThanOrEqualTo(size.width - side - 8));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(size.height - keyboard));
        expect(action.hitTestable(), findsOneWidget);
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.didExceedMaxLines, isFalse);
      }
      await tester.tap(find.byKey(Key(labels.last)));
      await tester.pumpAndSettle();
      expect(selected, [labels.last]);
      expect(find.byKey(Key(labels.last)), findsNothing);
    });
  }

  testWidgets('禁用和加载项只读，语义名称不重复且只有可用项能提交选择', (tester) async {
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Center(
            child: WenyouAnchoredActionBubble<int>(
              actions: const [
                WenyouPopoverAction(
                  value: 0,
                  key: Key('disabled'),
                  icon: WenyouIconIds.actionEdit,
                  label: '编辑正文',
                  semanticsLabel: '编辑当前子贴正文',
                  enabled: false,
                ),
                WenyouPopoverAction(
                  value: 1,
                  key: Key('loading'),
                  icon: WenyouIconIds.actionUndo,
                  label: '撤回中',
                  loading: true,
                ),
                WenyouPopoverAction(
                  value: 2,
                  key: Key('copy'),
                  icon: WenyouIconIds.actionCopy,
                  label: '复制',
                ),
              ],
              onSelected: selected.add,
              anchorBuilder: (context, handle) => IconButton(
                onPressed: handle.toggle,
                icon: const WenyouIcon(WenyouIconIds.actionMore),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    for (final (key, label) in [('disabled', '编辑当前子贴正文'), ('loading', '撤回中')]) {
      final action = find.byKey(Key(key));
      final semantics = tester.getSemantics(action);
      expect(semantics.label, label);
      expect(
        semantics.getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );
      await tester.tap(action);
      await tester.pump();
      expect(action, findsOneWidget);
      expect(selected, isEmpty);
    }
    final copy = find.byKey(const Key('copy'));
    expect(tester.getSemantics(copy).label, '复制');
    await tester.tap(copy);
    await tester.pump();
    expect(selected, [2]);
    expect(copy, findsNothing);
  });

  testWidgets('打开输入框旁浮层不会抢走当前输入焦点，系统返回可收起', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextField(key: const Key('focused-field'), focusNode: focusNode),
              WenyouAnchoredActionBubble<int>(
                actions: const [
                  WenyouPopoverAction(
                    value: 1,
                    icon: WenyouIconIds.actionCopy,
                    label: '复制',
                    key: Key('focus-popover-action'),
                  ),
                ],
                onSelected: (_) {},
                anchorBuilder: (context, handle) => IconButton(
                  key: const Key('focus-popover-trigger'),
                  onPressed: handle.toggle,
                  icon: const WenyouIcon(WenyouIconIds.actionAddReaction),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('focused-field')));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.byKey(const Key('focus-popover-trigger')));
    await tester.pump();
    expect(find.byKey(const Key('focus-popover-action')), findsOneWidget);
    expect(focusNode.hasFocus, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const Key('focus-popover-action')), findsNothing);
    expect(focusNode.hasFocus, isTrue);
  });
}
