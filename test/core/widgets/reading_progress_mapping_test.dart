import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/widgets/reading_progress_mapping.dart';

void main() {
  FixedScrollMetrics metrics(double y, {double max = 1000}) =>
      FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: max,
        pixels: y,
        viewportDimension: 700,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );

  for (final before in [false, true]) {
    test('空尾页关闭游标且高度不变时滑块到达真实端点 before=$before', () {
      final mapping = ReadingProgressMapping()
        ..hasBefore = before
        ..hasAfter = !before
        ..start(metrics(500), visible: false);
      final edge = metrics(before ? 0 : 1000);
      mapping.move(edge, before ? -500 : 500);
      mapping.synchronize(edge, 1000);
      expect(mapping.fraction, inExclusiveRange(0, 1));
      mapping
        ..hasBefore = false
        ..hasAfter = false
        ..synchronize(edge, 1000);
      expect(mapping.fraction, before ? 0 : 1);
      mapping.move(metrics(500), before ? 500 : -500);
      expect(mapping.fraction, closeTo(.5, .0001));
    });

    test('只剩一侧有页时反复往返，滑块回到同一位置 before=$before', () {
      final mapping = ReadingProgressMapping()
        ..hasBefore = before
        ..hasAfter = !before
        ..start(metrics(500), visible: false);
      final start = mapping.fraction;
      for (var i = 0; i < 10; i++) {
        mapping.move(metrics(800), 300);
        expect(mapping.fraction, greaterThan(start));
        mapping.move(metrics(200), -600);
        expect(mapping.fraction, lessThan(start));
        mapping.move(metrics(500), 300);
        expect(mapping.fraction, closeTo(start, .00001));
      }
      mapping.synchronize(metrics(800, max: 4000), 4000);
      expect(mapping.fraction, closeTo(start, .00001));
      mapping.move(metrics(1000, max: 4000), 200);
      mapping.move(metrics(800, max: 4000), -200);
      expect(mapping.fraction, closeTo(start, .00001));
    });
  }
}
