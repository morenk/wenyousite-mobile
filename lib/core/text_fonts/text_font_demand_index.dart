import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';

/// 同一段落进入阅读区时在原订阅上提级，避免取消并重发共用请求。
class TextFontDemand {
  TextFontDemand(Map<String, String> texts, {required this.ahead})
    : texts = Map.unmodifiable(texts);

  final Map<String, String> texts;
  final bool ahead;
}

/// 段落之间共享不可变的家族和分片对象。相同 SHA 的不同家族仍独立计数，
/// 旧标记与同一动态版本共享引用。最后一个订阅者释放时不保留正文。
class TextFontDemandIndex {
  final _owners = <Object, Map<String, _Selection>>{};
  final _references = <(TextFontFamily, TextFontShard), _References>{};

  Iterable<(TextFontFamily, TextFontShard)> active({required bool ahead}) =>
      _references.keys.where((key) => _references[key]!.ahead == ahead);

  List<TextFontShard>? forOwner(Object owner, String id) =>
      _owners[owner]?[id]?.shards;

  List<TextFontShard> forProgress(
    TextFontFamily family,
    String id,
    String text,
  ) {
    for (final texts in _owners.values) {
      final current = texts[id];
      if (current != null && current.text == text && current.family == family) {
        return current.shards;
      }
    }
    return family.shardsFor(text);
  }

  void updateSource(TextFontManifest? manifest) {
    _references.clear();
    for (final selections in _owners.values) {
      selections.updateAll((id, previous) {
        final family = manifest?.fonts[id];
        final selection = previous.family == family
            ? previous
            : _Selection(family, previous.text, previous.ahead);
        _add(selection);
        return selection;
      });
    }
  }

  /// 返回分片并集或优先级是否改变。先挂新引用再释放旧引用，阻止同一段文字
  /// 编辑或同帧交接将仍有人使用的下载短暂降到零。
  bool setDemand(
    Object owner,
    Map<String, String> texts,
    TextFontManifest? manifest, {
    required bool ahead,
  }) {
    final previous = _owners[owner];
    final next = <String, _Selection>{};
    var changed = false;
    for (final entry in texts.entries) {
      final old = previous?[entry.key];
      if (old != null && old.text == entry.value && old.ahead == ahead) {
        next[entry.key] = old;
        continue;
      }
      final selection = old != null && old.text == entry.value
          ? _Selection.reprioritize(old, ahead)
          : _Selection(manifest?.fonts[entry.key], entry.value, ahead);
      next[entry.key] = selection;
      if (_add(selection)) changed = true;
    }
    if (previous != null) {
      for (final entry in previous.entries) {
        if (identical(next[entry.key], entry.value)) continue;
        if (_remove(entry.value)) changed = true;
      }
    }
    _owners[owner] = next;
    return changed;
  }

  bool release(Object owner) {
    final previous = _owners.remove(owner);
    if (previous == null) return false;
    var changed = false;
    for (final selection in previous.values) {
      if (_remove(selection)) changed = true;
    }
    return changed;
  }

  bool _add(_Selection selection) {
    var added = false;
    for (final shard in selection.shards) {
      final key = (selection.family!, shard);
      final refs = _references[key] ??= _References();
      if (refs.total == 0 || !selection.ahead && refs.ahead) added = true;
      refs.total++;
      if (!selection.ahead) refs.immediate++;
    }
    return added;
  }

  bool _remove(_Selection selection) {
    var removed = false;
    for (final shard in selection.shards) {
      final key = (selection.family!, shard);
      final refs = _references[key]!;
      if (!selection.ahead && --refs.immediate == 0) removed = true;
      if (--refs.total == 0) {
        _references.remove(key);
        removed = true;
      }
    }
    return removed;
  }

  void clear() {
    _owners.clear();
    _references.clear();
  }
}

class _References {
  int total = 0, immediate = 0;
  bool get ahead => immediate == 0;
}

class _Selection {
  _Selection(this.family, this.text, this.ahead)
    : shards = family?.shardsFor(text) ?? const [];
  _Selection.reprioritize(_Selection previous, this.ahead)
    : family = previous.family,
      text = previous.text,
      shards = previous.shards;

  final bool ahead;
  final String text;
  final TextFontFamily? family;
  final List<TextFontShard> shards;
}
