import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_retry_ledger.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_service.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transport.dart';
import 'dynamic_font_fixture.dart';
import 'font_test_fixture.dart';

void main() {
  late Directory directory;
  late TextFontService service;
  late FontTestFixture legacy;
  late DynamicFontFixture first, second;
  late Duration now;
  late int active, peak, catalogAttempts, registrations, legacyRequests;
  late bool damageCatalog, holdFont, holdDescriptor;
  late int secondDescriptorStatus, secondDescriptorAttempts, firstManifests;
  late List<DynamicFontFixture> fonts;
  late Set<String> withdrawnIds;
  late List<Duration> starts;
  late Completer<void> fontStarted, releaseFont;
  late Completer<void> descriptorStarted, releaseDescriptor, secondRegistered;
  late CancelToken? fontCancel;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'wenyou-font-service-v2-',
    );
    legacy = FontTestFixture(jsonNotice: true);
    first = DynamicFontFixture();
    second = DynamicFontFixture(identity: 2, fontBytes: [8, 9]);
    now = Duration.zero;
    active = 0;
    peak = 0;
    catalogAttempts = 0;
    registrations = 0;
    legacyRequests = 0;
    damageCatalog = false;
    holdFont = false;
    holdDescriptor = false;
    secondDescriptorStatus = 200;
    secondDescriptorAttempts = 0;
    firstManifests = 0;
    fonts = [first, second];
    withdrawnIds = {};
    starts = [];
    fontStarted = Completer();
    releaseFont = Completer();
    descriptorStarted = Completer();
    releaseDescriptor = Completer();
    secondRegistered = Completer();
    fontCancel = null;
    Future<T> track<T>(Future<T> Function() action) async {
      active++;
      if (active > peak) peak = active;
      try {
        return await action();
      } finally {
        active--;
      }
    }

    service = TextFontService(
      WenyouApi(dio: Dio(BaseOptions(baseUrl: 'https://api.example'))),
      observePlatform: false,
      cache: MemoryFontCache(directory),
      elapsed: () => now,
      retries: TextFontRetryLedger(random: () => 1),
      register: (family, _) async {
        registrations++;
        if (family == second.family && !secondRegistered.isCompleted) {
          secondRegistered.complete();
        }
      },
      fetch: (uri, limit, mime, cancel) => track(() async {
        legacyRequests++;
        await Future<void>.delayed(const Duration(milliseconds: 1));
        if (uri.path == '/api/v1/meta/text-fonts') {
          return legacy.envelope(legacy.catalog());
        }
        if (uri.path.endsWith('/runtime-policy')) {
          return legacy.envelope(legacy.policy());
        }
        final hash = uri.pathSegments.last.split('.').first;
        return legacy.data[hash]!;
      }),
      dynamicRequest: (uri, limit, mime, cancel, {etag}) => track(() async {
        starts.add(now);
        if (uri.path.endsWith('/runtime-policy')) {
          return TextFontResponse(200, first.envelope(first.policy));
        }
        if (uri.path == '/api/v1/meta/text-fonts/v2') {
          catalogAttempts++;
          if (damageCatalog) throw const FormatException('错误MIME或超限');
          return TextFontResponse(
            200,
            first.envelope(
              first.page(items: [for (final font in fonts) font.entry]),
            ),
            etag: '"v1"',
          );
        }
        for (final font in fonts) {
          if (uri.path.endsWith('/versions/${font.id}')) {
            if (font == second) {
              secondDescriptorAttempts++;
              if (secondDescriptorStatus != 200) {
                return TextFontResponse(secondDescriptorStatus, Uint8List(0));
              }
            }
            if (withdrawnIds.contains(font.id)) {
              return TextFontResponse(
                200,
                font.envelope(font.descriptor(withdrawn: true)),
              );
            }
            if (font == first && holdDescriptor) {
              if (!descriptorStarted.isCompleted) descriptorStarted.complete();
              await releaseDescriptor.future;
            }
            return TextFontResponse(200, font.envelope(font.descriptor()));
          }
          if (font.data[uri.path] case final bytes?) {
            if (font == first &&
                uri.path.endsWith('${font.manifestAsset['sha256']}.json')) {
              firstManifests++;
            }
            if (uri.path.endsWith('.ttf') && holdFont) {
              fontCancel = cancel;
              if (!fontStarted.isCompleted) fontStarted.complete();
              await releaseFont.future;
            }
            await Future<void>.delayed(const Duration(milliseconds: 2));
            return TextFontResponse(200, bytes);
          }
        }
        return TextFontResponse(404, Uint8List(0));
      }),
    )..dynamicEnabled = true;
  });
  tearDown(() async {
    if (!releaseFont.isCompleted) releaseFont.complete();
    if (!releaseDescriptor.isCompleted) releaseDescriptor.complete();
    service.dispose();
    await directory.delete(recursive: true);
  });

  test('首屏只有普通文字时下一段也能提前就绪，进入屏幕后不重查、不重复注册', () async {
    final runtime = await service.retain('next', {second.id: 'A'}, ahead: true);
    await secondRegistered.future.timeout(const Duration(seconds: 5));
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(second.id), [second.family]);
    final requests = runtime.demandQueue!.requests;
    await service.retain('next', {second.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(runtime.demandQueue!.requests, requests);
    expect(secondDescriptorAttempts, 1);
    expect(legacyRequests, 0);
    expect(registrations, 1);
    expect(peak, 1);
  });

  test('当前阅读的下载优先于附近字体的描述符，完成后自动准备下一段', () async {
    holdFont = true;
    final visible = service.retain('now', {first.id: 'A'});
    final next = service.retain('next', {second.id: 'A'}, ahead: true);
    final runtime = await visible;
    await next;
    await fontStarted.future.timeout(const Duration(seconds: 5));
    expect(secondDescriptorAttempts, 0);
    expect(fontCancel!.isCancelled, isFalse);
    releaseFont.complete();
    await secondRegistered.future.timeout(const Duration(seconds: 5));
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(runtime.loadedFamilies(second.id), [second.family]);
    expect(peak, 1);
  });

  test('离读者最近的字体先完成注册，下一款的慢描述符不拖住它', () async {
    holdDescriptor = true;
    final near = service.retain('near', {second.id: 'A'}, ahead: true);
    final far = service.retain('far', {first.id: 'A'}, ahead: true);
    final runtime = await near;
    await far;
    await descriptorStarted.future.timeout(const Duration(seconds: 5));
    expect(runtime.loadedFamilies(second.id), [second.family]);
    expect(runtime.loadedFamilies(first.id), isEmpty);
    releaseDescriptor.complete();
    await service.retain('far', {first.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(registrations, 2);
    expect(peak, 1);
  });

  test('冷启动同屏多款字体按正文顺序生效，后面的慢版本不挡住已就绪的首段', () async {
    holdDescriptor = true;
    final loading = service.retain('now', {second.id: 'A', first.id: 'A'});
    await descriptorStarted.future.timeout(const Duration(seconds: 5));
    final partial = service.currentRuntime!;
    expect(partial.loadedFamilies(second.id), [second.family]);
    expect(partial.loadedFamilies(first.id), isEmpty);
    releaseDescriptor.complete();
    final runtime = await loading;
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(registrations, 2);
    expect(peak, 1);
  });

  test('同屏 32 款杂排先显示首批，窗口恢复后补全，反复阅读不重下且可逐款撤回', () async {
    for (var i = 3; i <= 32; i++) {
      fonts.add(DynamicFontFixture(identity: i, fontBytes: [i, 7, 1]));
    }
    final runtime = await service.retain('page', {
      for (final font in fonts) font.id: 'A',
    });
    final queue = runtime.demandQueue!;
    await queue.settle();
    // 策略与目录、共享声明、每款描述符和清单及分片都占同一窗口。
    expect(starts, hasLength(64));
    expect(registrations, 20);
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(runtime.loadedFamilies(fonts.last.id), isEmpty);
    now = const Duration(seconds: 59);
    await service.load();
    await queue.settle();
    expect(starts, hasLength(64));
    now = const Duration(seconds: 60);
    await service.load();
    await queue.settle();
    expect(starts, hasLength(99));
    expect(registrations, 32);
    for (final font in fonts) {
      expect(runtime.loadedFamilies(font.id), [font.family]);
    }
    for (var pass = 0; pass < 40; pass++) {
      await service.retain('page', {
        for (final font in pass.isEven ? fonts : fonts.reversed) font.id: 'AA',
      });
    }
    await queue.settle();
    expect(starts, hasLength(99));
    withdrawnIds.addAll(fonts.take(16).map((font) => font.id));
    now = const Duration(minutes: 5);
    await service.load();
    await queue.settle();
    for (final font in fonts) {
      expect(
        runtime.loadedFamilies(font.id),
        withdrawnIds.contains(font.id) ? isEmpty : [font.family],
      );
    }
    expect(peak, 1);
    expect(registrations, 32);
    expect(runtime.ledger.attemptedCount, 32);
    service.release('page');
    expect(queue.pendingCount, 0);
  });

  test('提前准备的段落已进入屏幕，继续原下载且不重新申请网络额度', () async {
    holdFont = true;
    final runtime = await service.retain('next', {second.id: 'A'}, ahead: true);
    await fontStarted.future.timeout(const Duration(seconds: 5));
    final requests = runtime.demandQueue!.requests;
    await service.retain('next', {second.id: 'A'});
    expect(fontCancel!.isCancelled, isFalse);
    releaseFont.complete();
    await secondRegistered.future.timeout(const Duration(seconds: 5));
    await runtime.demandQueue!.settle();
    expect(runtime.demandQueue!.requests, requests);
    expect(secondDescriptorAttempts, 1);
    expect(registrations, 1);
  });

  for (final picker in [true, false]) {
    test('${picker ? "打开字体选择器" : "粘贴版本核对"}优先于预备下载，结束后自动恢复', () async {
      holdFont = true;
      final runtime = await service.retain('near', {
        second.id: 'A',
      }, ahead: true);
      await fontStarted.future.timeout(const Duration(seconds: 5));
      final action = picker
          ? service.openPicker().then((_) {})
          : service.checkPasteVersions({first.id});
      expect(fontCancel!.isCancelled, isTrue);
      holdFont = false;
      releaseFont.complete();
      await action;
      if (picker) {
        await runtime.demandQueue!.settle();
        expect(registrations, 0);
        service.closePicker();
      } else {
        expect(service.canPasteFont(first.id), isTrue);
      }
      await secondRegistered.future.timeout(const Duration(seconds: 5));
      await runtime.demandQueue!.settle();
      expect(registrations, 1);
      expect(peak, 1);
    });
  }

  test('另一版本刷新后，先前离开的字体重新进入时仍按自己的期限重验', () async {
    final runtime = await service.retain('now', {second.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(second.id), [second.family]);
    service.release('now');
    now = const Duration(minutes: 4);
    await service.retain('other', {first.id: 'A'});
    await runtime.demandQueue!.settle();
    await service.openPicker();
    service.closePicker();
    now = const Duration(minutes: 6);
    withdrawnIds.add(second.id);
    await service.retain('again', {second.id: 'A'});
    expect(secondDescriptorAttempts, 2);
    expect(runtime.loadedFamilies(second.id), isEmpty);
    expect(peak, 1);
  });

  test('持续出现新版本不会推迟现有正文的五分钟重验', () async {
    final runtime = await service.retain('reading', {second.id: 'A'});
    await runtime.demandQueue!.settle();
    now = const Duration(minutes: 4);
    await service.retain('other', {first.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(secondDescriptorAttempts, 1);
    now = const Duration(minutes: 5);
    withdrawnIds.add(second.id);
    await service.load();
    expect(secondDescriptorAttempts, 2);
    expect(runtime.loadedFamilies(second.id), isEmpty);
    expect(runtime.loadedFamilies(first.id), [first.family]);
  });

  test('预备字形尚未进入阅读区时发生撤回，前台重验后不得再次显示', () async {
    final runtime = await service.retain('near', {second.id: 'A'}, ahead: true);
    await secondRegistered.future.timeout(const Duration(seconds: 5));
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(second.id), [second.family]);
    withdrawnIds.add(second.id);
    await service.openPicker();
    service.closePicker();
    expect(secondDescriptorAttempts, 2);
    expect(runtime.loadedFamilies(second.id), isEmpty);
    await service.retain('near', {second.id: 'A'});
    expect(runtime.loadedFamilies(second.id), isEmpty);
    expect(runtime.ledger.attemptedCount, 1);
  });

  test('跳过尚在查描述符的预备段落，迟到响应不再拉取清单', () async {
    holdDescriptor = true;
    final runtime = await service.retain('near', {first.id: 'A'}, ahead: true);
    await descriptorStarted.future.timeout(const Duration(seconds: 5));
    service.release('near');
    final landed = service.retain('landed', {second.id: 'A'});
    releaseDescriptor.complete();
    await landed;
    await secondRegistered.future.timeout(const Duration(seconds: 5));
    await runtime.demandQueue!.settle();
    expect(firstManifests, 0);
    expect(runtime.loadedFamilies(first.id), isEmpty);
    expect(registrations, 1);
    expect(peak, 1);
  });

  for (final sameOwner in [true, false]) {
    test('元数据在途新增字体需求自动尾随加载，不等五分钟 sameOwner=$sameOwner', () async {
      holdDescriptor = true;
      final owner = Object();
      final nextOwner = sameOwner ? owner : Object();
      final firstLoad = service.retain(owner, {first.id: 'A'});
      await descriptorStarted.future.timeout(const Duration(seconds: 2));
      final secondLoad = service.retain(nextOwner, {second.id: 'A'});
      releaseDescriptor.complete();
      final runtime = await firstLoad;
      await secondLoad;
      // 不调用 load/wake、不推进五分钟时钟，必须自动消费迟到的正文需求。
      await secondRegistered.future.timeout(const Duration(seconds: 2));
      await runtime.demandQueue!.settle();
      expect(runtime.loadedFamilies(second.id), [second.family]);
      expect(now, Duration.zero);
      expect(peak, 1);
      expect(catalogAttempts, 1, reason: '尾随刷新复用仍新鲜的目录');
      expect(runtime.ledger.attemptedCount, sameOwner ? 1 : 2);
      expect(
        firstManifests,
        sameOwner ? 0 : 1,
        reason: '描述符返回时正文已离屏，不再发起旧清单请求',
      );
      expect(
        service.window.availableAt(service.window.maximumBytes, now),
        const Duration(seconds: 60),
        reason: '尾随加载不重置已占用的下载窗口',
      );
      service.release(owner);
      service.release(nextOwner);
    });
  }

  test('迟到字体需求随页面销毁释放，不进行尾随下载', () async {
    holdDescriptor = true;
    final owner = Object();
    final firstLoad = service.retain(owner, {first.id: 'A'});
    await descriptorStarted.future.timeout(const Duration(seconds: 2));
    final secondLoad = service.retain(owner, {second.id: 'A'});
    service.release(owner);
    releaseDescriptor.complete();
    final runtime = await firstLoad;
    await secondLoad;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    await runtime.demandQueue!.settle();
    expect(registrations, 0);
    expect(secondRegistered.isCompleted, isFalse);
    expect(firstManifests, 0);
    expect(runtime.demandQueue!.pendingCount, 0);
  });

  test('同一字体只增长正文时复用元数据，不等待或打断正在下载的字库', () async {
    holdFont = true;
    final owner = Object();
    final runtime = await service.retain(owner, {first.id: 'A'});
    await fontStarted.future.timeout(const Duration(seconds: 2));
    await service
        .retain(owner, {first.id: 'AA'})
        .timeout(const Duration(milliseconds: 200));
    expect(fontCancel!.isCancelled, isFalse);
    expect(active, 1);
    expect(catalogAttempts, 1);
    releaseFont.complete();
    await runtime.demandQueue!.settle();
    expect(registrations, 1);
    service.release(owner);
  });

  test('性能回归：新片段复用已加载字体，不等待另一字体下载', () async {
    final owner = Object();
    final runtime = await service.retain(owner, {first.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(first.id), [first.family]);
    holdFont = true;
    await service.retain(Object(), {second.id: 'A'});
    await fontStarted.future.timeout(const Duration(seconds: 2));
    final nextOwner = Object();
    final reused = await service
        .retain(nextOwner, {first.id: 'A'})
        .timeout(const Duration(milliseconds: 200));
    expect(reused.loadedFamilies(first.id), [first.family]);
    expect(fontCancel!.isCancelled, isFalse);
    releaseFont.complete();
    await runtime.demandQueue!.settle();
    expect(registrations, 2);
    expect(peak, 1);
  });

  test('迟到需求期间离线不循环请求，恢复在线后继续加载', () async {
    holdDescriptor = true;
    final owner = Object();
    final firstLoad = service.retain(owner, {first.id: 'A'});
    await descriptorStarted.future.timeout(const Duration(seconds: 2));
    final secondLoad = service.retain(owner, {second.id: 'A'});
    service.setOnline(false);
    releaseDescriptor.complete();
    final runtime = await firstLoad;
    await secondLoad;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(secondDescriptorAttempts, 0);
    expect(registrations, 0);
    service.setOnline(true);
    await secondRegistered.future.timeout(const Duration(seconds: 2));
    await runtime.demandQueue!.settle();
    expect(runtime.loadedFamilies(second.id), [second.family]);
    expect(peak, 1);
    service.release(owner);
  });

  for (final withdrawn in [false, true]) {
    test('迟到版本不存在或已撤回不循环请求/不注册 withdrawn=$withdrawn', () async {
      holdDescriptor = true;
      if (withdrawn) withdrawnIds.add(second.id);
      secondDescriptorStatus = withdrawn ? 200 : 404;
      final owner = Object();
      final firstLoad = service.retain(owner, {first.id: 'A'});
      await descriptorStarted.future.timeout(const Duration(seconds: 2));
      final secondLoad = service.retain(owner, {second.id: 'A'});
      releaseDescriptor.complete();
      final runtime = await firstLoad;
      await secondLoad;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(secondDescriptorAttempts, 1);
      expect(runtime.loadedFamilies(second.id), isEmpty);
      expect(
        runtime.fontUnavailable?.call(second.id),
        isTrue,
        reason: '不存在或撤回必须结束作者进度，不应永久准备',
      );
      expect(registrations, 0);
      service.release(owner);
    });
  }

  test('元数据损坏后退避，同一会话恢复；仍可按版本加载正文', () async {
    damageCatalog = true;
    final owner = Object();
    final runtime = await service.retain(owner, {first.id: 'A'});
    await runtime.demandQueue?.settle();
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(catalogAttempts, 1);
    damageCatalog = false;
    await service.openPicker();
    expect(catalogAttempts, 1, reason: '退避尚未到期');
    now = const Duration(seconds: 2);
    await service.openPicker();
    expect(catalogAttempts, 2);
    expect(service.dynamicRuntime!.catalog.entries, hasLength(2));
    expect(peak, 1);
    service.closePicker();
    service.release(owner);
  });

  test('动态正文与选择器无需请求旧目录和全量manifest', () async {
    final runtime = await service.openPicker();
    expect(legacyRequests, 0);
    expect(registrations, 0);
    final owner = Object();
    await service.retain(owner, {first.id: 'A'});
    await runtime.demandQueue!.settle();
    expect(legacyRequests, 0);
    expect(runtime.loadedFamilies(first.id), [first.family]);
    service.release(owner);
    service.closePicker();
  });

  test('多个样张与正文共用并发1，样张等待持续下载且不取消正文', () async {
    holdFont = true;
    final owner = Object();
    final runtime = await service.retain(owner, {first.id: 'A'});
    await fontStarted.future.timeout(const Duration(seconds: 5));
    final a = standardSerializers.deserializeWith(
      FontCatalogEntryDto.serializer,
      first.entry,
    )!;
    final b = standardSerializers.deserializeWith(
      FontCatalogEntryDto.serializer,
      second.entry,
    )!;
    final pending = [service.specimen(a), service.specimen(b)];
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(fontCancel!.isCancelled, isFalse);
    expect(active, 1);
    expect(peak, 1);
    releaseFont.complete();
    final images = await Future.wait(
      pending,
    ).timeout(const Duration(seconds: 5));
    await runtime.demandQueue?.settle();
    expect(images.every((image) => image != null), isTrue);
    expect(registrations, 1);
    expect(runtime.loadedFamilies(first.id), [first.family]);
    expect(peak, 1);
    service.release(owner);
  });
}
