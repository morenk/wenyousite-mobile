import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_integrity.dart';
import 'package:wenyousite_mobile/core/text_fonts/text_font_manifest.dart';

import 'font_test_fixture.dart';

void main() {
  test('28 款固定清单后台解析后逐个区间首尾与缺字都符合原覆盖，结果仍按清单顺序', () async {
    final manifest = await parseTextFontManifest(
      File('contracts/thread-font-manifest-v1.json').readAsBytesSync(),
    );
    for (final font in manifest.fonts.values) {
      final ranges = <(int, int)>[];
      for (final shard in font.shards) {
        final ends = <int>[];
        for (final (start, end) in shard.ranges) {
          ranges.add((start, end));
          ends.addAll([end, start]);
        }
        expect(
          font.shardsFor(String.fromCharCodes(ends)),
          [shard],
          reason: '${font.id} / ${shard.id}',
        );
      }
      ranges.sort((a, b) => a.$1.compareTo(b.$1));
      final gaps = <int>[];
      for (var i = 1; i < ranges.length; i++) {
        final gap = ranges[i - 1].$2 + 1;
        if (gap < ranges[i].$1 && (gap < 0xd800 || gap > 0xdfff)) {
          gaps.add(gap);
        }
      }
      expect(font.shardsFor(String.fromCharCodes(gaps)), isEmpty);
      final reversed = String.fromCharCodes([
        for (final shard in font.shards.reversed) shard.ranges.first.$1,
      ]);
      expect(font.shardsFor(reversed), font.shards);
      const mixed = '正文 かな カナ Café A🙂 𠀀，。！？\n';
      expect(
        font.shardsFor(mixed),
        font.shards.where((shard) => mixed.runes.any(shard.contains)),
      );
    }
  });

  TextFontFamily sample({bool overlap = false}) {
    final fixture = FontTestFixture();
    return TextFontFamily.dynamic(
      id: 'wenkai',
      name: '字形边界',
      language: TextFontLanguage.zh,
      ready: true,
      notices: [fixture.notice],
      shards: [
        TextFontShard.validated(
          id: 'a',
          family: 'WYF1-abc-a',
          asset: fixture.a,
          ranges: [(0x20000, 0x20001), (0, 1)],
        ),
        TextFontShard.validated(
          id: 'b',
          family: 'WYF1-abc-b',
          asset: fixture.b,
          ranges: [
            (overlap ? 0x20001 : 0x20002, 0x20002),
            (0x10ffff, 0x10ffff),
          ],
        ),
      ],
    );
  }

  test('跨代理对、相邻区间、重复字符及 Unicode 上下界', () {
    final font = sample();
    expect(font.shardsFor(''), isEmpty);
    expect(font.shardsFor('𠀂𠀁𠀀𠀁'), font.shards);
    expect(font.shardsFor('\u{10ffff}'), [font.shards.last]);
    expect(font.shardsFor('\u0000'), [font.shards.first]);
    expect(font.shardsFor('𠀃🙂'), isEmpty);
  });

  test('历史重叠范围保留多个命中，动态清单校验拒绝重叠', () {
    final font = sample(overlap: true);
    expect(font.shardsFor('𠀁'), font.shards);
    expect(() => font.disjointRanges.toList(), throwsFormatException);
  });
}
