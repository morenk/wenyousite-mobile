import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/features/editor/domain/mention_models.dart';

void main() {
  for (final text in [
    '@@阿',
    '@abc@阿',
    r'@abc \@阿',
    '_@阿',
    'é@阿',
    'Ω@阿',
    '㐀@阿',
    '𠮷@阿',
    'Я@阿',
    '١@阿',
    '９@阿',
    'e\u0301@阿',
    '@一\uFFFC二',
    '@一\u0085二',
    '@一\u2028二',
    '@一\u2029二',
    '@一\n二',
    '@一\t二',
    '@一>二',
    '@一[二',
    '@一]二',
    '@一<二',
    r'@一\二',
  ]) {
    test('不从 $text 回溯旧查询', () {
      expect(detectActiveMentionQuery(text, text.length), isNull);
    });
  }
  for (final before in [
    '',
    '，',
    '。',
    '（',
    '%',
    '🎨',
    '\n',
    '\u3000',
    '之前 @温 ，',
  ]) {
    test('从 $before 后最近的 @ 检测并保留姓名中空格', () {
      final text = '$before@阿 明';
      expect(
        detectActiveMentionQuery('$text 后文', text.length),
        ActiveMentionQuery(
          start: before.length,
          end: text.length,
          query: '阿 明',
        ),
      );
    });
  }
}
