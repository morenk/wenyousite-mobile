import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_scope.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';

import '../text_fonts/font_test_fixture.dart';

class _DeferWhileMoving extends ClampingScrollPhysics {
  const _DeferWhileMoving({super.parent});

  @override
  _DeferWhileMoving applyTo(ScrollPhysics? ancestor) =>
      _DeferWhileMoving(parent: buildParent(ancestor));

  @override
  bool recommendDeferredLoading(
    double velocity,
    ScrollMetrics metrics,
    BuildContext context,
  ) => true;
}

class _Service extends TextFontService {
  _Service(this.runtime) : super(WenyouApi(), observePlatform: false);
  final TextFontRuntime runtime;
  bool warm = false;
  final ready = ValueNotifier(false);
  Completer<void>? remaining;
  @override
  Listenable get runtimeCreated => ready;
  @override
  TextFontRuntime? get currentRuntime => warm ? runtime : null;
  final owners = <Object>{};
  final priorities = <Object, (String, bool)>{};
  final requested = <String>{};
  int gaps = 0;

  @override
  Future<TextFontRuntime> retain(
    Object owner,
    Map<String, String> texts, {
    bool ahead = false,
  }) async {
    owners.add(owner);
    requested.addAll(texts.values);
    priorities[owner] = (texts.values.join(), ahead);
    runtime.setDemand(owner, texts, ahead: ahead);
    if (remaining != null) await remaining!.future;
    return runtime;
  }

  @override
  void release(Object owner) {
    priorities.remove(owner);
    if (owners.remove(owner) && owners.isEmpty) gaps++;
    runtime.release(owner);
  }
}

void main() {
  late TextFontRuntime runtime;
  late _Service service;
  late ScrollController scroll;
  late List<int> builds;
  late TextFontManifest manifest;

  setUp(() {
    manifest = FontTestFixture().manifest;
    runtime =
        TextFontRuntime(
            cache: MemoryFontCache(),
            download: (_) async => throw StateError('测试不应下载'),
          )
          ..requiresRuntimePolicy = true
          ..updateManifest(manifest);
    service = _Service(runtime);
    scroll = ScrollController();
    builds = List.filled(4, 0);
  });
  tearDown(() {
    service.ready.dispose();
    service.dispose();
    runtime.dispose();
    scroll.dispose();
  });

  void load(int index) {
    final shard = manifest.fonts['wenkai']!.shards[index];
    runtime.ledger.importEngineAttempt(
      hash: shard.asset.hash,
      family: shard.family,
      inputBytes: shard.asset.bytes,
      succeeded: true,
    );
    runtime.updateManifest(TextFontManifest.combined(manifest.fonts));
  }

  Future<void> mount(
    WidgetTester tester,
    List<String> rows,
    int shown, {
    ScrollPhysics? physics,
    double? firstLoadedHeight,
    bool readAhead = false,
  }) async {
    builds = List.filled(rows.length < 4 ? 4 : rows.length, 0);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [textFontServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: shown * 100,
              child: SingleChildScrollView(
                controller: scroll,
                physics: physics,
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      TextFontScope(
                        readAhead: readAhead,
                        texts: {'wenkai': rows[i]},
                        builder: (_, font) {
                          builds[i]++;
                          return SizedBox(
                            height:
                                i == 0 &&
                                    font?.loadedFamilies('wenkai').isNotEmpty ==
                                        true
                                ? firstLoadedHeight ?? 100
                                : 100,
                            child: Text(
                              rows[i],
                              key: ValueKey(i),
                              style: font?.style(
                                'wenkai',
                                const TextStyle(),
                                text: rows[i],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      service.priorities.values.where((item) => !item.$2),
      hasLength(shown),
    );
    builds.fillRange(0, builds.length, 0);
  }

  String? family(WidgetTester tester, int row) =>
      tester.widget<Text>(find.byKey(ValueKey(row))).style?.fontFamily;

  testWidgets('同屏首款字体提前完成时立即排版，不必等其他清单完成', (tester) async {
    final remaining = service.remaining = Completer<void>();
    await mount(tester, ['A', 'B'], 2);
    service.warm = true;
    service.ready.value = true;
    load(0);
    await tester.pumpAndSettle();
    expect(family(tester, 0), 'WYF1-abc-a');
    expect(family(tester, 1), isNull);
    expect(builds, [1, 0, 0, 0]);
    remaining.complete();
    load(1);
    await tester.pumpAndSettle();
    expect(family(tester, 1), 'WYF1-abc-b');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.owners, isEmpty);
  });

  testWidgets('动态正文首屏就准备下一屏，未显示的段落先完成排版，旧策略保持按需', (tester) async {
    final rows = ['A', 'B', 'C', 'D', 'E', 'F'];
    await mount(tester, rows, 1, readAhead: true);
    expect(service.priorities.values, [('A', false)]);
    await tester.pumpWidget(const SizedBox.shrink());
    service.dynamicEnabled = true;
    await mount(tester, rows, 1, readAhead: true);
    expect(service.priorities.values, [('A', false), ('B', true), ('C', true)]);
    load(1);
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(family(tester, 1), 'WYF1-abc-b');
    final before = builds[1];
    scroll.jumpTo(100);
    await tester.pumpAndSettle();
    expect(service.priorities.values, contains(('B', false)));
    expect(builds[1], before);
    expect(service.gaps, 1, reason: '仅旧策略页面卸载时释放全部');
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.owners, isEmpty);
  });

  testWidgets('滑块连续跳页时不申请途经内容，松手后下一帧准备目标与邻近段落', (tester) async {
    service.dynamicEnabled = true;
    await mount(tester, List.generate(32, (i) => 'A$i'), 1, readAhead: true);
    service.requested.clear();
    for (final destination in [700.0, 1300.0, 1900.0, 2500.0]) {
      scroll.jumpTo(destination);
      await tester.pump(const Duration(milliseconds: 16));
      expect(service.requested, isEmpty);
    }
    await tester.pumpAndSettle();
    expect(service.requested, {'A24', 'A25', 'A26', 'A27'});
    expect(service.priorities.values, contains(('A25', false)));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('整篇正文从远处进入准备范围，按各段位置加载，往返仍复用字形', (tester) async {
    service.dynamicEnabled = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [textFontServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 100,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    const SizedBox(height: 1800),
                    TextFontBodyBoundary(
                      child: Column(
                        children: [
                          for (var i = 0; i < 4; i++)
                            TextFontScope(
                              readAhead: true,
                              texts: {'wenkai': 'B$i'},
                              builder: (_, runtime) => SizedBox(
                                height: 100,
                                child: Text(
                                  'B$i',
                                  key: ValueKey(i),
                                  style: runtime?.style(
                                    'wenkai',
                                    const TextStyle(),
                                    text: 'B$i',
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.requested, isEmpty);
    scroll.jumpTo(1700);
    await tester.pumpAndSettle();
    expect(service.priorities.values, [('B0', true), ('B1', true)]);
    load(1);
    await tester.pumpAndSettle();
    expect(family(tester, 0), 'WYF1-abc-b');
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(service.owners, isEmpty);
    scroll.jumpTo(1800);
    await tester.pumpAndSettle();
    expect(service.priorities.values, [
      ('B0', false),
      ('B1', true),
      ('B2', true),
    ]);
    expect(family(tester, 0), 'WYF1-abc-b');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('密集段落最多准备最近八段，快速滑动时跳过途经的段落', (tester) async {
    service.dynamicEnabled = true;
    await mount(
      tester,
      List.generate(40, (i) => 'A$i'),
      6,
      readAhead: true,
      physics: const _DeferWhileMoving(),
    );
    expect(
      service.priorities.values.where((entry) => entry.$2),
      List.generate(8, (i) => ('A${i + 6}', true)),
    );
    expect(service.requested, hasLength(14));
    service.requested.clear();
    final motion = scroll.animateTo(
      2600,
      duration: const Duration(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(service.requested, isEmpty);
    await tester.pumpAndSettle();
    await motion;
    expect(service.priorities.values.where((entry) => entry.$2), hasLength(8));
    expect(service.requested, List.generate(14, (i) => 'A${i + 26}').toSet());
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('快速跨过远处段落后只准备落点附近，反向阅读也会切换前后范围', (tester) async {
    service.dynamicEnabled = true;
    final rows = List.generate(16, (i) => 'A$i');
    await mount(tester, rows, 1, readAhead: true);
    scroll.jumpTo(1000);
    await tester.pumpAndSettle();
    expect(
      service.priorities.values,
      unorderedEquals([
        ('A9', true),
        ('A10', false),
        ('A11', true),
        ('A12', true),
      ]),
    );
    scroll.jumpTo(900);
    await tester.pumpAndSettle();
    expect(
      service.priorities.values,
      unorderedEquals([
        ('A7', true),
        ('A8', true),
        ('A9', false),
        ('A10', true),
      ]),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.owners, isEmpty);
  });

  test('仅向排版引擎传入命中的家族，保留原样式、系统回退与清单顺序', () {
    const base = TextStyle(
      fontFamily: 'system',
      fontFamilyFallback: ['emoji'],
      fontWeight: FontWeight.bold,
    );
    load(0);
    expect(runtime.style('wenkai', base, text: 'B🙂'), same(base));
    load(1);
    final mixed = runtime.style('wenkai', base, text: '🙂BA');
    expect(mixed.fontFamily, 'WYF1-abc-a');
    expect(mixed.fontFamilyFallback, ['WYF1-abc-b', 'system', 'emoji']);
    final one = runtime.style('wenkai', base, text: 'B🙂');
    expect(one.fontFamily, 'WYF1-abc-b');
    expect(one.fontFamilyFallback, ['system', 'emoji']);
    expect(one.fontWeight, FontWeight.bold);
    expect(runtime.style('wenkai', base, text: '𠀀'), same(base));
    runtime.updateManifest(null);
    expect(runtime.style('wenkai', base, text: 'AB'), same(base));
  });

  testWidgets('暖缓存第一次排版就采用已注册字体，离屏段落不创建加载需求', (tester) async {
    service.warm = true;
    load(1);
    await mount(tester, ['A', 'B'], 1);
    expect(family(tester, 1), 'WYF1-abc-b');
    expect(service.owners, hasLength(1));
    scroll.jumpTo(100);
    await tester.pumpAndSettle();
    expect(builds, [0, 0, 0, 0]);
    expect(service.owners, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('同款字体另一分片到达不重建无关段落，撤回时立即回退', (tester) async {
    await mount(tester, ['A', 'B', 'A', 'B'], 3);
    load(0);
    await tester.pumpAndSettle();
    expect(builds, [1, 0, 1, 0]);
    expect(family(tester, 0), 'WYF1-abc-a');
    load(1);
    await tester.pumpAndSettle();
    expect(builds, [1, 1, 1, 0]);
    runtime.updateManifest(null);
    await tester.pumpAndSettle();
    expect(builds, [2, 2, 2, 0]);
    expect(family(tester, 0), isNull);
    expect(family(tester, 1), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.owners, isEmpty);
  });

  testWidgets('往返滑动只刷新当前需要字形的段落，返回时补齐离屏变化', (tester) async {
    await mount(tester, ['A', 'A'], 1);
    scroll.jumpTo(100);
    await tester.pumpAndSettle();
    expect(service.owners, hasLength(1));
    builds.fillRange(0, builds.length, 0);
    load(0);
    await tester.pumpAndSettle();
    expect(builds, [0, 1, 0, 0]);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(family(tester, 0), 'WYF1-abc-a');
    expect(scroll.offset, 0);
    expect(service.owners, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('字体改变换行后无需再滚动即可接入露出的段落，撤回后释放', (tester) async {
    await mount(tester, ['A', 'B'], 1, firstLoadedHeight: 50);
    load(0);
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(service.owners, hasLength(2));
    load(1);
    await tester.pumpAndSettle();
    expect(family(tester, 1), 'WYF1-abc-b');
    runtime.updateManifest(null);
    await tester.pumpAndSettle();
    expect(scroll.offset, 0);
    expect(service.owners, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('同一帧进出的段落交接不中断共用下载', (tester) async {
    await mount(tester, ['A', 'A', 'A', 'A'], 1);
    for (final offset in [100.0, 200.0, 300.0, 200.0, 100.0, 0.0]) {
      scroll.jumpTo(offset);
      await tester.pumpAndSettle();
      expect(service.owners, hasLength(1));
    }
    expect(service.gaps, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(service.gaps, 1);
  });

  testWidgets('离屏期间撤回后快速滚入，同步默认字体且不发起新需求', (tester) async {
    service.warm = true;
    load(1);
    await mount(
      tester,
      ['A', 'B', 'A', 'B'],
      1,
      physics: const _DeferWhileMoving(),
    );
    expect(family(tester, 1), 'WYF1-abc-b');
    runtime.updateManifest(null);
    final motion = scroll.animateTo(
      300,
      duration: const Duration(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(service.owners, isEmpty);
    expect(family(tester, 1), isNull);
    await tester.pumpAndSettle();
    await motion;
    expect(family(tester, 3), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('快速滚过的段落不启动新加载，减速停稳后只加载落点', (tester) async {
    await mount(
      tester,
      ['A', 'B', 'A', 'B'],
      1,
      physics: const _DeferWhileMoving(),
    );
    final motion = scroll.animateTo(
      300,
      duration: const Duration(milliseconds: 300),
      curve: Curves.linear,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(scroll.offset, closeTo(100, .01));
    expect(service.owners, isEmpty);
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.owners, isEmpty);
    await tester.pumpAndSettle();
    await motion;
    expect(scroll.offset, 300);
    expect(service.owners, hasLength(1));
    load(1);
    await tester.pumpAndSettle();
    expect(family(tester, 3), 'WYF1-abc-b');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
