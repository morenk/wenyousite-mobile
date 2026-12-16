import 'package:markdown/markdown.dart' as md;

/// 上游会跨过连续的英文单词。阅读器还可跨过不可能启动行内语法的
/// 汉字和全角标点，避免长段落的每个字符都试一次全部扩展语法。
class MarkdownReaderTextRunSyntax extends md.TextSyntax {
  MarkdownReaderTextRunSyntax()
    : super(
        r'[\u3400-\u4dbf\u4e00-\u9fff\u3001\u3002\uff0c\uff01\uff1f\uff1b\uff1a\u201c\u201d\u2018\u2019]+',
      );

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final start = startMatchPos ?? parser.pos;
    if (start != parser.pos || parser.source.codeUnitAt(start) < 0x2018) {
      return false;
    }
    final run = pattern.matchAsPrefix(parser.source, start);
    if (run == null) return false;
    // 直接走过普通文字。TextSyntax 默认提前写出前半段，会把嵌套
    // 强调里的中西文切成多个节点，影响后续构建和选择。
    parser.advanceBy(run.end - start);
    return true;
  }
}
