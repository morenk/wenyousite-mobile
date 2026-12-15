// 手动离线回放，输入文件布局与取样步骤见 docs/architecture/mobile-font-scroll-candidate.md。
// 只读取指定的公开资源样本。计时用于同机比较，不能据此推算设备帧率。
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_cache.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_legacy_mapping.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_scope.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transport.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';

import '../test/support/deterministic_test_fonts.dart';

void main() {
  setUpAll(loadDeterministicTestFonts);
  testWidgets('公开资源离线回放：实际 FontLoader、混排和往返滚动', (tester) async {
    const source = String.fromEnvironment('FONT_SOURCE_SHA');
    const root = String.fromEnvironment('FONT_ASSET_ROOT');
    const groups = int.fromEnvironment('FONT_SCROLL_GROUPS', defaultValue: 8);
    if (root.isEmpty || source.isEmpty || groups < 1 || groups > 64) {
      throw StateError('须指定 FONT_ASSET_ROOT、FONT_SOURCE_SHA 和 1 至 64 组样本');
    }
    const outputPath = String.fromEnvironment(
      'FONT_SCROLL_OUTPUT',
      defaultValue: '.dart_tool/font-scroll',
    );
    final output = Directory(outputPath)..createSync(recursive: true);
    final cache = Directory.systemTemp.createTempSync('wenyou-font-scroll-');
    addTearDown(() => cache.delete(recursive: true));
    stdout.writeln('源码 $source，样本 ${groups * 6} 段');
    final requests = <String>[];
    final missing = <String>[];
    final fonts = ['wenkai', 'zcoolkuaile', 'longcang', 'zhuque'];
    final texts = [
      '春风吹过山海，窗外的雨停了。',
      '星光落在水面上，远处的灯还亮着。',
      '小路穿过竹林，通向安静的院子。',
      '屋里传来轻轻的笑声。',
      '我走到窗前，打开那本旧书。',
      '纸上写着一行字，日落后再见。',
    ];
    TextFontService makeService({bool diskOnly = false}) => TextFontService(
      WenyouApi(basePathOverride: 'https://offline.invalid/api/v1'),
      observePlatform: false,
      register: diskOnly ? (family, bytes) async {} : null,
      cache: TextFontCache(cache),
      fetch: (_, _, _, _) async => throw StateError('v1网络不应调用'),
      dynamicRequest: (uri, limit, mime, token, {etag}) async {
        final name = uri.pathSegments.last;
        final file = name == 'runtime-policy'
            ? 'policy.json'
            : name == 'v2'
            ? 'catalog.json'
            : name.startsWith('tfv_')
            ? '$name.json'
            : name;
        requests.add(file);
        final sample = File('$root/$file');
        if (!sample.existsSync()) {
          missing.add(file);
          throw StateError('缺少资源 $file');
        }
        final data = await sample.readAsBytes();
        if (data.length > limit) throw StateError('超限');
        return TextFontResponse(200, data);
      },
    )..dynamicEnabled = true;
    final service = makeService();
    addTearDown(service.dispose);
    final scroll = ScrollController();
    final key = GlobalKey();
    final wants = {
      for (final font in fonts) legacyTextFontVersions[font]!: texts.join(),
    };
    String span(String font, String text, bool legacy) => legacy
        ? '<span data-wenyou-font-v1="$font">$text</span>'
        : '<span data-wenyou-font-v2="${legacyTextFontVersions[font]}">$text</span>';
    // 只打开阅读组件，不直接向服务申请任何字体。第二、三屏应先于滑动完成排版。
    const order = ['longcang', 'wenkai', 'zcoolkuaile', 'zhuque'];
    await tester.binding.setSurfaceSize(const Size(390, 680));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [textFontServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: Column(
                children: [
                  for (var i = 0; i < order.length; i++)
                    SizedBox(
                      height: 680,
                      width: 390,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: WenyouMarkdown(
                          enableTextFonts: true,
                          data: span(order[i], texts[i], i.isEven),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> waitFor(int count) async {
      // 真实文件 I/O、isolate 与 FontLoader 的每次回调都要泵送假时钟。
      final timeout = Stopwatch()..start();
      while (timeout.elapsed < const Duration(seconds: 45) &&
          service.ledger.loadedCount < count) {
        const step = Duration(milliseconds: 5);
        await tester.runAsync(() => Future<void>.delayed(step));
        await tester.pump(step);
      }
      await tester.pumpAndSettle();
      expect(
        service.ledger.loadedCount,
        count,
        reason: '本地传输 $requests；缺失 $missing',
      );
    }

    await waitFor(3);
    final runtime = service.currentRuntime!;
    final screens = find.byType(TextFontScope).evaluate().toList();
    expect(screens, hasLength(4));
    expect(scroll.offset, 0);
    for (var i = 0; i < 3; i++) {
      expect(
        _families(screens[i]),
        contains(runtime.loadedFamilies(order[i]).single),
      );
    }
    expect(
      _families(screens.last).where((name) => name.startsWith('WYF')),
      isEmpty,
    );
    expect(
      requests,
      isNot(contains('${legacyTextFontVersions[order.last]}.json')),
    );
    stdout.writeln('冷启动首屏已排版，滑动前另两屏就绪，远处版本未请求，读取 ${requests.length} 次');
    final second = _families(screens[1]);
    scroll.jumpTo(680);
    await tester.pump(const Duration(milliseconds: 16));
    expect(_families(screens[1]), second);
    await waitFor(4);
    expect(
      _families(screens.last),
      contains(runtime.loadedFamilies(order.last).single),
    );
    stdout.writeln(
      '前进一屏后共读取 ${requests.length} 次，注册 ${runtime.ledger.attemptedCount} 个键，输入 ${runtime.ledger.chargedInputBytes} 字节',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(missing, isEmpty);
    expect(runtime.ledger.loadedCount, 4);
    for (final font in fonts) {
      expect(
        runtime.loadedFamilies(font),
        runtime.loadedFamilies(legacyTextFontVersions[font]!),
      );
      expect(runtime.loadedFamilies(font), hasLength(1));
    }
    final original = requests.length;
    String markdown(int group) => List.generate(6, (i) {
      final t = texts[(i + group) % 6];
      final head = span(fonts[(i + group) % 4], t, i.isEven);
      if (i == 3) {
        return head + span(fonts[(i + group + 1) % 4], '灯光落在书上。', false);
      }
      return head;
    }).join('\n\n');
    for (final (dark, scale, width) in [
      (false, 1.0, 390.0),
      (true, 1.3, 320.0),
    ]) {
      await tester.binding.setSurfaceSize(Size(width, 680));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [textFontServiceProvider.overrideWithValue(service)],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              debugShowCheckedModeBanner: false,
              home: Builder(
                builder: (ctx) => MediaQuery(
                  data: MediaQuery.of(
                    ctx,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: Scaffold(
                    body: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < groups; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: WenyouMarkdown(
                                enableTextFonts: true,
                                data: markdown(i),
                                bodyFontSize: 20,
                                bodyHeight: 1.8,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final scopes = find.byType(TextFontScope).evaluate().length;
      final max = scroll.position.maxScrollExtent;
      List<Map<String, Object>> measure(String phase) {
        final rows = <Map<String, Object>>[
          for (final element in find.byType(TextFontScope).evaluate())
            () {
              final box = element.findRenderObject()! as RenderBox;
              final pos = box.localToGlobal(Offset.zero);
              final widget = element.widget as TextFontScope;
              return <String, Object>{
                'text': widget.texts.values.join(),
                'x': pos.dx,
                'y': pos.dy,
                'h': box.size.height,
                'w': box.size.width,
                'families': _families(element),
              };
            }(),
        ];
        File(
          '${output.path}/$dark-$phase.json',
        ).writeAsStringSync(jsonEncode(rows));
        final custom = rows
            .where(
              (row) => (row['families']! as List<String>).any(
                (family) => family.startsWith('WYF'),
              ),
            )
            .length;
        expect(custom, groups * 6, reason: '暖缓存应在第一次排版就生效');
        return rows;
      }

      final initial = measure('initial');
      final times = <int>[];
      for (var pass = 0; pass < 3; pass++) {
        final clock = Stopwatch()..start();
        for (var step = 1; step <= 20; step++) {
          scroll.jumpTo(step * max / 20);
          await tester.pump(const Duration(milliseconds: 16));
        }
        for (var step = 19; step >= 0; step--) {
          scroll.jumpTo(step * max / 20);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        clock.stop();
        times.add(clock.elapsedMicroseconds);
      }
      expect(scroll.offset, 0);
      expect(measure('final'), initial, reason: '往返滚动不改变文字、位置、尺寸和家族');
      expect(scroll.position.maxScrollExtent, max);
      expect(tester.takeException(), isNull);
      expect(runtime.ledger.attemptedCount, 4);
      expect(requests.length, original);
      stdout.writeln(
        'dark=$dark scale=$scale width=$width scopes=$scopes max=$max 40pumpsUs=$times no extra requests or registration',
      );
      await tester.runAsync(() async {
        final layer =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await layer.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${output.path}/reading-${dark ? "dark" : "light"}.png',
        ).writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
      await tester.pumpWidget(const SizedBox.shrink());
    }
    scroll.dispose();
    await tester.binding.setSurfaceSize(null);
    await tester.runAsync(() async {
      requests.clear();
      // 引擎已注册，第二轮只验证新会话从磁盘恢复的内容，不重复注册同一家族。
      final warm = makeService(diskOnly: true);
      final reloaded = await warm.retain('restore', wants);
      await reloaded.demandQueue!.settle();
      expect(
        requests.where((f) => RegExp(r'^[a-f0-9]{64}\.').hasMatch(f)),
        isEmpty,
      );
      expect(reloaded.ledger.loadedCount, 4);
      stdout.writeln(
        'fresh runtime + disk cache: metadata reads=${requests.length}, loaded=${reloaded.ledger.loadedCount}',
      );
      warm.release('restore');
      warm.dispose();
    });
  });
}

List<String> _families(Element element) {
  final families = <String>{};
  void resolve(InlineSpan span) {
    if (span.style?.fontFamily case final String family) families.add(family);
    if (span is TextSpan) {
      for (final child in span.children ?? <InlineSpan>[]) {
        resolve(child);
      }
    }
  }

  void visit(RenderObject box) {
    if (box is RenderParagraph) resolve(box.text);
    box.visitChildren(visit);
  }

  visit(element.findRenderObject()!);
  return families.toList();
}
