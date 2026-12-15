import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wenyou_api/wenyou_api.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_text_font.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/platform/device_network_availability.dart';
import 'package:wenyousite_mobile/core/text_fonts/dynamic_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_cache.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_demand_index.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_download_window.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_integrity.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_legacy_mapping.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_native_ledger.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_read_ahead.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_retry_ledger.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_runtime_policy.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transfer_failure.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_transport.dart';

final textFontServiceProvider = Provider<TextFontService>((ref) {
  final service = _processService ??= TextFontService(
    ref.read(wenyouApiProvider),
    ledger: _engineLedger,
  );
  service.dynamicEnabled = ref
      .watch(appCapabilitiesProvider)
      .textFontV2Supported;
  return service;
});
TextFontService? _processService;
final _engineLedger = TextFontNativeLedger();

/// 冷启动元数据和字体需求共用引擎级窗口；事件不能重置退避/隔离。
class TextFontService with WidgetsBindingObserver {
  TextFontService(
    this.api, {
    this.cache,
    TextFontFetch? fetch,
    Duration Function()? elapsed,
    TextFontRetryLedger? retries,
    this.register,
    this.observePlatform = true,
    TextFontNativeLedger? ledger,
    TextFontRequest? dynamicRequest,
  }) : ledger = ledger ?? TextFontNativeLedger(),
       _elapsed = elapsed ?? (Stopwatch()..start()).readElapsed,
       retries = retries ?? TextFontRetryLedger() {
    final transport = TextFontTransport(
      onProgress: (uri, bytes) {
        _runtime?.demandQueue?.reportReceived(uri.path, bytes);
      },
    );
    _fetch = fetch ?? transport.fetch;
    _dynamicRequest = dynamicRequest ?? transport.request;
  }
  final WenyouApi api;
  final TextFontCache? cache;
  late final TextFontFetch _fetch;
  final Duration Function() _elapsed;
  final TextFontRetryLedger retries;
  final TextFontRegister? register;
  final bool observePlatform;
  final TextFontNativeLedger ledger;
  late final TextFontRequest _dynamicRequest;
  bool _dynamicActivated = false;
  bool get dynamicEnabled => _dynamicActivated;
  set dynamicEnabled(bool value) {
    if (!value || _dynamicActivated) return;
    _dynamicActivated = true;
    _dynamicDirty = true;
    _forceDynamic = true;
    // 切换状态来源立即停止旧清单呈现；原生注册账本不释放、不重置。
    _runtime?.updateManifest(null);
  }

  bool _dynamicDirty = false, _forceDynamic = false;
  DynamicFontRuntime? dynamicRuntime;
  final Object _pickerOwner = Object();
  final _interactions = <Object>{};
  Future<void> _operationTail = Future.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final result = Completer<T>();
    _operationTail = _operationTail.then((_) async {
      try {
        result.complete(await action());
      } on Object catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }

  final window = TextFontDownloadWindow(
    period: const Duration(seconds: 60),
    maximumBytes: 24 * 1024 * 1024,
    maximumRequests: 64,
  );
  final _reading = TextFontReadAhead();
  Map<Object, TextFontDemand> get _owners => _reading.owners;
  final _cancels = <String, CancelToken>{};
  final _created = ValueNotifier<TextFontRuntime?>(null);
  TextFontRuntime? get _runtime => _created.value;
  Listenable get runtimeCreated => _created;
  // 仅复用进程中已解析的字形。读取不会创建需求或触发 I/O。
  TextFontRuntime? get currentRuntime => _runtime;
  Future<TextFontRuntime>? _loading;
  StreamSubscription<bool>? _network;
  Timer? _timer;
  Uri? _base;
  TextFontAsset? _descriptor;
  Map<String, dynamic>? _policyJson;
  Duration _catalogDue = Duration.zero;
  Duration _dynamicDue = Duration.zero;
  Duration? _next;
  bool _foreground = true,
      _online = true,
      _observing = false,
      _disposed = false;
  bool _pointerRead = false, _withdrawn = false;
  bool _cancelledMetadata = false;
  int _epoch = 0;

  bool _requiresVersion(String id) {
    final version = dynamicTextFontVersion(id);
    final catalog = dynamicRuntime?.catalog;
    if (version == null || catalog?.unavailable(version) == true) return false;
    return _runtime?.manifest?.fonts.containsKey(id) != true ||
        catalog?.needsRevalidation(version) == true;
  }

  Future<TextFontRuntime> retain(
    Object owner,
    Map<String, String> texts, {
    bool ahead = false,
  }) {
    if (ahead && !dynamicEnabled) {
      return Future.error(StateError('仅动态字体支持提前准备'));
    }
    final previous = _owners[owner];
    _owners[owner] = TextFontDemand(texts, ahead: ahead);
    // 按进程已解析身份判断；新页面 owner 复用同一字体时不能等待无关下载。
    // 已撤回或被清单容量淘汰的身份不在 manifest，仍走元数据校验。
    if (dynamicEnabled &&
        !ahead &&
        texts.keys.any(
          (id) =>
              (previous?.ahead == true ||
                  previous?.texts.containsKey(id) != true) &&
              _requiresVersion(id),
        )) {
      _dynamicDirty = true;
      _runtime?.demandQueue?.yieldReadAhead();
    }
    _runtime?.setDemand(owner, texts, ahead: ahead);
    _cancelStalePreparation();
    if (!_observing && observePlatform) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
      _network = deviceNetworkAvailability().listen(
        setOnline,
        onError: (Object _) {},
      );
    }
    final pending = load();
    if (!ahead ||
        texts.keys.every(
          (id) => _runtime?.manifest?.fonts.containsKey(id) == true,
        )) {
      return pending;
    }
    return pending.then((runtime) {
      _scheduleReadAhead();
      return runtime;
    });
  }

  void _scheduleReadAhead() {
    final dynamic = dynamicRuntime;
    if (!dynamicEnabled || dynamic == null) return;
    unawaited(
      _reading.schedule(
        dynamic,
        serialize: _serialize,
        available: () =>
            !_disposed &&
            _foreground &&
            !_dynamicDirty &&
            _interactions.isEmpty &&
            _owners.isNotEmpty,
      ),
    );
  }

  void _cancelStalePreparation() {
    if (!_reading.preparing) return;
    for (final entry in _cancels.entries) {
      final parts = entry.key.split('/');
      if (parts.length < 8 || parts[6] != 'versions') continue;
      final version = parts[7];
      if (!_reading.needs(version) ||
          (_dynamicDirty ||
                  _interactions.isNotEmpty ||
                  _runtime?.demandQueue?.hasImmediate == true) &&
              !_reading.immediate(version)) {
        entry.value.cancel('preempted');
      }
    }
  }

  void release(Object owner) {
    _owners.remove(owner);
    _runtime?.release(owner);
    _cancelStalePreparation();
    if (_owners.isEmpty) {
      _timer?.cancel();
      for (final cancel in _cancels.values) {
        cancel.cancel('invisible');
      }
      if (_observing) WidgetsBinding.instance.removeObserver(this);
      _observing = false;
      unawaited(_network?.cancel());
      _network = null;
    }
  }

  void setOnline(bool online) {
    _online = online;
    _runtime?.demandQueue?.setOnline(online);
    if (online) {
      wake();
    } else {
      _timer?.cancel();
      for (final cancel in _cancels.values) {
        cancel.cancel('offline');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _runtime?.demandQueue?.setForeground(_foreground);
    if (_foreground) {
      _forceDynamic = true;
      _dynamicDirty = true;
      // 前台可重新探测可达性，覆盖系统未发送online事件的冷启动。
      setOnline(true);
    } else {
      _timer?.cancel();
      for (final cancel in _cancels.values) {
        cancel.cancel('background');
      }
    }
  }

  void wake() {
    if (!_disposed && _foreground && _online && _owners.isNotEmpty) {
      if (dynamicEnabled) _dynamicDirty = true;
      unawaited(load());
      _runtime?.demandQueue?.wake();
    }
  }

  Future<TextFontRuntime> load() {
    if (_loading case final loading?) return loading;
    final runtime = _runtime;
    final metadataDue = dynamicEnabled ? _next : _catalogDue;
    final metadataReady = dynamicEnabled
        ? runtime?.demandQueue != null
        : _policyJson != null;
    if (runtime != null &&
        !(dynamicEnabled && _dynamicDirty) &&
        runtime.manifest != null &&
        metadataReady &&
        metadataDue != null &&
        _elapsed() < metadataDue) {
      // 新增可见片段不暂停仍有效的字体下载，也不重新占网络额度。
      _next = metadataDue;
      if (_timer?.isActive != true) _schedule();
      return Future.value(runtime);
    }
    var completed = false;
    return _loading =
        _serialize(() async {
          final runtime = await _load();
          completed = true;
          return runtime;
        }).whenComplete(() {
          _loading = null;
          // 本轮快照之后加入的身份必须尾随处理，不能等五分钟重验。
          // 不在串行事务内递归 load；前台/在线/订阅检查与失败退避照旧。
          if (completed && dynamicEnabled && _dynamicDirty) {
            _defer(_elapsed());
          }
          if (_cancelledMetadata) {
            _cancelledMetadata = false;
            _defer(_elapsed());
          }
          _schedule();
          if (completed) _scheduleReadAhead();
        });
  }

  Future<TextFontRuntime> retry() {
    _catalogDue = Duration.zero;
    if (dynamicEnabled) _dynamicDirty = true;
    return load();
  }

  Future<TextFontRuntime> openPicker() {
    _beginInteraction(_pickerOwner);
    _forceDynamic = true;
    _dynamicDirty = true;
    return retain(_pickerOwner, const {});
  }

  void closePicker() {
    release(_pickerOwner);
    _endInteraction(_pickerOwner);
  }

  void _beginInteraction(Object owner) {
    if (!_interactions.add(owner) || _interactions.length > 1) return;
    _runtime?.demandQueue?.setReadAheadEnabled(false);
    _cancelStalePreparation();
  }

  void _endInteraction(Object owner) {
    if (!_interactions.remove(owner) || _interactions.isNotEmpty) return;
    _runtime?.demandQueue?.setReadAheadEnabled(true);
    _scheduleReadAhead();
  }

  bool canPasteFont(String id) {
    if (dynamicEnabled || MarkdownTextFont.isVersionId(id)) {
      final version = dynamicTextFontVersion(id);
      return version != null &&
          dynamicRuntime?.catalog.canPaste(version) == true;
    }
    return legacyTextFontVersions.containsKey(id);
  }

  Future<void> checkPasteVersions(Set<String> ids) async {
    if (ids.isEmpty) return;
    await _interactiveMetadata<void>(() async {
      if (!dynamicEnabled) return;
      for (final id
          in ids.map(dynamicTextFontVersion).nonNulls.toSet().take(256)) {
        try {
          await dynamicRuntime?.catalog.ensureVersion(id, force: true);
        } on Object {
          // 单个版本失败不阻断其他片段，仅允许该版本已有的可信状态。
        }
      }
    });
  }

  Future<T> _interactiveMetadata<T>(Future<T> Function() action) async {
    final owner = Object();
    _beginInteraction(owner);
    try {
      final runtime = await load();
      return await _serialize(() async {
        await runtime.demandQueue?.pauseForMetadata();
        try {
          return await action();
        } finally {
          runtime.demandQueue?.setForeground(_foreground && !_disposed);
          runtime.demandQueue?.resumeAfterMetadata();
        }
      });
    } finally {
      _endInteraction(owner);
    }
  }

  final _specimenOwners = <Object, String>{};
  void cancelSpecimen(Object owner) {
    final path = _specimenOwners.remove(owner);
    if (path != null) _cancels[path]?.cancel('invisible');
  }

  Future<Uint8List?> specimen(
    FontCatalogEntryDto entry, {
    Object? owner,
    bool Function()? isActive,
  }) async {
    if (isActive?.call() == false) return null;
    return _interactiveMetadata<Uint8List?>(() async {
      try {
        if (isActive?.call() == false) return null;
        if (owner != null) {
          _specimenOwners[owner] =
              '${entry.assetBasePath}${entry.specimen.sha256}.${entry.specimen.format.name}';
        }
        return await dynamicRuntime?.specimen(entry);
      } finally {
        _specimenOwners.remove(owner);
      }
    });
  }

  static Uri? trustedBase(String? source) {
    final uri = source == null ? null : Uri.tryParse(source);
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty &&
            !uri.hasQuery &&
            !uri.hasFragment &&
            uri.path.endsWith('/')
        ? uri
        : null;
  }

  void _defer(Duration at) {
    if (_next != null && at >= _next!) return;
    _next = at;
    // 预备事务在主加载结束后运行，缩短期限时也要同步唤醒定时器。
    if (_reading.preparing) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (_disposed || !_foreground || !_online || _owners.isEmpty) return;
    final at = _next;
    if (at != null) {
      final delay = at - _elapsed();
      _timer = Timer(
        delay > Duration.zero ? delay : const Duration(milliseconds: 1),
        wake,
      );
    }
  }

  Future<Uint8List?> _request(
    String key,
    Uri uri,
    int bytes,
    String mime,
  ) async {
    if (dynamicEnabled ||
        _disposed ||
        !_online ||
        !_foreground ||
        retries.isTerminal(key)) {
      return null;
    }
    final due = retries.availableAt(key);
    if (due > _elapsed()) {
      _defer(due);
      return null;
    }
    if (!window.reserve(bytes, _elapsed())) {
      _defer(window.availableAt(bytes, _elapsed()));
      return null;
    }
    final token = _cancels[key] = CancelToken();
    try {
      final result = await _fetch(uri, bytes, mime, token);
      if (dynamicEnabled) return null;
      if (token.isCancelled) {
        throw const TextFontTransferFailure(
          TextFontTransferFailureKind.cancelled,
        );
      }
      if (result.length > bytes) throw const FormatException('字体元数据超出大小');
      retries.success(key);
      return result;
    } on Object catch (error) {
      if (error is FormatException ||
          error is TextFontTransferFailure &&
              error.kind == TextFontTransferFailureKind.quarantined) {
        retries.quarantine(key);
      } else if (error is TextFontTransferFailure &&
          error.kind == TextFontTransferFailureKind.cancelled) {
        _cancelledMetadata = true;
      } else if (error is! TextFontTransferFailure ||
          error.kind != TextFontTransferFailureKind.cancelled) {
        retries.transientFailure(
          key,
          _elapsed(),
          retryAfter: error is TextFontTransferFailure
              ? error.retryAfter
              : null,
        );
        _defer(retries.availableAt(key));
      }
      return null;
    } finally {
      _cancels.remove(key);
      token.cancel();
    }
  }

  Map<String, dynamic> _data(Uint8List bytes) {
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    if (envelope['code'] != 0 || envelope['data'] is! Map<String, dynamic>) {
      throw const FormatException('无效字体元数据');
    }
    return envelope['data'] as Map<String, dynamic>;
  }

  Future<TextFontRuntime> _load() async {
    final directory =
        cache?.directory ??
        _runtime?.cache.directory ??
        Directory(
          '${(await getApplicationSupportDirectory()).path}/text-fonts-v1',
        );
    if (_disposed) throw StateError('字体服务已销毁');
    final runtime = _created.value ??= TextFontRuntime(
      cache: cache ?? TextFontCache(directory),
      download: _download,
      register: register,
      ledger: ledger,
    );
    runtime.requiresRuntimePolicy = true;
    runtime.fontUnavailable = (font) {
      final version = dynamicTextFontVersion(font);
      final catalog = dynamicRuntime?.catalog;
      if (version == null || catalog == null) return false;
      if (catalog.unavailable(version)) return true;
      final descriptor = catalog.descriptor(version);
      if (descriptor != null && !descriptor.renderAllowed) return true;
      final manifest = descriptor?.manifest;
      return manifest != null &&
          retries.isTerminal(
            'v2:${descriptor!.assetBasePath}${manifest.sha256}.json',
          );
    };
    _next = null;
    // 元数据事务与字体下载串行，等待已开始的下载结束/取消再预占。
    await runtime.demandQueue?.pauseForMetadata();
    try {
      final dynamic = dynamicRuntime ??= DynamicFontRuntime(
        runtime: runtime,
        window: window,
        read: _readDynamic,
        elapsed: _elapsed,
        cancel: (asset) => _cancels[asset.path]?.cancel('invisible'),
        retryLater: () => _defer(_elapsed() + const Duration(seconds: 30)),
      );
      await dynamic.catalog.restore();
      // 持久化撤回优先于新会话缺失/降级的能力响应。
      if (dynamic.catalog.hasWithdrawals) dynamicEnabled = true;
      if (dynamicEnabled) return runtime;
      if (!_pointerRead) {
        _pointerRead = true;
        await _restore(runtime, directory);
      }
      if (_elapsed() >= _catalogDue) {
        final data = await _request(
          'catalog',
          Uri.parse(api.dio.options.baseUrl).resolve('/api/v1/meta/text-fonts'),
          65536,
          'application/json',
        );
        if (dynamicEnabled) return runtime;
        if (data != null) {
          try {
            final dto = standardSerializers.deserializeWith(
              TextFontCatalogDto.serializer,
              _data(data),
            );
            if (dto == null) throw const FormatException('无效字体目录');
            final base = trustedBase(dto.assetBaseUrl);
            final descriptor = dto.manifest;
            _catalogDue = _elapsed() + const Duration(minutes: 5);
            _epoch++;
            if (base == null || descriptor == null) {
              _withdrawn = true;
              _base = null;
              _descriptor = null;
              _policyJson = null;
              runtime.assetsAvailable = false;
              runtime.updateManifest(null);
              await _writePointer(directory, {'withdrawn': true});
            } else {
              _withdrawn = false;
              _base = base;
              final next = TextFontAsset(
                path: descriptor.path,
                hash: descriptor.sha256,
                bytes: descriptor.bytes,
              );
              if (_descriptor?.hash != next.hash) {
                runtime.cache.pinned.remove(_descriptor?.hash);
                _policyJson = null;
                runtime.updateManifest(null);
              }
              _descriptor = next;
            }
          } on Object {
            retries.quarantine('catalog');
          }
        }
      }
      if (_catalogDue > _elapsed()) _defer(_catalogDue);
      final descriptor = _descriptor;
      if (_withdrawn || descriptor == null) return runtime;
      if (runtime.manifest == null) {
        final cached = await _cached(runtime.cache, descriptor);
        final data =
            cached ??
            (_base == null
                ? null
                : await _request(
                    descriptor.hash,
                    _base!.resolve(descriptor.path),
                    descriptor.bytes,
                    'application/json',
                  ));
        if (dynamicEnabled) return runtime;
        if (data != null) {
          try {
            if (cached == null) await runtime.cache.write(descriptor, data);
            if (dynamicEnabled || _disposed) return runtime;
            final manifest = await parseTextFontManifest(data);
            if (dynamicEnabled || _disposed) return runtime;
            runtime.updateManifest(manifest);
            runtime.cache.pinned.add(descriptor.hash);
          } on Object {
            if (dynamicEnabled || _disposed) return runtime;
            retries.quarantine(descriptor.hash);
            runtime.updateManifest(null);
          }
        }
      }
      if (runtime.manifest == null) return runtime;
      final policyKey = 'policy:${descriptor.hash}';
      if (_policyJson == null) {
        final bytes = await _request(
          policyKey,
          Uri.parse(
            api.dio.options.baseUrl,
          ).resolve('/api/v1/meta/text-fonts/runtime-policy'),
          65536,
          'application/json',
        );
        if (dynamicEnabled) return runtime;
        if (bytes != null) {
          try {
            final data = _data(bytes);
            final policy = TextFontRuntimePolicy(data, descriptor.hash);
            policy.freeze(runtime.manifest!);
            _policyJson = data;
          } on Object {
            retries.quarantine(policyKey);
          }
        }
      }
      runtime.assetsAvailable = _base != null;
      if (_policyJson case final policy?) {
        runtime.enableContinuous(
          TextFontRuntimePolicy(policy, descriptor.hash),
          window,
          _elapsed,
          (asset) => (_cancels[asset.path] ?? _cancels[asset.hash])?.cancel(
            'invisible',
          ),
        );
      }
      runtime.updateManifest(runtime.manifest);
      await _writePointer(directory, {
        'manifest': descriptor.toJson(),
        if (_policyJson != null) 'policy': _policyJson,
      });
      for (final entry in _owners.entries) {
        runtime.setDemand(entry.key, entry.value.texts);
      }
      return runtime;
    } finally {
      if (dynamicEnabled && !_disposed) {
        final dynamic = dynamicRuntime!;
        // 陆续出现的新字体不能把已有正文的重验时钟不断往后推。
        final force = _forceDynamic || _elapsed() >= _dynamicDue;
        if (force) _dynamicDue = _elapsed() + const Duration(minutes: 5);
        _forceDynamic = false;
        _dynamicDirty = false;
        try {
          await dynamic.refresh(
            _reading.revalidate(runtime.manifest),
            force: force,
            onQueueReady: () {
              runtime.assetsAvailable = true;
              runtime.demandQueue?.setReadAheadEnabled(_interactions.isEmpty);
              runtime.demandQueue?.setOnline(_online);
              runtime.demandQueue?.setForeground(_foreground && !_disposed);
              for (final entry in _owners.entries) {
                runtime.setDemand(
                  entry.key,
                  entry.value.texts,
                  ahead: entry.value.ahead,
                );
              }
            },
            // 描述符与清单之间可能已经滚走，v1 别名仍共享同一版本。
            isNeeded: (version) => !_disposed && _reading.needs(version),
          );
          dynamic.rebuild();
        } on Object {
          _defer(_elapsed() + const Duration(seconds: 30));
        }
        _defer(_dynamicDue);
      }
      runtime.demandQueue?.setReadAheadEnabled(_interactions.isEmpty);
      runtime.demandQueue?.setOnline(_online);
      runtime.demandQueue?.setForeground(_foreground && !_disposed);
      runtime.demandQueue?.resumeAfterMetadata();
    }
  }

  Future<Uint8List> _download(TextFontAsset asset) async {
    if (asset.path.startsWith('/api/v1/meta/text-fonts/v2/')) {
      final dynamic = dynamicRuntime;
      if (dynamic == null || !dynamic.allowsAsset(asset)) {
        throw const TextFontTransferFailure(
          TextFontTransferFailureKind.cancelled,
        );
      }
      final token = _cancels[asset.path] = CancelToken();
      try {
        final result = await _dynamicRequest(
          Uri.parse(api.dio.options.baseUrl).resolve(asset.path),
          asset.bytes,
          asset.path.endsWith('.json')
              ? 'application/json'
              : asset.path.endsWith('.otf')
              ? 'font/otf'
              : 'font/ttf',
          token,
        );
        if (result.status == 410) {
          dynamic.assetWithdrawn(asset);
          await dynamic.catalog.persist();
        }
        if (token.isCancelled ||
            result.status != 200 ||
            !dynamic.allowsAsset(asset)) {
          throw const TextFontTransferFailure(
            TextFontTransferFailureKind.cancelled,
          );
        }
        return result.bytes;
      } finally {
        _cancels.remove(asset.path);
        token.cancel();
      }
    }
    final base = _base, epoch = _epoch;
    if (dynamicEnabled || base == null || _withdrawn) {
      throw const TextFontTransferFailure(
        TextFontTransferFailureKind.cancelled,
      );
    }
    final cancel = _cancels[asset.hash] = CancelToken();
    try {
      final result = await _fetch(
        base.resolve(asset.path),
        asset.bytes,
        asset.path.endsWith('.json')
            ? 'application/json'
            : asset.path.endsWith('.txt')
            ? 'text/plain'
            : asset.path.endsWith('.otf')
            ? 'font/otf'
            : 'font/ttf',
        cancel,
      );
      if (dynamicEnabled || epoch != _epoch || _withdrawn) {
        throw const TextFontTransferFailure(
          TextFontTransferFailureKind.cancelled,
        );
      }
      return result;
    } finally {
      _cancels.remove(asset.hash);
      cancel.cancel();
    }
  }

  Future<TextFontResponse?> _readDynamic(
    String path,
    int bytes,
    String mime, {
    String? etag,
  }) async {
    if (_disposed || !_foreground || !_online || bytes > window.maximumBytes) {
      return null;
    }
    final key = 'v2:$path';
    if (retries.isTerminal(key)) return null;
    if (retries.availableAt(key) > _elapsed()) {
      _defer(retries.availableAt(key));
      return null;
    }
    if (!window.reserve(bytes, _elapsed(), ahead: _reading.preparing)) {
      if (_reading.preparing) {
        final due = window.readAheadAt(bytes, _elapsed());
        if (due != null) _defer(due);
      } else {
        _defer(window.availableAt(bytes, _elapsed()));
      }
      return null;
    }
    final token = _cancels[path] = CancelToken();
    try {
      final result = await _dynamicRequest(
        Uri.parse(api.dio.options.baseUrl).resolve(path),
        bytes,
        mime,
        token,
        etag: etag,
      );
      if (token.isCancelled) return null;
      if (result.bytes.length > bytes) throw const FormatException('动态字体响应超限');
      retries.success(key);
      return result;
    } on Object catch (error) {
      if (error is TextFontTransferFailure &&
          error.kind == TextFontTransferFailureKind.cancelled) {
        return null;
      }
      if (path.contains('/assets/') &&
          (error is FormatException ||
              error is TextFontTransferFailure &&
                  error.kind == TextFontTransferFailureKind.quarantined)) {
        retries.quarantine(key);
      } else {
        retries.transientFailure(
          key,
          _elapsed(),
          retryAfter: error is TextFontTransferFailure
              ? error.retryAfter
              : null,
        );
        _defer(retries.availableAt(key));
      }
      return null;
    } finally {
      _cancels.remove(path);
      token.cancel();
    }
  }

  Future<Uint8List?> _cached(TextFontCache cache, TextFontAsset asset) async {
    try {
      return await cache.read(asset);
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _writePointer(
    Directory directory,
    Map<String, Object?> value,
  ) async {
    try {
      await directory.create(recursive: true);
      await File(
        '${directory.path}/catalog.json',
      ).writeAsString(jsonEncode(value), flush: true);
    } on FileSystemException {
      /* 缓存故障不撤销已验证结果，也不重下载。 */
    }
  }

  Future<void> _restore(TextFontRuntime runtime, Directory directory) async {
    try {
      final pointer = File('${directory.path}/catalog.json');
      if (!await pointer.exists() || await pointer.length() > 65536) return;
      final value =
          jsonDecode(await pointer.readAsString()) as Map<String, dynamic>;
      if (value['withdrawn'] == true) return;
      final descriptor = TextFontAsset.fromJson(
        value['manifest'] as Map<String, dynamic>,
      );
      final data = await runtime.cache.read(descriptor);
      if (data == null || dynamicEnabled) return;
      final manifest = await parseTextFontManifest(data);
      if (dynamicEnabled || _disposed) return;
      _descriptor = descriptor;
      runtime.updateManifest(manifest);
      if (value['policy'] case final Map<String, dynamic> policy) {
        TextFontRuntimePolicy(policy, descriptor.hash).freeze(manifest);
        _policyJson = policy;
      }
    } on Object {
      /* 离线仅读校验缓存，不使用持久化来源发请求。 */
    }
  }

  void dispose() {
    _disposed = true;
    _owners.clear();
    _timer?.cancel();
    for (final cancel in _cancels.values) {
      cancel.cancel('disposed');
    }
    unawaited(_network?.cancel());
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    _runtime?.demandQueue?.dispose();
    _created.dispose();
  }
}

extension on Stopwatch {
  Duration readElapsed() => elapsed;
}
