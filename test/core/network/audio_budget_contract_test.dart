import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';

void main() {
  test('5.47 区分导出图片上限、字体、音频、颜色与旧 42900 错误', () {
    final expected = {
      40016: BusinessErrorCode.TEXT_COLOR_CAPABILITY_REQUIRED,
      40017: BusinessErrorCode.TEXT_COLOR_DISABLED,
      40018: BusinessErrorCode.INVALID_TEXT_COLOR,
      40019: BusinessErrorCode.TEXT_FONT_CAPABILITY_REQUIRED,
      40020: BusinessErrorCode.TEXT_FONT_DISABLED,
      40021: BusinessErrorCode.INVALID_TEXT_FONT,
      41301: BusinessErrorCode.THREAD_EXPORT_MEDIA_LIMIT,
      42900: BusinessErrorCode.RATE_LIMITED,
      42901: BusinessErrorCode.AUDIO_ACTIVE_LIMIT,
      42902: BusinessErrorCode.AUDIO_DAILY_BYTES_LIMIT,
    };
    final serializers = standardSerializers;
    for (final entry in expected.entries) {
      final result = serializers.deserializeWith(ApiErrorEnvelope.serializer, {
        'code': entry.key,
        'message': 'fixture',
      })!;
      expect(result.code, entry.value);
    }
    final contract =
        jsonDecode(File('contracts/openapi.json').readAsStringSync()) as Map;
    expect((contract['info'] as Map)['version'], '5.47.0-dev.20261229.1');
    final manifest = File(
      'contracts/backend-contract.properties',
    ).readAsStringSync();
    expect(
      manifest,
      contains('backendRevision=2638a8229362808acc90e0b6cb672fab3e0866eb'),
    );
  });
}
