import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_level_badge.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  testWidgets('逐级对照普通与紧凑徽标的浅色和深色外观', (tester) async {
    const preview = Key('badge-steps');
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: preview,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final theme in [AppTheme.light, AppTheme.dark])
                  Theme(data: theme, child: const _BadgeSteps()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(preview),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    addTearDown(image.dispose);
    await expectLater(
      image,
      matchesGoldenFile('goldens/level_badge_steps.png'),
    );
  });

  testWidgets('等级徽标使用 Foundation 等级档位且拒绝无效等级', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [WenyouLevelBadge(level: 4), WenyouLevelBadge(level: 0)],
        ),
      ),
    );

    expect(find.text('Lv.4'), findsOneWidget);
    expect(find.text('Lv.0'), findsNothing);
    final decoration =
        tester
                .widget<Container>(
                  find.ancestor(
                    of: find.text('Lv.4'),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    final tier = WenyouLevelContract.resolve(4)!;
    expect(decoration.color, tier.surface);
    expect(decoration.border, Border.all(color: tier.border));
  });
}

class _BadgeSteps extends StatelessWidget {
  const _BadgeSteps();

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Material(
      color: tokens.panel,
      child: Padding(
        padding: EdgeInsets.all(tokens.space16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: tokens.space12,
          children: [
            for (var level = 1; level <= 9; level++)
              Column(
                mainAxisSize: MainAxisSize.min,
                spacing: tokens.space12,
                children: [
                  WenyouLevelBadge(level: level),
                  WenyouLevelBadge(level: level, compact: true),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
