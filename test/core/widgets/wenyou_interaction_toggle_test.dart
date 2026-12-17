import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_interaction_toggle.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('点赞和收藏切换只有图标短暂放大，减少动画时直接更新', (tester) async {
    for (final reduced in [false, true]) {
      Future<void> render(bool selected) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Center(
              child: WenyouInteractionIcon(
                kind: WenyouInteractionKind.bookmark,
                selected: selected,
                color: Colors.black,
              ),
            ),
          ),
        ),
      );
      await render(false);
      final icon = find.byType(SvgPicture);
      double width() =>
          tester.getTopRight(icon).dx - tester.getTopLeft(icon).dx;
      final initial = width();
      await render(true);
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        width(),
        reduced ? equals(initial) : inExclusiveRange(initial, initial * 1.08),
      );
      await tester.pumpAndSettle();
      expect(width(), initial);
    }
  });

  testWidgets('仅底栏模式将数字下置，默认仍为图文同行', (tester) async {
    for (final stacked in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: WenyouInteractionToggle(
                kind: WenyouInteractionKind.like,
                selected: false,
                semanticLabel: '喜欢，12345 次',
                onPressed: _noop,
                supporting: const Text('12k'),
                stackSupporting: stacked,
              ),
            ),
          ),
        ),
      );
      final icon = tester.getRect(find.byType(WenyouInteractionIcon));
      final count = tester.getRect(find.text('12k'));
      if (stacked) {
        expect(count.top, greaterThanOrEqualTo(icon.bottom));
        expect(count.center.dx, closeTo(icon.center.dx, .1));
      } else {
        expect(count.left, greaterThan(icon.right));
        expect(count.center.dy, closeTo(icon.center.dy, .1));
      }
    }
  });

  testWidgets('选中互动使用 Foundation 语义色、实心资产与最小点按区', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: WenyouInteractionToggle(
              key: Key('like'),
              kind: WenyouInteractionKind.like,
              selected: true,
              semanticLabel: '取消点赞',
              onPressed: _noop,
            ),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byKey(const Key('like'))).width,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byKey(const Key('like'))).height,
      greaterThanOrEqualTo(48),
    );
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(
      tester
          .widget<Material>(
            find.descendant(
              of: find.byKey(const Key('like')),
              matching: find.byType(Material),
            ),
          )
          .color,
      Colors.transparent,
    );
    final semantics = tester.getSemantics(find.byKey(const Key('like')));
    expect(semantics.label, '取消点赞');
    expect(
      semantics.getSemanticsData().flagsCollection.isToggled,
      Tristate.isTrue,
    );
  });

  testWidgets('只读互动保持中性且不暴露按钮语义', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: WenyouInteractionToggle(
            key: Key('read-only-bookmark'),
            kind: WenyouInteractionKind.bookmark,
            selected: true,
            interactive: false,
            semanticLabel: '收藏状态',
          ),
        ),
      ),
    );

    expect(find.byType(SvgPicture), findsOneWidget);
    expect(
      tester
          .widget<Material>(
            find.descendant(
              of: find.byKey(const Key('read-only-bookmark')),
              matching: find.byType(Material),
            ),
          )
          .color,
      Colors.transparent,
    );
    final semantics = tester.getSemantics(
      find.byKey(const Key('read-only-bookmark')),
    );
    expect(semantics.getSemanticsData().flagsCollection.isButton, isFalse);
    expect(
      semantics.getSemanticsData().flagsCollection.isToggled,
      Tristate.none,
    );
    expect(
      semantics.getSemanticsData().hasAction(SemanticsAction.tap),
      isFalse,
    );
  });

  testWidgets('提交中保留选中图标并阻止重复点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: WenyouInteractionToggle(
            key: const Key('pending'),
            kind: WenyouInteractionKind.bookmark,
            selected: true,
            pending: true,
            semanticLabel: '收藏中',
            onPressed: () => taps += 1,
          ),
        ),
      ),
    );

    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byKey(const Key('pending')));
    expect(taps, 0);
  });
}

void _noop() {}
