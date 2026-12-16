import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_sliver_list.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_window_prefetch.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_scroll_policy.dart';

void main() {
  for (final dy in [12.0, -12.0]) {
    testWidgets('手指持续移动 $dy 时，前一条回复高度变化只补布局差值', (tester) async {
      final list = await _mount(tester);
      final drag = await list.drag(tester, dy.sign);
      for (final change in [-420.0, 280.0, -100.0]) {
        final top = list.top(tester, 78);
        list.resize(76, change);
        await drag.moveBy(Offset(0, dy));
        await tester.pump(const Duration(milliseconds: 16));
        expect(list.top(tester, 78), closeTo(top + dy, .5));
        expect(list.scroll.position.isScrollingNotifier.value, isTrue);
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('向前甩动时离屏图片缩短不会把正文推回后面的回复', (tester) async {
    final list = await _mount(tester);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 90),
      1400,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final top = list.top(tester, 78);
    list.resize(76, -560);
    await tester.pump(const Duration(milliseconds: 16));
    final moved = list.top(tester, 78) - top;
    expect(moved, inExclusiveRange(0, 30));
    expect(list.scroll.position.isScrollingNotifier.value, isTrue);
    await tester.pump(const Duration(milliseconds: 16));
    expect(list.top(tester, 78), greaterThan(top + moved));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final amount in [-2800.0, 3600.0]) {
    testWidgets('前一层多图同帧改变 $amount 超过两屏也不能丢失阅读行', (tester) async {
      final list = await _mount(tester);
      final drag = await list.drag(tester, 1);
      final top = list.top(tester, 78);
      list.resize(76, amount);
      await drag.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
      expect(list.top(tester, 78), closeTo(top + 12, .5));
      await drag.up();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('贴着窗口首条向前阅读时前插一页，第一次布局就应跟手', (tester) async {
    final list = await _mount(tester);
    list.scroll.jumpTo(170);
    await tester.pumpAndSettle();
    final drag = await list.drag(tester, 1);
    final top = list.top(tester, 69);
    final fraction = list.quick.fraction;
    list.extend(before: true);
    await drag.moveBy(const Offset(0, 12));
    await tester.pump(const Duration(milliseconds: 16));
    expect(list.top(tester, 69), closeTo(top + 12, .5));
    expect(list.quick.fraction, inInclusiveRange(fraction - .01, fraction));
    await drag.up();
    await tester.pumpAndSettle();
  });

  testWidgets('长短回复交替进入缓存时阅读滑块与单向拖动同向且连续', (tester) async {
    final list = await _mount(tester);
    final gesture = await list.drag(tester, -1);
    for (final dy in [-18.0, 18.0]) {
      for (var frame = 0; frame < 95; frame++) {
        final old = list.quick.fraction;
        await gesture.moveBy(Offset(0, dy));
        await tester.pump(const Duration(milliseconds: 16));
        final change = (list.quick.fraction - old) * -dy.sign;
        expect(change, inInclusiveRange(0, .01), reason: '帧 $frame, 方向 $dy');
      }
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('翻页抵达时正文和可见滑块不跳，反向时立即跟手', (tester) async {
    final list = await _mount(tester);
    final gesture = await list.drag(tester, -1);
    for (final before in [false, true]) {
      final old = list.quick.fraction;
      final top = list.top(tester, 78);
      list.extend(before: before);
      await tester.pump();
      expect(list.top(tester, 78), closeTo(top, .5));
      expect(list.quick.fraction, closeTo(old, .0001));
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 16));
      final forward = list.quick.fraction;
      expect(forward, greaterThan(old));
      await gesture.moveBy(const Offset(0, 15));
      await tester.pump(const Duration(milliseconds: 16));
      expect(list.quick.fraction, lessThan(forward));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('定位后手指尚未移动，前图缩短不应误判为折返并撤销补页', (tester) async {
    final list = await _mount(tester);
    list.quick.synchronize(scope: 'mixed', enabled: false);
    list.scroll.jumpTo(list.startOf(78) + 210);
    await tester.pumpAndSettle();
    list.quick.synchronize(
      scope: 'mixed',
      enabled: true,
      contentRevision: list.rows,
      hasAfter: true,
      hasBefore: true,
    );
    final pending = Completer<void>();
    final prefetch = DiscussionWindowPrefetch(
      reading: list.quick,
      isMounted: () => list.mounted,
    );
    addTearDown(prefetch.dispose);
    final requests = <bool>[];
    prefetch.update(
      ids: [for (var i = 69; i <= 80; i++) 'reply-$i'],
      ready: true,
      hasBefore: true,
      hasAfter: true,
      load: (before) async {
        requests.add(before);
        await pending.future;
      },
    );
    await tester.pump();
    expect(requests, [false]);
    final travel = list.quick.scrollTravel;
    final before = list.top(tester, 78);
    list.resize(76, -420);
    await tester.pumpAndSettle();
    expect(list.top(tester, 78), closeTo(before, 1));
    expect(list.quick.scrollTravel, closeTo(travel, .5));
    expect(prefetch.canApply, isTrue);
    pending.complete();
    await tester.pumpAndSettle();
  });

  for (final textBelow in [false, true]) {
    for (final height in [200.0, 680.0]) {
      testWidgets('静止阅读图片中段时高度变为 $height，首帧和后续帧保留图中同一点，图下有字=$textBelow', (
        tester,
      ) async {
        final list = await _mount(tester);
        list.textBelow = textBelow;
        list.setImage(420);
        await tester.pumpAndSettle();
        list.scroll.jumpTo(list.startOf(78) + 210);
        await tester.pumpAndSettle();
        expect(list.quick.visibleBookmark?.number, 78);
        expect(list.quick.captureBookmark()?.textAnchor != null, textBelow);
        expect(list.top(tester, 78), closeTo(-210, 1));
        list.setImage(height);
        await tester.pump();
        expect(list.top(tester, 78), closeTo(-height / 2, 1));
        await tester.pumpAndSettle();
        expect(list.top(tester, 78), closeTo(-height / 2, 1));
        expect(list.quick.captureBookmark()?.number, 78);
      });
    }
  }

  testWidgets('前图缩短的像素校正不撤销下一页，手指折返才撤销', (tester) async {
    final list = await _mount(tester);
    final pending = Completer<void>();
    final prefetch = DiscussionWindowPrefetch(
      reading: list.quick,
      isMounted: () => list.mounted,
    );
    final requests = <bool>[];
    prefetch.update(
      ids: [for (var i = 69; i <= 80; i++) 'reply-$i'],
      ready: true,
      hasBefore: true,
      hasAfter: true,
      load: (before) async {
        requests.add(before);
        await pending.future;
      },
    );
    await tester.pump();
    expect(requests, [false]);
    final drag = await list.drag(tester, -1);
    list.resize(76, -420);
    await drag.moveBy(const Offset(0, -12));
    await tester.pump(const Duration(milliseconds: 16));
    expect(prefetch.canApply, isTrue);
    await drag.moveBy(const Offset(0, 12));
    await tester.pump(const Duration(milliseconds: 16));
    expect(prefetch.canApply, isFalse);
    prefetch.dispose();
    pending.complete();
    await drag.up();
    await tester.pumpAndSettle();
  });

  for (final grow in [280.0, -280.0]) {
    testWidgets('抓住已唤醒的滑块后前图高度变化 $grow，微调从校正后的位置继续', (tester) async {
      final list = await _mount(tester);
      final gesture = await list.drag(tester, -1);
      await gesture.up();
      list.quick.setKeyboardFocus(true);
      await tester.pump();
      final held = list.quick.grab();
      expect(list.quick.isDragging, isTrue);
      final top = list.top(tester, 78);
      list.resize(76, grow);
      await tester.pump();
      expect(list.top(tester, 78), closeTo(top, 1));
      list.quick.updateDrag(held + .001);
      await tester.pump();
      expect(top - list.top(tester, 78), inExclusiveRange(0, 50));
      list.quick.endDrag(held + .001);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('触摸唤醒后滑块拖到底放开，再补页可继续向下读', (tester) async {
    final list = await _mount(tester);
    final gesture = await list.drag(tester, -1);
    await gesture.up();
    list.quick.setKeyboardFocus(true);
    await tester.pump();
    list.quick.grab();
    list.quick.updateDrag(1);
    await tester.pumpAndSettle();
    list.quick.endDrag(1);
    await tester.pumpAndSettle();
    final stopped = list.scroll.offset;
    list.extend(before: false);
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(stopped, 1));
    final after = list.quick.fraction;
    expect(after, lessThan(1));
    final next = await list.drag(tester, -1);
    expect(list.quick.fraction, greaterThan(after));
    await next.up();
    await tester.pumpAndSettle();
  });

  testWidgets('正文抵达当前页尾后补页，继续拖动仍有可用滑块行程', (tester) async {
    final list = await _mount(tester);
    list.quick.setKeyboardFocus(true);
    list.quick.seekEdge(true);
    await tester.pumpAndSettle();
    list.scroll.jumpTo(list.scroll.offset - 80);
    await tester.pumpAndSettle();
    final drag = await list.drag(tester, -1);
    await drag.moveBy(const Offset(0, -110));
    await tester.pump(const Duration(milliseconds: 16));
    expect(list.scroll.position.extentAfter, closeTo(0, 1));
    final before = list.quick.fraction;
    list.extend(before: false);
    await tester.pump();
    expect(list.quick.fraction, closeTo(before, .0001));
    await drag.moveBy(const Offset(0, -70));
    await tester.pump(const Duration(milliseconds: 16));
    expect(list.quick.fraction, greaterThan(before));
    await drag.up();
    await tester.pumpAndSettle();
  });

  testWidgets('连续键盘翻页在同一帧内累计，原方向立即可反转', (tester) async {
    final list = await _mount(tester);
    list.quick.setKeyboardFocus(true);
    await tester.pump();
    final start = list.scroll.offset;
    list.quick.stepByViewport(1);
    list.quick.stepByViewport(1);
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(start + 1400, 1));
    list.quick.stepByViewport(-1);
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(start + 700, 1));
  });

  testWidgets('触摸阅读后异步补页，再按键向下翻页时滑块不能倒退', (tester) async {
    final list = await _mount(tester);
    final drag = await list.drag(tester, -1);
    await drag.up();
    list.quick.setKeyboardFocus(true);
    await tester.pumpAndSettle();
    final start = list.scroll.offset;
    final before = list.quick.fraction;
    list.extend(before: false);
    await tester.pumpAndSettle();
    expect(list.quick.fraction, closeTo(before, .0001));
    list.quick.stepByViewport(1);
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(start + 700, 1));
    expect(list.quick.fraction, greaterThan(before));
    list.quick.stepByViewport(-1);
    await tester.pumpAndSettle();
    expect(list.scroll.offset, closeTo(start, 1));
    // 中间会有短楼层加入和离开，估算长度发生变化，按可见位移验收。
    final height = list.scroll.position.viewportDimension;
    expect((list.quick.fraction - before) * height, closeTo(0, .5));
  });
}

Future<_DiscussionState> _mount(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 700);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final key = GlobalKey<_DiscussionState>();
  await tester.pumpWidget(MaterialApp(home: _Discussion(key: key)));
  final list = key.currentState!;
  list.scroll.jumpTo(list.startOf(78) + 180);
  await tester.pumpAndSettle();
  expect(list.quick.visibleBookmark?.number, 78);
  return list;
}

class _Discussion extends StatefulWidget {
  const _Discussion({super.key});
  @override
  State<_Discussion> createState() => _DiscussionState();
}

class _DiscussionState extends State<_Discussion> {
  final scroll = ScrollController();
  late final quick = ReadingQuickScrollController(
    scrollController: scroll,
    onUserNavigation: () {},
  );
  var rows = List.generate(20, (i) => 69 + i);
  double? imageHeight;
  bool textBelow = false;
  void setImage(double height) => setState(() => imageHeight = height);
  // 按原场景前后顺序混排长图文、短回复和骰子，不依赖真实正文或网络。
  final heights = <int, double>{
    70: 1800,
    72: 940,
    74: 2100,
    76: 2900,
    77: 430,
    78: 1100,
    79: 196,
    80: 145,
    81: 1860,
    83: 1150,
  };
  double height(int id) => heights[id] ?? 280;
  double startOf(int id) =>
      rows.takeWhile((n) => n != id).fold(0.0, (sum, n) => sum + height(n));
  double top(WidgetTester tester, int id) =>
      tester.getTopLeft(find.byKey(ValueKey(id))).dy;

  Future<TestGesture> drag(WidgetTester tester, double direction) async {
    final gesture = await tester.startGesture(const Offset(200, 300));
    await gesture.moveBy(Offset(0, direction * 40));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(Offset(0, direction * 20));
    await tester.pump(const Duration(milliseconds: 16));
    return gesture;
  }

  void resize(int id, double delta) =>
      setState(() => heights[id] = height(id) + delta);

  void extend({required bool before}) {
    quick.preserveVisiblePosition();
    setState(() {
      rows = before
          ? [...List.generate(20, (i) => 49 + i), ...rows]
          : [...rows, ...List.generate(20, (i) => 89 + i)];
    });
  }

  @override
  void dispose() {
    quick.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    quick.synchronize(
      scope: 'mixed',
      enabled: true,
      contentRevision: rows,
      hasAfter: true,
      hasBefore: true,
    );
    return Scaffold(
      body: ReadingProgressViewport(
        controller: quick,
        child: CustomScrollView(
          controller: scroll,
          scrollCacheExtent: discussionScrollCacheExtent,
          physics: ReadingQuickScrollPhysics(controller: quick),
          slivers: [
            DiscussionSliverList(
              onCorrection: quick.applyLayoutCorrection,
              scope: 'mixed',
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final id = rows[index];
                  return ReadingPositionAnchor(
                    key: ValueKey(id),
                    controller: quick,
                    label: '#$id',
                    number: id,
                    postId: 'reply-$id',
                    child: id == 78 && imageHeight != null
                        ? Column(
                            children: [
                              DiscussionImageExtent(
                                child: SizedBox(
                                  height: imageHeight,
                                  width: 360,
                                ),
                              ),
                              if (textBelow) const Text('图片下方正文'),
                              const SizedBox(height: 1200),
                            ],
                          )
                        : SizedBox(height: height(id), child: Text('回复 $id')),
                  );
                },
                childCount: rows.length,
                findChildIndexCallback: (key) {
                  final index = rows.indexOf((key as ValueKey<int>).value);
                  return index < 0 ? null : index;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
