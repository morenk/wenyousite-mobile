import 'dart:math' as math;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:wenyousite_mobile/core/markdown/markdown_link_identity.dart';

typedef EditorLinkSource = ({String url, Object? identity});

/// 普通输入要求选区（光标时取左右各一个字符）都属于同一条链接。
/// 明确设置了网址时可以紧接该链接输入，仍不能猜测相邻同址链接的来源。
EditorLinkSource? findEditorLinkSource(
  Delta document,
  int index,
  int length, {
  String? requestedUrl,
}) {
  final start = length == 0 ? index - 1 : index;
  final end = length == 0 ? index + 1 : index + length;
  final explicitEdge = length == 0 && requestedUrl != null;
  if (start < 0 && !explicitEdge) return null;

  EditorLinkSource? result;
  var offset = 0;
  for (final op in document.operations) {
    final position = offset;
    offset += op.length!;
    if (offset <= start) continue;
    if (position >= end) break;
    final url = op.attributes?[Attribute.link.key];
    final text = op.data;
    if (url is! String ||
        (requestedUrl != null && url != requestedUrl) ||
        text is! String ||
        text
            .substring(
              math.max(position, start) - position,
              math.min(offset, end) - position,
            )
            .contains('\n')) {
      if (explicitEdge) continue;
      return null;
    }
    final source = (
      url: url,
      identity: op.attributes?[markdownLinkIdentityKey],
    );
    if (result != null && result != source) return null;
    result = source;
  }
  return offset >= end || explicitEdge ? result : null;
}
