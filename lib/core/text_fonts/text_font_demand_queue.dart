import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_cache.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_demand_index.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_download_window.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_native_snapshot.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_progress.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_retry_ledger.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transfer_failure.dart';

/// 只消费已验证的资源描述，不读取尚未发布的策略字段。
/// 订阅者描述当前有效需求；整个进程共用此队列、窗口和注册快照。
class TextFontDemandQueue extends ChangeNotifier {
  TextFontDemandQueue({
    required this.cache,
    required this.download,
    required this.register,
    required this.snapshot,
    required this.window,
    this.cancelDownload,
    TextFontRetryLedger? retries,
    Duration Function()? elapsed,
  }) : retries = retries ?? TextFontRetryLedger(),
       _elapsed = elapsed ?? (Stopwatch()..start()).elapsedDuration;

  final TextFontCache cache;
  final Future<Uint8List> Function(TextFontAsset) download;
  final Future<void> Function(String, Uint8List) register;
  final void Function(TextFontAsset)? cancelDownload;
  final TextFontNativeSnapshot snapshot;
  final TextFontDownloadWindow window;
  final TextFontRetryLedger retries;
  final progress = TextFontProgressLedger();
  final Duration Function() _elapsed;
  final _demands = TextFontDemandIndex();
  final _pending = <String, _FontWork>{};
  final _notices = <String>{};
  final _registering = <String>{};
  TextFontManifest? _manifest;
  bool _onlineSource = false;
  bool _foreground = true;
  bool _online = true;
  bool _disposed = false;
  bool _dirty = false;
  bool _metadataPaused = false;
  bool _immediateOnly = false;
  bool _readAheadEnabled = true;
  int _sourceEpoch = 0;
  Future<void>? _draining;
  Completer<void>? _reading;
  Timer? _timer;
  TextFontAsset? _activeDownload;
  int requests = 0;
  int attemptedDownloadBytes = 0;
  int verifiedDownloadBytes = 0;

  int get pendingCount => _pending.length;
  bool get hasImmediate => _pending.values.any(
    (work) =>
        !work.ahead &&
        !retries.isTerminal(work.asset.hash) &&
        !work.notices.any(retries.isTerminal),
  );

  void _cancelActive() {
    final active = _activeDownload;
    _activeDownload = null;
    if (active != null) cancelDownload?.call(active);
  }

  void yieldReadAhead() {
    final active = _activeDownload;
    if (active != null && _pending[active.hash]?.ahead == true) {
      _cancelActive();
    }
  }

  /// 选择、粘贴等主动操作会暂时占用唯一传输通道。保留附近文字的订阅，
  /// 只撤销低优先级工作，恢复时按最新段落重新计算。
  void setReadAheadEnabled(bool enabled) {
    if (_disposed || _readAheadEnabled == enabled) return;
    _readAheadEnabled = enabled;
    _reconcile();
    wake();
  }

  bool get hasTimer => _timer?.isActive ?? false;
  List<TextFontShard>? shardsFor(Object owner, String id) =>
      _demands.forOwner(owner, id);

  void reportReceived(String path, int bytes) {
    final asset = _activeDownload;
    if (asset != null &&
        (path == asset.path || path.endsWith('/${asset.path}'))) {
      progress.received(asset, bytes);
    }
  }

  TextFontLoadProgress progressFor(
    String id,
    String text,
    Set<String> tracked,
  ) {
    final font = _manifest?.fonts[id];
    if (font == null) {
      return const TextFontLoadProgress(phase: TextFontProgressPhase.preparing);
    }
    final needed = _demands.forProgress(font, id, text);
    if (!font.ready ||
        font.notices.any(
          (n) => retries.isTerminal(n.hash) || n.bytes > window.maximumBytes,
        ) ||
        needed.any(
          (s) =>
              snapshot.loadedFamily(s) == null &&
              ((!snapshot.canAttempt(s) && !_registering.contains(s.family)) ||
                  s.asset.bytes > window.maximumBytes ||
                  retries.isTerminal(s.asset.hash)),
        )) {
      return const TextFontLoadProgress(phase: TextFontProgressPhase.failed);
    }
    tracked.retainAll(needed.map((s) => s.asset.hash));
    for (final shard in needed) {
      if (snapshot.loadedFamily(shard) == null) tracked.add(shard.asset.hash);
    }
    return progress.summarize(
      needed.where((s) => tracked.contains(s.asset.hash)).map((s) => s.asset),
      applicable: needed.every((s) => snapshot.loadedFamily(s) != null),
    );
  }

  void updateSource(TextFontManifest? manifest, {required bool downloadable}) {
    if (_disposed) return;
    if (_manifest != manifest || _onlineSource != downloadable) _sourceEpoch++;
    if (_manifest != manifest) {
      _manifest = manifest;
      _demands.updateSource(manifest);
    }
    _onlineSource = downloadable;
    _reconcile();
    wake();
    notifyListeners();
  }

  void setForeground(bool value) {
    _foreground = value;
    if (!value) {
      _timer?.cancel();
      _cancelActive();
    } else {
      wake();
    }
  }

  void setOnline(bool value) {
    _online = value;
    if (!value) {
      _timer?.cancel();
      _cancelActive();
    } else {
      wake();
    }
  }

  void setDemand(
    Object owner,
    Map<String, String> texts, {
    bool ahead = false,
  }) {
    if (_disposed ||
        !_demands.setDemand(owner, texts, _manifest, ahead: ahead)) {
      return;
    }
    _reconcile();
    wake();
  }

  void release(Object owner) {
    if (!_demands.release(owner)) return;
    _reconcile();
    wake();
  }

  void _reconcile() {
    final wanted = <String, _FontWork>{};
    _collect(wanted, ahead: false);
    if (_readAheadEnabled) _collect(wanted, ahead: true);
    for (final MapEntry(key: key, value: work) in _pending.entries) {
      if (wanted.containsKey(key)) continue;
      if (!work.shards.values.any((s) => snapshot.loadedFamily(s) != null)) {
        progress.forget(key);
      }
    }
    _pending
      ..clear()
      ..addAll(wanted);
    if (_activeDownload case final asset?) {
      final work = _pending[asset.hash];
      if (work == null || work.ahead && hasImmediate) {
        _cancelActive();
      }
    }
    if (_pending.isEmpty) _timer?.cancel();
    _checkReading();
  }

  void _collect(Map<String, _FontWork> wanted, {required bool ahead}) {
    for (final (font, shard) in _demands.active(ahead: ahead)) {
      if (!ahead) snapshot.markRead(shard);
      if (!snapshot.canAttempt(shard) ||
          ahead && !snapshot.canPrepare(shard) ||
          shard.asset.bytes > window.maximumBytes ||
          font.notices.any((notice) => notice.bytes > window.maximumBytes)) {
        continue;
      }
      // 相同文件的多个 family 分别占注册额度，不能把远处别名搭在前台请求上。
      if (ahead && wanted[shard.asset.hash]?.ahead == false) continue;
      for (final notice in font.notices) {
        if (!_notices.contains(notice.hash)) {
          wanted.putIfAbsent(notice.hash, () => _FontWork(notice, ahead));
        }
      }
      final work = wanted.putIfAbsent(
        shard.asset.hash,
        () => _FontWork(shard.asset, ahead),
      );
      work.shards[shard.family] = shard;
      work.notices.addAll(font.notices.map((n) => n.hash));
    }
  }

  /// 网络/前台事件仅唤醒检查，不能重置退避或跳过Retry-After。
  void wake() {
    if (_disposed || !_foreground || _metadataPaused || _pending.isEmpty) {
      return;
    }
    if (_draining != null) {
      _dirty = true;
      return;
    }
    _timer?.cancel();
    final done = Completer<void>();
    _draining = done.future;
    unawaited(
      _drain().whenComplete(() {
        _draining = null;
        done.complete();
        _checkReading();
        if (_dirty) {
          _dirty = false;
          wake();
        }
      }),
    );
  }

  Future<void> settle() async {
    while (_draining != null) {
      await _draining;
    }
  }

  /// 网络退避期间队列可能已经停止执行，正文却尚未完成。等待实际成功、
  /// 隔离或离开页面的信号，不轮询，也不阻塞服务的串行入口。
  Future<void> waitForReading() async {
    while (!_disposed) {
      await settle();
      if (!hasImmediate) return;
      await (_reading ??= Completer<void>()).future;
    }
  }

  void _checkReading() {
    if (_reading == null || hasImmediate) return;
    _reading!.complete();
    _reading = null;
  }

  /// 元数据和样张排队等待当前传输结束，不取消仍持续接收正文的下载。
  Future<void> pauseForMetadata() async {
    _metadataPaused = true;
    _timer?.cancel();
    await settle();
  }

  void resumeAfterMetadata() {
    _metadataPaused = false;
    wake();
  }

  /// 在两个版本的清单之间先处理已经可用的正文。仍持有同一串行入口，
  /// 只让出传输通道，不等待退避定时器，也不在这里插入远处段落。
  Future<void> applyReadingDuringMetadata() async {
    if (!hasImmediate || !_foreground || _disposed) return;
    _immediateOnly = true;
    try {
      resumeAfterMetadata();
      await settle();
    } finally {
      _immediateOnly = false;
      await pauseForMetadata();
    }
  }

  Future<void> _drain() async {
    final sourceEpoch = _sourceEpoch;
    // 只在本轮复用已验证字节和 miss。限制探测缓冲，避免大清单占满堆。
    final probes = <String, Uint8List?>{};
    var remaining = 4 * 1024 * 1024;
    // 只探测本轮正文需要的分片，不预取字库。先核验缓存，下载第一片时
    // 即可报告完整且扣除缓存的总量；不会因后续分片尚未开始而缺失分母。
    for (final work in _pending.values.toList()) {
      if (_disposed ||
          !_foreground ||
          _metadataPaused ||
          sourceEpoch != _sourceEpoch) {
        return;
      }
      if (!_pending.containsKey(work.asset.hash)) continue;
      if (work.ahead ||
          work.shards.isEmpty ||
          progress.knows(work.asset.hash)) {
        continue;
      }
      Uint8List? cached;
      try {
        cached = await cache.read(work.asset);
      } on FileSystemException {
        cached = null;
      }
      if (_disposed || sourceEpoch != _sourceEpoch) return;
      if (!_pending.containsKey(work.asset.hash)) continue;
      if (cached == null) {
        probes[work.asset.hash] = null;
        progress.waiting(work.asset);
      } else {
        if (cached.length <= remaining) {
          probes[work.asset.hash] = cached;
          remaining -= cached.length;
        }
        progress.cached(work.asset);
      }
    }
    Duration? next;
    int? earlierBytes;
    void defer(Duration due) {
      if (next == null || due < next!) next = due;
    }

    for (final hash in _pending.keys.toList()) {
      if (_disposed ||
          !_foreground ||
          _metadataPaused ||
          sourceEpoch != _sourceEpoch) {
        break;
      }
      final work = _pending[hash];
      if (work == null || retries.isTerminal(hash)) continue;
      if (work.ahead && (_immediateOnly || hasImmediate)) continue;
      final asset = work.asset;
      if (work.notices.any((hash) => !_notices.contains(hash))) continue;
      final now = _elapsed();
      if (retries.availableAt(asset.hash) > now) {
        defer(retries.availableAt(asset.hash));
        continue;
      }
      Uint8List? bytes;
      try {
        final probed = probes.containsKey(hash);
        if (probed) {
          bytes = probes.remove(hash);
        } else {
          try {
            bytes = await cache.read(asset);
          } on FileSystemException {
            bytes = null;
          }
        }
        if (sourceEpoch != _sourceEpoch ||
            !_pending.containsKey(asset.hash) ||
            !_foreground ||
            _disposed) {
          continue;
        }
        final ahead = _pending[hash]!.ahead;
        if (ahead && (_immediateOnly || _metadataPaused || hasImmediate)) {
          continue;
        }
        if (!probed && work.shards.isNotEmpty) {
          if (bytes == null) {
            progress.waiting(asset);
          } else {
            progress.cached(asset);
          }
        }
        if (bytes == null) {
          if (!_onlineSource || !_online) {
            // 目录恢复由服务层负责；离线时仍先尝试合法缓存。
            continue;
          }
          final ready = window.availableAt(asset.bytes, _elapsed());
          if (!window.reserve(
            asset.bytes,
            _elapsed(),
            reservedForEarlier: earlierBytes,
            ahead: ahead,
          )) {
            if (ahead) {
              final due = window.readAheadAt(asset.bytes, _elapsed());
              if (due != null) defer(due);
              continue;
            }
            earlierBytes ??= asset.bytes;
            defer(
              ready > now
                  ? ready
                  : window.availableAt(earlierBytes, _elapsed()),
            );
            continue;
          }
          requests++;
          attemptedDownloadBytes += asset.bytes;
          _activeDownload = asset;
          if (work.shards.isNotEmpty) progress.start(asset);
          try {
            // 传输层按非空字节续idle并保留不可续期的总上限。
            bytes = await download(asset);
          } finally {
            _activeDownload = null;
          }
          await cache.write(asset, bytes);
          if (work.shards.isNotEmpty) progress.applying(asset, bytes.length);
          verifiedDownloadBytes += bytes.length;
        }
        retries.success(asset.hash);
      } on Object catch (error) {
        if (_disposed) break;
        if (error is FormatException ||
            error is TextFontTransferFailure &&
                error.kind == TextFontTransferFailureKind.quarantined) {
          retries.quarantine(asset.hash);
          progress.failed(asset);
        } else if (error is! TextFontTransferFailure ||
            error.kind != TextFontTransferFailureKind.cancelled) {
          retries.transientFailure(
            asset.hash,
            _elapsed(),
            retryAfter: error is TextFontTransferFailure
                ? error.retryAfter
                : null,
          );
          defer(retries.availableAt(asset.hash));
          if (work.shards.isNotEmpty) progress.waiting(asset);
        } else if (work.shards.isNotEmpty) {
          progress.waiting(asset);
        }
        continue;
      }
      final current = _pending[hash];
      if (_disposed ||
          !_foreground ||
          sourceEpoch != _sourceEpoch ||
          current == null ||
          current.asset.bytes != bytes.length ||
          current.notices.any((key) => !_notices.contains(key))) {
        continue;
      }
      if (current.shards.isEmpty) {
        _notices.add(asset.hash);
        cache.pinned.add(asset.hash);
      } else {
        // 同一SHA只取一次输入，每个family独立登记。原生失败只隔离该键。
        // 传输和每次原生注册都可能跨越滚动或撤回。哈希仍需要，不代表
        // 旧 family 也需要，更不能让旧需求永久消耗引擎额度。
        for (final shard in current.shards.values) {
          if (_disposed || !_foreground || sourceEpoch != _sourceEpoch) break;
          final live = _pending[hash];
          if (live == null ||
              !live.shards.containsKey(shard.family) ||
              live.notices.any((key) => !_notices.contains(key))) {
            continue;
          }
          if (live.ahead && (_immediateOnly || hasImmediate)) continue;
          if (!snapshot.beginNativeAttempt(shard, ahead: live.ahead)) continue;
          _registering.add(shard.family);
          try {
            await register(shard.family, bytes);
            snapshot.completeNativeAttempt(shard);
          } on Object {
            // attempted已保留占用，不能退款或再次调用该键。
            progress.failed(asset);
          } finally {
            _registering.remove(shard.family);
          }
        }
        if (current.shards.values.every(
          (s) => snapshot.loadedFamily(s) != null,
        )) {
          progress.complete(asset);
        }
      }
      _pending.remove(asset.hash);
      _reconcile();
      if (_pending.isNotEmpty && next == null) _dirty = true;
      if (!_disposed && current.shards.isNotEmpty) notifyListeners();
    }
    if (!_disposed && _foreground && _pending.isNotEmpty && next != null) {
      final delay = next! - _elapsed();
      _timer = Timer(
        delay > Duration.zero ? delay : const Duration(milliseconds: 1),
        wake,
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _cancelActive();
    _demands.clear();
    _pending.clear();
    _checkReading();
    progress.dispose();
    super.dispose();
  }
}

class _FontWork {
  _FontWork(this.asset, this.ahead);
  final TextFontAsset asset;
  final bool ahead;
  final shards = <String, TextFontShard>{};
  final notices = <String>{};
}

extension on Stopwatch {
  Duration elapsedDuration() => elapsed;
}
