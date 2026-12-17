import 'package:flutter/widgets.dart';

/// 当前阅读窗口内的纯文本预处理结果。只缓存字符串，组件、语法树、
/// 图片流和手势仍随离屏条目释放。预算按 UTF-16 的源文与结果一起算。
class ReadingMarkdownCache {
  static const _maxEntries = 24;
  static const _maxUnits = 48 * 1024;
  final _entries = <String, String>{};
  int _units = 0;

  String putIfAbsent(String source, String Function() prepare) {
    if (source.length > _maxUnits) return prepare();
    final cached = _entries.remove(source);
    if (cached != null) {
      _entries[source] = cached;
      return cached;
    }
    final result = prepare();
    final size = source.length + result.length;
    if (size > _maxUnits) return result;
    while (_entries.length >= _maxEntries || _units + size > _maxUnits) {
      final oldest = _entries.keys.first;
      _units -= oldest.length + _entries.remove(oldest)!.length;
    }
    _entries[source] = result;
    _units += size;
    return result;
  }

  void clear() {
    _entries.clear();
    _units = 0;
  }
}

class ReadingMarkdownScope extends InheritedWidget {
  const ReadingMarkdownScope({
    required this.cache,
    required super.child,
    super.key,
  });
  final ReadingMarkdownCache cache;

  /// 结果仅由原文决定。读取缓存无需订阅页面变化。
  static ReadingMarkdownCache? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ReadingMarkdownScope>()?.cache;

  @override
  bool updateShouldNotify(ReadingMarkdownScope oldWidget) =>
      oldWidget.cache != cache;
}
