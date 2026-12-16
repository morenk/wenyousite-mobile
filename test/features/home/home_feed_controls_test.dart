import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';
import 'package:wenyousite_mobile/features/home/presentation/home_feed_controls.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final width in [320.0, 360.0, 390.0, 400.0, 430.0, 600.0]) {
    testWidgets('${width}dp 搜索和筛选完整显示，切换状态不挤压排序', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 620);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const queries = [
        HomeFeedQuery(),
        HomeFeedQuery(
          sort: HomeFeedSort.active,
          status: HomeThreadStatusFilter.closed,
        ),
      ];
      final problems = <String>[];
      for (final scale in [1.0, 1.15, 1.3, 1.5, 1.7, 1.85, 2.0]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        Rect? search;
        Rect? status;
        for (final query in queries) {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: Column(
                  children: [
                    const WenyouContentFrame(child: HomeSearchHeader()),
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          HomeFeedFilters(
                            query: query,
                            onSortSelected: (_) {},
                            onStatusSelected: (_) {},
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final variant = '$scale ${query.sort.label} ${query.status.label}';
          expect(tester.takeException(), isNull, reason: variant);
          Rect target(String key) {
            final result = tester.getRect(find.byKey(Key(key)).hitTestable());
            expect(
              result.shortestSide,
              greaterThanOrEqualTo(48),
              reason: variant,
            );
            return result;
          }

          final box = target('home-open-search');
          final menu = target('home-status-menu');
          if (search != null) expect(box, search, reason: variant);
          if (status != null) {
            expect(menu.right, closeTo(status.right, 1), reason: variant);
          }
          expect(find.bySemanticsLabel('全站搜索'), findsOneWidget);
          expect(menu.top, closeTo(box.bottom, 1), reason: variant);
          expect(find.text(query.status.label), findsOneWidget);
          if ((menu.right - box.right).abs() > 1) {
            problems.add('$variant 状态右侧多出 ${box.right - menu.right}dp');
          }
          if (find.byKey(const Key('home-sort-menu')).evaluate().isNotEmpty) {
            expect(scale, greaterThan(1), reason: variant);
            expect(
              target('home-sort-menu').right,
              lessThanOrEqualTo(menu.left),
            );
          } else {
            for (final value in HomeFeedSort.values) {
              final key = 'home-sort-${value.wireValue}';
              final sort = target(key);
              expect(sort.right, lessThanOrEqualTo(menu.left), reason: variant);
              expect(
                tester.getSemantics(find.byKey(Key(key))),
                isSemantics(
                  label: value.label,
                  isButton: true,
                  isInMutuallyExclusiveGroup: true,
                  isSelected: value == query.sort,
                  hasTapAction: true,
                ),
                reason: variant,
              );
              expect(
                sort.center.dy,
                closeTo(menu.center.dy, 1),
                reason: variant,
              );
            }
          }
          for (final rich in tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          )) {
            if (rich.didExceedMaxLines) {
              problems.add('$variant 截断 ${rich.text.toPlainText()}');
            }
          }
          status = menu;
          search = box;
        }
      }
      expect(problems, isEmpty);
    });
  }
}
