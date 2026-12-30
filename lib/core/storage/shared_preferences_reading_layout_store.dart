import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/core/application/reading_layout.dart';

class SharedPreferencesReadingLayoutStore implements ReadingLayoutStore {
  const SharedPreferencesReadingLayoutStore();
  static const key = 'reading.layout.v1';

  @override
  Future<ReadingLayout> read() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(key)) return const ReadingLayout();
    final values = prefs.getStringList(key);
    if (values == null || values.length != 4) {
      throw const FormatException('阅读设置格式不正确');
    }
    return ReadingLayout(
      lines: ReadingSpacing.values.byName(values[0]),
      paragraphs: ReadingSpacing.values.byName(values[1]),
      margin: ReadingSpacing.values.byName(values[2]),
      indicator: ReadingIndicator.values.byName(values[3]),
    );
  }

  @override
  Future<void> write(ReadingLayout layout) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setStringList(key, [
      layout.lines.name,
      layout.paragraphs.name,
      layout.margin.name,
      layout.indicator.name,
    ]);
    if (!saved) throw StateError('阅读设置保存失败');
  }
}
