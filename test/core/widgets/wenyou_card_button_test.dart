import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';

void main() {
  const content = Key('card-content');
  final button = find.byType(WenyouCardButton);
  final child = find.byKey(content);

  Widget page({
    VoidCallback? open,
    VoidCallback? nested,
    bool reduced = false,
    ScrollController? scrollController,
  }) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Scaffold(
        body: ListView(
          controller: scrollController,
          children: [
            WenyouCardButton(
              onTap: open,
              child: SizedBox(
                key: content,
                height: 180,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: nested,
                    icon: const Icon(Icons.tag),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    ),
  );

  testWidgets('按压和取消时不带动卡片正文逐帧重绘', (tester) async {
    var paints = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: WenyouCardButton(
              onTap: () {},
              child: CustomPaint(
                painter: _CardPaintCounter(() => paints++),
                child: const SizedBox(width: 320, height: 144),
              ),
            ),
          ),
        ),
      ),
    );
    final before = paints;
    final press = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 125));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await press.cancel();
    await tester.pumpAndSettle();
    expect(paints, before);
  });

  testWidgets('按住只收拢内容，外框和命中范围不动，取消后平滑复位', (tester) async {
    var opened = 0;
    await tester.pumpWidget(page(open: () => opened++));
    final bounds = tester.getRect(button);
    final center = tester.getCenter(child);
    double right() => tester.getTopRight(child).dx;
    final rest = right();
    final press = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 125));
    await tester.pump(const Duration(milliseconds: 45));
    expect(tester.getRect(button), bounds);
    expect(tester.getCenter(child).dx, closeTo(center.dx, .01));
    final pressed = right();
    expect(pressed, inExclusiveRange(rest * .98, rest));
    await press.cancel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    expect(right(), inExclusiveRange(pressed, rest));
    await tester.pumpAndSettle();
    expect(right(), rest);
    expect(opened, 0);
  });

  testWidgets('同帧连点只激活一次，下一帧可再次点击，子按钮不触发外层', (tester) async {
    var opened = 0;
    var tagged = 0;
    await tester.pumpWidget(page(open: () => opened++, nested: () => tagged++));
    await tester.tap(button);
    expect(opened, 1);
    await tester.tap(button);
    expect(opened, 1);
    await tester.pump();
    await tester.tap(button);
    expect(opened, 2);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tag));
    await tester.pumpAndSettle();
    expect(tagged, 1);
    expect(opened, 2);
  });

  testWidgets('上下滚动不触发卡片跳转或缩放', (tester) async {
    var opened = 0;
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      page(open: () => opened++, scrollController: controller),
    );
    final before = tester.getTopRight(child).dx;
    final drag = await tester.startGesture(tester.getCenter(button));
    await drag.moveBy(const Offset(0, -60));
    await tester.pump(const Duration(milliseconds: 160));
    await drag.moveBy(const Offset(0, -30));
    await tester.pump(const Duration(milliseconds: 64));
    expect(controller.offset, greaterThan(0));
    expect(tester.getTopRight(child).dx, before);
    await drag.up();
    await tester.pumpAndSettle();
    expect(opened, 0);
  });

  testWidgets('减少动态效果保留点击与文字可访问性，按住不缩放', (tester) async {
    var opened = 0;
    await tester.pumpWidget(page(open: () => opened++, reduced: true));
    final before = tester.getTopRight(child).dx;
    final press = await tester.startGesture(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 125));
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getTopRight(child).dx, before);
    await press.up();
    expect(opened, 1);
    await tester.pumpAndSettle();
    await tester.pumpWidget(page(reduced: true));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(opened, 1);
  });
}

class _CardPaintCounter extends CustomPainter {
  _CardPaintCounter(this.onPaint);
  final VoidCallback onPaint;
  @override
  void paint(Canvas canvas, Size size) => onPaint();
  @override
  bool shouldRepaint(_CardPaintCounter oldDelegate) => false;
}
