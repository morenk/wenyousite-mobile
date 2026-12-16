import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_cover.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_loading.dart';

import '../../support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);

  for (final reduced in [true, false]) {
    testWidgets('目标已在视口内连续稳定时无需额外等待，减少动画 $reduced', (tester) async {
      final key = GlobalKey<_HarnessState>();
      await tester.pumpWidget(_app(key, reduceMotion: reduced));
      await tester.pump(const Duration(milliseconds: 16));
      expect(key.currentState!.reveals, 0);
      expect(find.text('目标操作').hitTestable(), findsNothing);
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (reduced) {
        expect(key.currentState!.reveals, 1);
        expect(find.text('目标操作').hitTestable(), findsOneWidget);
      } else {
        expect(_opacity(tester), inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
      }
      expect(key.currentState!.reveals, 1);
    });
  }

  testWidgets('淡出时前文增高而全页总长不变，重新盖住并对齐后只揭开一次', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await _untilFading(tester);
    final state = key.currentState!;
    final target = find.byKey(state.targetKey);
    final top = tester.getTopLeft(target).dy;
    final extent = state.controller.position.maxScrollExtent;
    state.update(lead: 960);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump();
    expect(state.controller.position.maxScrollExtent, extent);
    expect(_opacity(tester), 1);
    expect(state.reveals, 0);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(target).dy, closeTo(top, 1));
    expect(state.reveals, 1);
  });

  testWidgets('同一坐标已揭开后临时不可定位，不把继续阅读的用户拉回入口', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await tester.pumpAndSettle();
    final state = key.currentState!;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -330));
    await tester.pumpAndSettle();
    final y = state.controller.offset;
    state.update(ready: false);
    await tester.pump();
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    state.update(ready: true);
    await tester.pumpAndSettle();
    expect(state.reveals, 1);
    expect(state.controller.offset, closeTo(y, 1));
  });

  testWidgets('返回时原楼层已缩短，失效的条目内偏移不能把读者送到下一楼', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key, ready: false));
    key.currentState!
      ..offset = 900
      ..update(ready: true);
    await tester.pumpAndSettle();
    expect(key.currentState!.reveals, 1);
    expect(find.text('目标操作').hitTestable(), findsOneWidget);
    expect(key.currentState!.controller.offset, closeTo(900, 1));
  });

  testWidgets('目标稳定后按 Foundation 淡出，结束前隔离操作和读屏且不移动正文', (tester) async {
    final semantics = tester.ensureSemantics();
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    expect(_opacity(tester), 1);
    expect(find.bySemanticsLabel('目标操作'), findsNothing);
    await _untilFading(tester);
    final targetTop = tester.getTopLeft(
      find.byKey(key.currentState!.targetKey),
    );
    expect(_opacity(tester), inExclusiveRange(0, 1));
    expect(find.text('目标操作').hitTestable(), findsNothing);
    expect(find.bySemanticsLabel('目标操作'), findsNothing);
    expect(key.currentState!.reveals, 0);
    await tester.pump(WenyouFoundationMotion.standard);
    await tester.pump();
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(find.bySemanticsLabel('目标操作'), findsOneWidget);
    expect(key.currentState!.reveals, 1);
    expect(
      tester.getTopLeft(find.byKey(key.currentState!.targetKey)),
      targetTop,
    );
    await tester.tap(find.text('目标操作'));
    expect(key.currentState!.taps, 1);
    semantics.dispose();
  });

  testWidgets('淡出时目标后的图片增高，原本受短尾限制的楼层重新顶齐', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key, ready: false));
    key.currentState!
      ..tail = 0
      ..update(ready: true);
    await _untilFading(tester);
    expect(key.currentState!.controller.offset, lessThan(900));
    key.currentState!
      ..tail = 1000
      ..update();
    await tester.pumpAndSettle();
    expect(key.currentState!.controller.offset, closeTo(900, 1));
    expect(key.currentState!.reveals, 1);
  });

  testWidgets('淡出期间文字重排但外框不变，揭开前重取书签落点', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key, ready: false));
    var rowOffset = 20.0;
    key.currentState!.resolver = () => rowOffset;
    key.currentState!.update(ready: true);
    await _untilFading(tester);
    expect(key.currentState!.controller.offset, closeTo(920, 1));
    rowOffset = 80;
    await tester.pumpAndSettle();
    expect(key.currentState!.controller.offset, closeTo(980, 1));
    expect(key.currentState!.reveals, 1);
  });

  testWidgets('淡出途中切换坐标立即盖回，旧动画不能揭开新目标', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await _untilFading(tester);
    key.currentState!.update(target: 'second', ready: false);
    await tester.pump();
    expect(_opacity(tester), 1);
    await tester.pump(const Duration(seconds: 1));
    expect(_opacity(tester), 1);
    expect(key.currentState!.reveals, 0);
    key.currentState!.update(ready: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(key.currentState!.reveals, 1);
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('淡出途中失败保留错误与返回，重试从不透明等待重新开始', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await _untilFading(tester);
    key.currentState!.update(issue: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_opacity(tester), 1);
    expect(key.currentState!.reveals, 0);
    expect(find.text('加载失败').hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const Key('discussion-target-return')));
    expect(key.currentState!.backs, 1);
    key.currentState!.update(target: 'retry', issue: false, ready: false);
    await tester.pump();
    expect(find.byType(DiscussionTargetLoading), findsOneWidget);
    expect(_opacity(tester), 1);
    key.currentState!.update(ready: true);
    await tester.pumpAndSettle();
    expect(key.currentState!.reveals, 1);
  });

  testWidgets('等待中开启减少动画立即静止，目标稳定后直接显现', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key, ready: false));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pumpWidget(_app(key, reduceMotion: true, ready: false));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
    key.currentState!.update(ready: true);
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.byKey(const Key('discussion-target-cover')).evaluate().isEmpty) {
        break;
      }
      expect(_opacity(tester), 1);
    }
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(key.currentState!.reveals, 1);
  });

  testWidgets('淡出中开启减少动画直接完成且只回调一次', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await _untilFading(tester);
    await tester.pumpWidget(_app(key, reduceMotion: true));
    await tester.pump();
    expect(find.byKey(const Key('discussion-target-cover')), findsNothing);
    expect(key.currentState!.reveals, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(key.currentState!.reveals, 1);
  });

  testWidgets('动画中返回销毁不产生延迟回调或异常', (tester) async {
    final key = GlobalKey<_HarnessState>();
    await tester.pumpWidget(_app(key));
    await _untilFading(tester);
    final state = key.currentState!;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
    expect(state.reveals, 0);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('定位等待视觉 ${dark ? 'dark' : 'light'} ${scale}x', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(scale == 2 ? 320 : 360, 640);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        await tester.pumpWidget(
          _app(
            GlobalKey<_HarnessState>(),
            ready: false,
            dark: dark,
            scale: scale,
            reduceMotion: true,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('正在定位目标楼层'), findsOneWidget);
        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile(
            'goldens/target_loading_${dark ? 'dark' : 'light'}_${scale}x.png',
          ),
        );
        await tester.pump(const Duration(seconds: 5));
        expect(
          find.byKey(const Key('discussion-target-return')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}

double _opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.byKey(const Key('discussion-target-transition')),
    )
    .opacity
    .value;

Future<void> _untilFading(WidgetTester tester) async {
  for (var frame = 0; frame < 60; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (_opacity(tester) < 1) return;
  }
  fail('真实目标布局稳定后应开始淡出');
}

Widget _app(
  GlobalKey<_HarnessState> key, {
  bool ready = true,
  bool reduceMotion = false,
  bool dark = false,
  double scale = 1,
}) => MaterialApp(
  theme: dark ? AppTheme.dark : AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduceMotion,
      textScaler: TextScaler.linear(scale),
    ),
    child: child!,
  ),
  home: _Harness(key: key, ready: ready),
);

class _Harness extends StatefulWidget {
  const _Harness({super.key, this.ready = true});
  final bool ready;
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  final targetKey = GlobalKey();
  final listKey = GlobalKey();
  final controller = ScrollController();
  late bool ready = widget.ready;
  bool issue = false;
  double lead = 900;
  double? tail;
  double Function()? resolver;
  double? offset;
  String target = 'first';
  int reveals = 0, taps = 0, backs = 0;

  void update({String? target, bool? ready, bool? issue, double? lead}) =>
      setState(() {
        this.lead = lead ?? this.lead;
        this.target = target ?? this.target;
        this.ready = ready ?? this.ready;
        this.issue = issue ?? this.issue;
      });

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('主题讨论')),
    body: DiscussionTargetCover(
      scope: target,
      targetId: target,
      loadingLabel: '正在定位目标楼层',
      revealedLabel: '已定位到目标楼层',
      targetKey: targetKey,
      itemListKey: listKey,
      scrollController: controller,
      targetIndex: 1,
      itemCount: 3,
      targetOffset: offset,
      targetOffsetResolver: resolver,
      canLocate: ready,
      isLoadingPage: false,
      hasMore: false,
      onLoadMore: () {},
      onRetry: () {},
      onBack: () => backs++,
      onRevealed: () => reveals++,
      issue: issue ? const Text('加载失败') : null,
      child: CustomScrollView(
        controller: controller,
        slivers: [
          SliverList.list(
            key: listKey,
            children: [
              SizedBox(height: lead),
              SizedBox(
                key: targetKey,
                height: 300,
                child: Column(
                  children: [
                    Text(target),
                    TextButton(
                      onPressed: () => taps++,
                      child: const Text('目标操作'),
                    ),
                  ],
                ),
              ),
              SizedBox(height: tail ?? 1900 - lead),
            ],
          ),
        ],
      ),
    ),
  );
}
