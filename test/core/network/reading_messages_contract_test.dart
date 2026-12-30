import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

typedef _Json = Map<String, Object?>;

_Json _contract(String name) =>
    jsonDecode(File('contracts/$name.json').readAsStringSync()) as _Json;

void main() {
  final api = _contract('openapi');
  final fixtures = _contract('mobile-v1-golden-fixtures');
  final coverage = _contract('mobile-v1-operation-coverage');
  final schemas = (api['components'] as _Json)['schemas'] as _Json;
  final paths = api['paths'] as _Json;

  test('移动端操作清单与 OpenAPI 的方法和路径一致，四项私有收藏均在 V1 范围', () {
    final version = (api['info'] as _Json)['version'];
    expect(coverage['contractVersion'], version);
    expect(fixtures['contractVersion'], version);
    final operations = (coverage['operations'] as List<Object?>).cast<_Json>();
    final actual = <String, (String, String)>{};
    for (final path in paths.entries) {
      for (final method in (path.value as _Json).entries) {
        final value = method.value;
        if (value is! _Json || value['operationId'] == null) continue;
        final id = value['operationId'] as String;
        expect(actual.containsKey(id), isFalse, reason: id);
        actual[id] = (method.key.toUpperCase(), path.key);
      }
    }
    expect((coverage['counts'] as _Json)['total'], actual.length);
    expect(operations.length, actual.length);
    for (final entry in operations) {
      final id = entry['operationId'] as String;
      expect(actual.remove(id), (entry['method'], entry['path']), reason: id);
    }
    expect(actual, isEmpty);
    expect(
      operations
          .where((item) => item['disposition'] == 'v1')
          .map((item) => item['operationId']),
      containsAll([
        'postBookmarksFindAll',
        'postBookmarksStatus',
        'postBookmarksSave',
        'postBookmarksRemove',
      ]),
    );
  });

  test('新字段与未读查询可省略，兼容旧消息、首条私聊和游客首页', () {
    void optional(String schema, String field) {
      final dto = schemas[schema] as _Json;
      expect(dto['properties'] as _Json, contains(field));
      expect(dto['required'] as List<Object?>, isNot(contains(field)));
    }

    optional('DirectMessageResponseDto', 'replyTo');
    optional('DirectConversationResponseDto', 'firstUnreadMessageId');
    optional('CreateDirectMessageDto', 'replyToMessageId');
    final first = schemas['CreateDirectConversationDto'] as _Json;
    expect(first['properties'] as _Json, isNot(contains('replyToMessageId')));
    final cases = (fixtures['readingAndMessages'] as List<Object?>)
        .cast<_Json>();
    final guest = cases.singleWhere((item) => item['id'] == 'guest-home-card');
    for (final field
        in (guest['absentFields'] as List<Object?>).cast<String>()) {
      optional('HomeThreadListItemResponseDto', field);
    }
    for (final (path, name) in [
      ('/api/v1/notifications', 'unreadOnly'),
      ('/api/v1/direct-conversations/{id}/messages', 'fromMessageId'),
    ]) {
      final get = (paths[path] as _Json)['get'] as _Json;
      final params = (get['parameters'] as List<Object?>).cast<_Json>();
      final parameter = params.singleWhere((item) => item['name'] == name);
      expect(parameter['in'], 'query');
      expect(parameter['required'], isFalse);
    }
  });
}
