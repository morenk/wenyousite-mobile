import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets('过渡反复重建复用曲线，替换和销毁时移除旧监听，全屏 $fullscreen', (tester) async {
      final first = _TrackedAnimation();
      final next = _TrackedAnimation();
      PageRoute<void>? route;
      Future<void> show(_TrackedAnimation animation) => tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              route ??=
                  wenyouFullscreenRoute<void>(
                        context: context,
                        builder: (_) => const SizedBox(),
                      )
                      as PageRoute<void>;
              const secondary = AlwaysStoppedAnimation<double>(0);
              const child = SizedBox();
              if (fullscreen) {
                return route!.buildTransitions(
                  context,
                  animation,
                  secondary,
                  child,
                );
              }
              return const WenyouPageTransitionsBuilder()
                  .buildTransitions<void>(
                    route!,
                    context,
                    animation,
                    secondary,
                    child,
                  );
            },
          ),
        ),
      );
      for (var frame = 0; frame < 20; frame++) {
        await show(first);
      }
      expect(_outline(tester).width, inExclusiveRange(0, 800));
      expect(first.listeners, hasLength(1));
      await show(next);
      expect(first.listeners, isEmpty);
      expect(next.listeners, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(next.listeners, isEmpty);
    });
  }
  testWidgets('Android 普通路由从中心展开，折返连贯且正文只构建一次', (tester) async {
    final observer = _RecordingNavigatorObserver();
    var destinationBuilds = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) {
            return GestureDetector(
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) {
                    destinationBuilds += 1;
                    return const Scaffold(body: Text('目标页'));
                  },
                ),
              ),
              child: const Text('打开'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pump();

    final route = observer.lastPushed! as PageRoute<void>;
    expect(route.transitionDuration, WenyouFoundationMotion.slow);
    expect(route.reverseTransitionDuration, WenyouFoundationMotion.standard);
    await tester.pump();
    final initial = _outline(tester);
    expect(initial.center, const Offset(400, 300));
    expect(initial.width, inExclusiveRange(0, 800));
    await tester.pump(const Duration(milliseconds: 90));
    final entering = _outline(tester);
    expect(entering.width, inExclusiveRange(initial.width, 800));
    expect((entering.center - initial.center).distance, lessThan(.01));
    expect(find.byType(SlideTransition), findsNothing);
    expect(destinationBuilds, 1);
    Navigator.of(tester.element(find.text('目标页'))).pop();
    await tester.pump();
    expect(_outline(tester), entering);
    await tester.pump(const Duration(milliseconds: 45));
    expect(_outline(tester).width, lessThan(entering.width));
    expect(destinationBuilds, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('全屏媒体沿用页面展开与收回，保持全屏任务语义', (tester) async {
    final observer = _RecordingNavigatorObserver();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) {
            return GestureDetector(
              onTap: () => pushWenyouFullscreenPage<void>(
                context: context,
                builder: (_) => const Scaffold(body: Text('原图')),
              ),
              child: const Text('查看'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('查看'));
    await tester.pump();

    final route = observer.lastPushed! as PageRoute<void>;
    expect(route.fullscreenDialog, isTrue);
    expect(route.transitionDuration, WenyouFoundationMotion.slow);
    expect(route.reverseTransitionDuration, WenyouFoundationMotion.standard);
    await tester.pump(const Duration(milliseconds: 60));
    final open = _outline(tester);
    expect((open.center - const Offset(400, 300)).distance, lessThan(.01));
    expect(open.height, inExclusiveRange(0, 600));
    await tester.pumpAndSettle();
    expect(_outline(tester), const Rect.fromLTWH(0, 0, 800, 600));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(WenyouFoundationMotion.standard ~/ 2);
    expect(_outline(tester).height, inExclusiveRange(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('查看'), findsOneWidget);
  });

  testWidgets('关闭动画时页面路由降为零时长', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final observer = _RecordingNavigatorObserver();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.android),
        navigatorObservers: [observer],
        home: Builder(
          builder: (context) => GestureDetector(
            onTap: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('目标页')),
              ),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pump();

    final route = observer.lastPushed! as PageRoute<void>;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    expect(find.text('目标页'), findsOneWidget);
    expect(find.byType(SlideTransition), findsNothing);
    expect(find.byType(FadeTransition), findsNothing);
  });

  testWidgets('直达兜底页保持瞬时切换', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (currentContext) {
            context = currentContext;
            return const SizedBox();
          },
        ),
      ),
    );

    final page = wenyouInstantPage<void>(
      key: const ValueKey('instant'),
      child: const SizedBox(),
    );
    final route = page.createRoute(context) as PageRoute<void>;

    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
  });
}

class _TrackedAnimation extends AlwaysStoppedAnimation<double> {
  _TrackedAnimation() : super(0.5);
  final listeners = <AnimationStatusListener>[];

  @override
  void addStatusListener(AnimationStatusListener listener) =>
      listeners.add(listener);

  @override
  void removeStatusListener(AnimationStatusListener listener) =>
      listeners.remove(listener);
}

class _RecordingNavigatorObserver extends NavigatorObserver {
  Route<dynamic>? lastPushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (previousRoute != null) lastPushed = route;
  }
}

Rect _outline(WidgetTester tester) {
  final clips = tester
      .widgetList<ClipRRect>(find.byType(ClipRRect))
      .where((clip) => clip.clipper != null);
  return clips
      .map((clip) => clip.clipper!.getClip(const Size(800, 600)).outerRect)
      .reduce((a, b) => a.width < b.width ? a : b);
}
