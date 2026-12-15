import 'package:wenyousite_mobile/core/text_fonts/dynamic_font_runtime.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_demand_index.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_legacy_mapping.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_read_ahead_policy.dart';

/// 当前阅读和附近段落共享一份身份表。只为附近实际用到的版本预备资源，
/// 不遍历字体目录。元数据和正文共享服务的串行入口，不额外开下载通道。
class TextFontReadAhead {
  final owners = <Object, TextFontDemand>{};
  bool _scheduled = false;
  int _remaining = 0;
  bool preparing = false;

  Iterable<String> get immediateIds => owners.values
      .where((demand) => !demand.ahead)
      .expand((demand) => demand.texts.keys);

  /// 定时、返回前台以及打开选择器仍重验已在用的预备版本，撤回先于缓存。
  Iterable<String> revalidate(TextFontManifest? manifest) sync* {
    yield* immediateIds;
    if (manifest == null) return;
    for (final demand in owners.values) {
      if (demand.ahead) {
        yield* demand.texts.keys.where(manifest.fonts.containsKey);
      }
    }
  }

  bool needs(String version) => owners.values.any(
    (demand) =>
        demand.texts.keys.any((id) => dynamicTextFontVersion(id) == version),
  );

  bool immediate(String version) =>
      immediateIds.any((id) => dynamicTextFontVersion(id) == version);

  String? _nextVersion(DynamicFontRuntime dynamic, Set<String> attempted) {
    final active = immediateIds.map(dynamicTextFontVersion).toSet();
    for (final demand in owners.values) {
      if (!demand.ahead) continue;
      for (final id in demand.texts.keys) {
        final version = dynamicTextFontVersion(id);
        if (version == null ||
            active.contains(version) ||
            attempted.contains(version) ||
            dynamic.catalog.unavailable(version) ||
            dynamic.runtime.manifest?.fonts.containsKey(version) == true) {
          continue;
        }
        return version;
      }
    }
    return null;
  }

  /// 先把前台分片交给引擎，空闲时再准备下一批元数据。等待期间可能出现
  /// 新正文、转向或销毁，所以入队、进入串行段以及每次 I/O 后都核对需求。
  Future<void> schedule(
    DynamicFontRuntime dynamic, {
    required Future<void> Function(Future<void> Function()) serialize,
    required bool Function() available,
  }) async {
    final queue = dynamic.runtime.demandQueue;
    final attempted = <String>{};
    if (queue == null ||
        !available() ||
        !dynamic.runtime.ledger.canPrepare(1) ||
        _nextVersion(dynamic, attempted) == null) {
      return;
    }
    _remaining = TextFontReadAheadPolicy.maximumNewVersions;
    if (_scheduled) return;
    _scheduled = true;
    try {
      // 每款都先完成清单、分片与注册，再轮到更远的一款。等待分片时让出
      // 元数据入口，新正文、粘贴和选择器可以立即插队。
      while (_remaining > 0 &&
          available() &&
          dynamic.runtime.ledger.canPrepare(1)) {
        await queue.waitForReading();
        if (!available() || !dynamic.runtime.ledger.canPrepare(1)) return;
        await serialize(() async {
          if (!available() || queue.hasImmediate) return;
          final version = _nextVersion(dynamic, attempted);
          if (version == null) {
            _remaining = 0;
            return;
          }
          attempted.add(version);
          _remaining--;
          preparing = true;
          try {
            await dynamic.prepare(
              version,
              isNeeded: (id) =>
                  immediate(id) ||
                  available() && !queue.hasImmediate && needs(id),
            );
          } finally {
            preparing = false;
          }
        });
      }
    } finally {
      _scheduled = false;
    }
  }
}
