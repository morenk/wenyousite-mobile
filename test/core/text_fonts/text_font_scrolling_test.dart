import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_cache.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_demand_queue.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_download_window.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_native_ledger.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_native_snapshot.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transfer_failure.dart';

import 'font_test_fixture.dart';

class _CountingAsset extends TextFontAsset {
  _CountingAsset(TextFontAsset source)
    : super(path: source.path, hash: source.hash, bytes: source.bytes);

  int verifications = 0;
  @override
  bool verifies(Uint8List value) {
    verifications++;
    return super.verifies(value);
  }
}

class _CountingSnapshot extends TextFontNativeSnapshot {
  _CountingSnapshot() : super.dynamic(TextFontNativeLedger());

  int checks = 0;
  @override
  bool canAttempt(TextFontShard shard) {
    checks++;
    return super.canAttempt(shard);
  }
}

class _CountingCache extends MemoryFontCache {
  final reads = <String, int>{};
  @override
  Future<Uint8List?> read(TextFontAsset asset) {
    reads.update(asset.hash, (n) => n + 1, ifAbsent: () => 1);
    return super.read(asset);
  }
}

TextFontDemandQueue _queue(
  TextFontManifest manifest, {
  TextFontCache? cache,
  TextFontNativeSnapshot? snapshot,
  Future<Uint8List> Function(TextFontAsset)? download,
  Future<void> Function(String, Uint8List)? register,
  void Function(TextFontAsset)? cancel,
}) {
  final queue = TextFontDemandQueue(
    cache: cache ?? MemoryFontCache(),
    snapshot: snapshot ?? _CountingSnapshot(),
    download: download ?? (_) async => throw StateError('不应访问网络'),
    register: register ?? (_, _) async {},
    cancelDownload: cancel,
    window: TextFontDownloadWindow(
      period: const Duration(seconds: 60),
      maximumBytes: 24 * 1024 * 1024,
      maximumRequests: 64,
    ),
  )..updateSource(manifest, downloadable: true);
  addTearDown(queue.dispose);
  return queue;
}

void main() {
  for (final leaving in [true, false]) {
    test('预备工作等待暂时受阻的正文恢复或离开，不会在队列短暂无事时抢先 leaving=$leaving', () async {
      final font = FontTestFixture();
      final queue = _queue(
        font.manifest,
        download: (asset) async => font.data[asset.hash]!,
      )..setOnline(false);
      queue.setDemand('now', {'wenkai': 'A'});
      var ready = false;
      final idle = queue.waitForReading().then((_) => ready = true);
      await queue.settle();
      await Future<void>.delayed(Duration.zero);
      expect(ready, isFalse);
      if (leaving) {
        queue.release('now');
      } else {
        queue.setOnline(true);
      }
      await idle.timeout(const Duration(seconds: 2));
      expect(ready, isTrue);
      expect(queue.snapshot.loadedCount, leaving ? 0 : 1);
    });
  }

  test('前台和预备段落同时等待时，先应用当前正文，再应用前方段落', () async {
    final font = FontTestFixture();
    final registered = <String>[];
    final queue =
        _queue(
            font.manifest,
            download: (asset) async => font.data[asset.hash]!,
            register: (family, _) async => registered.add(family),
          )
          ..setForeground(false)
          ..setDemand('next', {'wenkai': 'B'}, ahead: true)
          ..setDemand('now', {'wenkai': 'A'})
          ..setForeground(true);
    await queue.settle();
    expect(registered, ['WYF1-abc-a', 'WYF1-abc-b']);
    expect(queue.requests, 3, reason: '共用声明只传输一次');
  });

  test('预备请求不能挡住突然出现的前台文字，取消不产生失败退避', () async {
    final font = FontTestFixture();
    final started = Completer<void>(), cancelled = Completer<void>();
    final registered = <String>[], cancellations = <String>[];
    final queue = _queue(
      font.manifest,
      download: (asset) async {
        if (asset.hash == font.b.hash && !started.isCompleted) {
          started.complete();
          await cancelled.future;
          throw const TextFontTransferFailure(
            TextFontTransferFailureKind.cancelled,
          );
        }
        return font.data[asset.hash]!;
      },
      cancel: (asset) {
        cancellations.add(asset.hash);
        if (!cancelled.isCompleted) cancelled.complete();
      },
      register: (family, _) async => registered.add(family),
    )..setDemand('near', {'wenkai': 'B'}, ahead: true);
    await started.future;
    queue.setDemand('editor', {'wenkai': 'A'});
    expect(cancellations, [font.b.hash]);
    await queue.settle();
    expect(registered, ['WYF1-abc-a', 'WYF1-abc-b']);
    expect(queue.retries.availableAt(font.b.hash), Duration.zero);
    expect(queue.requests, 4, reason: '已取消的传输仍占真实请求额度');
  });

  test('提前请求份额不足时保留系统回退，正式进入阅读区可立即使用前台份额', () async {
    final font = FontTestFixture();
    final queue = _queue(
      font.manifest,
      download: (asset) async => font.data[asset.hash]!,
    );
    queue.window.tighten(requests: 3, bytes: 1024);
    queue.setDemand('same', {'wenkai': 'A'}, ahead: true);
    await queue.settle();
    expect(queue.requests, 0);
    expect(queue.snapshot.attemptedCount, 0);
    queue.setDemand('same', {'wenkai': 'A'});
    await queue.settle();
    expect(queue.requests, 2);
    expect(queue.snapshot.loadedCount, 1);
    expect(queue.pendingCount, 0);
  });

  test('仅有固定清单的兼容引擎不下载和注册提前需求', () async {
    final font = FontTestFixture();
    final fixed = TextFontNativeSnapshot(
      manifest: font.manifest,
      assetCount: 2,
      totalBytes: 6,
    );
    final queue = _queue(
      font.manifest,
      snapshot: fixed,
      download: (asset) async => font.data[asset.hash]!,
    )..setDemand('body', {'wenkai': 'AB'}, ahead: true);
    await queue.settle();
    expect(queue.requests, 0);
    expect(queue.pendingCount, 0);
    queue.setDemand('body', {'wenkai': 'AB'});
    await queue.settle();
    expect(queue.snapshot.loadedCount, 2);
  });

  test('多个段落共用分片，进出屏幕不反复核算已有需求', () {
    final font = FontTestFixture();
    final snapshot = _CountingSnapshot();
    final queue = _queue(font.manifest, snapshot: snapshot)
      ..setForeground(false)
      ..setDemand('keep', {'wenkai': 'A'});
    final initial = snapshot.checks;
    for (var i = 0; i < 80; i++) {
      queue.setDemand(i, {'wenkai': 'A$i'});
      queue.release(i);
      queue.release(i);
    }
    expect(queue.pendingCount, 2, reason: '只剩共用的声明与 A 分片');
    expect(snapshot.checks, initial, reason: '共享分片没有从零变为有需求');
    queue.release('keep');
    expect(queue.pendingCount, 0);
  });

  for (final hit in [true, false]) {
    test('同一轮缓存探测和注册共用一次读取 hit=$hit', () async {
      final font = FontTestFixture();
      final cache = _CountingCache();
      if (hit) cache.values.addAll(font.data);
      final registered = <String>[];
      final queue = _queue(
        font.manifest,
        cache: cache,
        download: (asset) async => font.data[asset.hash]!,
        register: (family, _) async => registered.add(family),
      )..setDemand('editor', {'wenkai': 'AB'});
      await queue.settle();
      expect(registered, ['WYF1-abc-a', 'WYF1-abc-b']);
      expect(queue.requests, hit ? 0 : 3);
      expect(cache.reads, {
        font.notice.hash: 1,
        font.a.hash: 1,
        font.b.hash: 1,
      });
    });
  }

  test('下载分片只校验一次，之后每次从磁盘恢复都重新校验', () async {
    final font = FontTestFixture();
    final asset = _CountingAsset(font.a);
    final source = TextFontManifest.combined({
      'wenkai': TextFontFamily.dynamic(
        id: 'wenkai',
        name: '文楷',
        language: TextFontLanguage.zh,
        ready: true,
        notices: [font.notice],
        shards: [
          TextFontShard.validated(
            id: 'a',
            family: 'WYF1-abc-a',
            asset: asset,
            ranges: [(65, 65)],
          ),
        ],
      ),
    });
    final directory = await Directory.systemTemp.createTemp('font-verify-');
    addTearDown(() => directory.delete(recursive: true));
    final cache = TextFontCache(directory);
    final queue = _queue(
      source,
      cache: cache,
      download: (asset) async => font.data[asset.hash]!,
    )..setDemand('body', {'wenkai': 'A'});
    await queue.settle();
    expect(queue.snapshot.loadedCount, 1);
    expect(asset.verifications, 1);
    expect(await cache.read(asset), font.data[asset.hash]);
    expect(asset.verifications, 2);
    final file = File('${directory.path}/${asset.hash}');
    await file.writeAsBytes(Uint8List(asset.bytes));
    expect(await cache.read(asset), isNull);
    expect(asset.verifications, 3);
    expect(await file.exists(), isFalse);
  });

  test('磁盘无法写入且下载的分片同长但损坏，不能注册也不能记为有效字节', () async {
    final font = FontTestFixture();
    final queue = _queue(
      font.manifest,
      cache: MemoryFontCache()..broken = true,
      download: (asset) async => asset.hash == font.a.hash
          ? Uint8List(asset.bytes)
          : font.data[asset.hash]!,
    )..setDemand('body', {'wenkai': 'A'});
    await queue.settle();
    expect(queue.snapshot.attemptedCount, 0);
    expect(queue.verifiedDownloadBytes, font.notice.bytes);
    expect(queue.retries.isTerminal(font.a.hash), isTrue);
  });

  test('同一 SHA 在下载途中换成另一家族，只注册仍可见的字形', () async {
    final font = FontTestFixture(alias: true);
    final started = Completer<void>(), response = Completer<void>();
    final registered = <String>[];
    final queue = _queue(
      font.manifest,
      download: (asset) async {
        if (asset.hash == font.a.hash) {
          started.complete();
          await response.future;
        }
        return font.data[asset.hash]!;
      },
      register: (family, _) async => registered.add(family),
    )..setDemand('body', {'wenkai': 'A'});
    await started.future;
    queue.setDemand('body', {'wenkai': 'B'});
    response.complete();
    await queue.settle();
    expect(registered, ['WYF1-abc-b']);
    expect(queue.snapshot.attemptedCount, 1);
    expect(queue.requests, 2);
  });

  test('同一 SHA 首个家族正在注册时离开，跳过尚未送入引擎的第二个家族', () async {
    final font = FontTestFixture(alias: true);
    final started = Completer<void>(), finish = Completer<void>();
    final registered = <String>[];
    final queue = _queue(
      font.manifest,
      download: (asset) async => font.data[asset.hash]!,
      register: (family, _) async {
        registered.add(family);
        if (!started.isCompleted) started.complete();
        await finish.future;
      },
    )..setDemand('body', {'wenkai': 'AB'});
    await started.future;
    queue.release('body');
    finish.complete();
    await queue.settle();
    expect(registered, ['WYF1-abc-a']);
    expect(queue.snapshot.attemptedCount, 1);
    expect(queue.pendingCount, 0);
  });

  test('离开正文时保留其他订阅者的下载，最后一项移除才取消', () async {
    final font = FontTestFixture();
    final started = Completer<void>(), response = Completer<void>();
    final cancelled = <String>[];
    final queue = _queue(
      font.manifest,
      cancel: (asset) => cancelled.add(asset.hash),
      download: (asset) async {
        if (asset.hash == font.a.hash) {
          started.complete();
          await response.future;
        }
        return font.data[asset.hash]!;
      },
    )..setDemand(1, {'wenkai': 'A'});
    await started.future;
    queue.setDemand(2, {'wenkai': 'A'});
    queue.release(1);
    expect(cancelled, isEmpty);
    queue.release(2);
    queue.release(2);
    response.complete();
    await queue.settle();
    expect(cancelled, [font.a.hash]);
    expect(queue.snapshot.attemptedCount, 0);
  });

  test('固定文楷清单往返滚动，需求保持有界且不触碰网络', () {
    final manifest = TextFontManifest(
      File('contracts/thread-font-manifest-v1.json').readAsBytesSync(),
    );
    final family = manifest.fonts['wenkai']!;
    final paragraphs = List.generate(
      24,
      (row) => String.fromCharCodes(
        List.generate(32, (col) => 0x4e00 + row * 32 + col),
      ),
    );
    final snapshot = _CountingSnapshot();
    final queue = _queue(manifest, snapshot: snapshot)..setForeground(false);
    final samples = <int>[];
    const visible = 8;
    for (var pass = 0; pass < 4; pass++) {
      for (var i = 0; i < visible; i++) {
        queue.setDemand(i, {'wenkai': paragraphs[i]});
      }
      final clock = Stopwatch()..start();
      for (var i = visible; i < paragraphs.length; i++) {
        queue.setDemand(i, {'wenkai': paragraphs[i]});
        queue.release(i - visible);
      }
      for (var i = paragraphs.length - visible - 1; i >= 0; i--) {
        queue.setDemand(i, {'wenkai': paragraphs[i]});
        queue.release(i + visible);
      }
      clock.stop();
      samples.add(clock.elapsedMicroseconds);
      final runes = paragraphs.take(visible).join().runes.toSet();
      final expected = {
        for (final shard in family.shards)
          if (runes.any(shard.contains)) shard.asset.hash,
        for (final notice in family.notices) notice.hash,
      };
      expect(queue.pendingCount, expected.length);
      for (var i = 0; i < visible; i++) {
        queue.release(i);
      }
      expect(queue.pendingCount, 0);
    }
    expect(queue.requests, 0);
    final checks = snapshot.checks;
    stdout.writeln('wenkai scroll (32 swaps, μs): $samples, checks: $checks');
  });
}
