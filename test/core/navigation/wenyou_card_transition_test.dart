import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_card_transition.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';

const _card = Key('source-card');
const _destination = Key('destination');
const _screen = Size(360, 800);

class _Scene {
  final visible = ValueNotifier(true);
  final scroll = ScrollController(initialScrollOffset: 80);
  late final GoRouter router;
  int builds = 0;
  String? result;

  Future<void> show(WidgetTester tester, {bool dark = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _screen;
    addTearDown(tester.view.reset);
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Padding(
              padding: const EdgeInsets.only(top: 80, bottom: 60),
              child: ListView(
                controller: scroll,
                children: [
                  const SizedBox(height: 280),
                  ValueListenableBuilder(
                    valueListenable: visible,
                    builder: (context, value, _) => !value
                        ? const SizedBox(height: 180)
                        : Align(
                            alignment: Alignment.centerRight,
                            child: Builder(
                              builder: (context) => InkWell(
                                key: _card,
                                onTap: () async {
                                  result = await context.push<String>(
                                    '/details/7?post=31',
                                    extra: WenyouCardOrigin.capture(context),
                                  );
                                },
                                child: const SizedBox(width: 160, height: 180),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 900),
                ],
              ),
            ),
          ),
        ),
        wenyouCardRoute(
          path: '/details/:id',
          name: 'details',
          builder: (context, state) {
            builds++;
            return Scaffold(
              key: _destination,
              body: Text(
                '${state.pathParameters['id']}/${state.uri.queryParameters['post']}',
              ),
            );
          },
        ),
      ],
    );
    addTearDown(() {
      router.dispose();
      scroll.dispose();
      visible.dispose();
    });
    await tester.pumpWidget(
      MaterialApp.router(
        theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
          platform: TargetPlatform.android,
        ),
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.byKey(_card));
    await tester.pump();
    await tester.pump();
  }
}

ClipRRect _clip(WidgetTester tester) => tester.widget<ClipRRect>(
  find
      .descendant(
        of: find.byType(WenyouCardTransition),
        matching: find.byType(ClipRRect),
      )
      .first,
);
RRect _outline(WidgetTester tester) => _clip(tester).clipper!.getClip(_screen);

void main() {
  for (final dark in [false, true]) {
    testWidgets('从滚动后的实际卡片展开，正文全程保持全宽，返回原位 dark=$dark', (tester) async {
      final scene = _Scene();
      await scene.show(tester, dark: dark);
      final source = tester.getRect(find.byKey(_card));
      await scene.open(tester);
      final transition = tester.widget<WenyouCardTransition>(
        find.byType(WenyouCardTransition),
      );
      expect(transition.origin.bounds, source);
      expect(jsonEncode(transition.origin), 'null');
      expect(_outline(tester).outerRect, source);
      expect(find.text('7/31'), findsOneWidget);
      final route = ModalRoute.of(tester.element(find.byKey(_destination)))!;
      expect(route.transitionDuration, WenyouFoundationMotion.slow);
      expect(route.reverseTransitionDuration, WenyouFoundationMotion.standard);
      final body = tester.element(find.byKey(_destination));
      await tester.pump(WenyouFoundationMotion.slow ~/ 4);
      final frame = _outline(tester);
      expect(frame.width, inExclusiveRange(source.width, _screen.width));
      expect(
        frame.height,
        greaterThan(source.height + (_screen.height - source.height) / 4),
      );
      expect(frame.tlRadiusX, inExclusiveRange(0, _outlineRadius(transition)));
      expect(tester.getSize(find.byKey(_destination)), _screen);
      expect(tester.element(find.byKey(_destination)), same(body));
      await tester.pumpAndSettle();
      expect(_outline(tester).outerRect, Offset.zero & _screen);
      expect(_clip(tester).clipBehavior, Clip.none);
      expect(scene.builds, 1);
      scene.router.pop('saved');
      await tester.pump();
      await tester.pump(WenyouFoundationMotion.standard ~/ 2);
      expect(
        _outline(tester).height,
        inExclusiveRange(source.height, _screen.height),
      );
      await tester.pumpAndSettle();
      expect(scene.result, 'saved');
      expect(scene.scroll.offset, 80);
      expect(tester.getRect(find.byKey(_card)), source);
    });
  }

  testWidgets('窄卡片标题跟随左边缘，转场不对整页做半透明合成', (tester) async {
    final scene = _Scene();
    await scene.show(tester);
    await scene.open(tester);
    final target = find.byKey(_destination);
    final visibility = find
        .descendant(
          of: find.byType(WenyouCardTransition),
          matching: find.byType(Opacity),
        )
        .first;
    var last = _outline(tester);
    var shown = false;
    for (var frame = 1; frame <= 15; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      final shape = _outline(tester);
      expect(shape.width, greaterThanOrEqualTo(last.width));
      expect(shape.height, greaterThanOrEqualTo(last.height));
      if (frame == 1) {
        // 第一帧不过早用掉大半行程。
        expect(
          shape.height - last.height,
          lessThan((_screen.height - last.height) / 10),
        );
      }
      final alpha = tester.widget<Opacity>(visibility).opacity;
      expect(alpha, anyOf(0.0, 1.0));
      if (alpha == 1) {
        shown = true;
        final topLeft = tester.getTopLeft(target);
        expect(topLeft.dx, closeTo(shape.left, .01));
        expect(topLeft.dy, closeTo(shape.top, .01));
      } else {
        expect(shown, isFalse);
        expect(target.hitTestable(), findsNothing);
      }
      last = shape;
    }
    expect(shown, isTrue);
    expect(scene.builds, 1);
    expect(last.outerRect, Offset.zero & _screen);
    await tester.pumpAndSettle();
  });

  testWidgets('展开中立刻返回没有跳帧，随后直达同一详情不携带上次的来源', (tester) async {
    final scene = _Scene();
    await scene.show(tester);
    await scene.open(tester);
    await tester.pump(const Duration(milliseconds: 45));
    final before = _outline(tester);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(_outline(tester).height, closeTo(before.height, .01));
    await tester.pumpAndSettle();
    expect(find.byKey(_destination), findsNothing);
    scene.router.go('/details/7?post=31');
    await tester.pumpAndSettle();
    expect(find.byType(WenyouCardTransition), findsNothing);
    expect(find.text('7/31'), findsOneWidget);
  });

  testWidgets('被部分遮挡的卡片从可见范围展开，来源移除后不向错误位置收回', (tester) async {
    final scene = _Scene();
    await scene.show(tester);
    scene.scroll.jumpTo(320);
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byKey(_card));
    expect(card.top, lessThan(80));
    await scene.open(tester);
    expect(_outline(tester).top, 80);
    expect(_outline(tester).bottom, card.bottom);
    await tester.pumpAndSettle();
    scene.visible.value = false;
    await tester.pumpAndSettle();
    scene.router.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final frame = _outline(tester);
    expect(
      (frame.center - _screen.center(Offset.zero)).distance,
      lessThan(.01),
    );
    expect(frame.width, inExclusiveRange(_screen.width * .9, _screen.width));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('减少动态效果时只切换页面，无展开、遮罩或额外延迟', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final scene = _Scene();
    await scene.show(tester);
    await scene.open(tester);
    final route = ModalRoute.of(tester.element(find.byKey(_destination)))!;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(tester.getRect(find.byKey(_destination)), Offset.zero & _screen);
    expect(_clip(tester).clipBehavior, Clip.none);
  });

  testWidgets('详情页改变窗口大小后不再收向旧屏幕坐标', (tester) async {
    final scene = _Scene();
    await scene.show(tester);
    await scene.open(tester);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(590, 600);
    await tester.pumpAndSettle();
    scene.router.pop();
    await tester.pump();
    await tester.pump(WenyouFoundationMotion.standard ~/ 2);
    const resized = Size(590, 600);
    final outline = _clip(tester).clipper!.getClip(resized);
    expect(
      (outline.center - resized.center(Offset.zero)).distance,
      lessThan(.01),
    );
    expect(outline.width, inExclusiveRange(resized.width * .9, resized.width));
    expect(tester.getSize(find.byKey(_destination)), resized);
    await tester.pumpAndSettle();
    expect(find.byKey(_card), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

double _outlineRadius(WenyouCardTransition transition) =>
    transition.origin.corners.topLeft.x;
