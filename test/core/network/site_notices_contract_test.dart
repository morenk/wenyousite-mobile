import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyou_api/wenyou_api.dart';

void main() {
  test('后端隔离投递样例保留通知标题、正文、独立目标和公告时间', () {
    // Backend 727cd5f08c6d6547a1beee2f2ac8a484632f4658
    // scripts/fixtures/admin-delivery-consumer.json，隔离 HTTP 脱敏回放。
    final bytes = File(
      'test/fixtures/admin-delivery-consumer.json',
    ).readAsBytesSync();
    expect(
      sha256.convert(bytes).toString(),
      '2b6cc824fb9aac8d08189de6d78defe4f542bd68662751a4df42f36ad84f2fab',
    );
    final fixture = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
    final item = standardSerializers.deserializeWith(
      NotificationResponseDto.serializer,
      fixture['notification'],
    )!;
    expect(item.payload?.title, '维护安排');
    expect(item.payload?.campaignId, 'c000000000000000000000003');
    expect(item.content, '评论与私聊将在维护结束后恢复。\n请保存尚未提交的内容。');
    expect(item.target.threadId, 'c000000000000000000000004');
    expect(item.thread?.title, '站点维护进度');
    final notice = standardSerializers.deserializeWith(
      MaintenanceNoticeResponseDto.serializer,
      fixture['maintenanceNotice'],
    )!;
    expect(notice.title, '今晚维护');
    expect(notice.content, '维护期间仍可浏览主题帖。');
    expect(notice.endsAt.difference(notice.startsAt), const Duration(hours: 1));
  });

  test('即时通知标题和历史结构化字段可无损读写', () {
    const payload = {
      'title': '时间调整',
      'legacyField': {'enabled': true, 'count': 2},
      'optional': null,
    };
    final request = standardSerializers.deserializeWith(
      SendSystemNotificationDto.serializer,
      {'content': '活动时间调整。', 'payload': payload},
    )!;
    expect(request.content, '活动时间调整。');
    final encoded =
        standardSerializers.serializeWith(
              SendSystemNotificationDto.serializer,
              request,
            )!
            as Map<String, Object?>;
    expect(encoded['payload'], payload);
  });

  test('通知标题与发送来源兼容缺省、空值和新版响应', () {
    for (final fields in <Map<String, Object?>>[
      {},
      {'title': null, 'campaignId': null},
      {'title': '周末活动', 'campaignId': 'campaign-1'},
    ]) {
      final payload = standardSerializers.deserializeWith(
        NotificationPayloadResponseDto.serializer,
        {'schemaVersion': 1, ...fields},
      )!;
      expect(payload.title, fields['title']);
      expect(payload.campaignId, fields['campaignId']);
    }
  });

  test('旧启动契约可省略公告，新公告的本地偏移和 UTC 解析为同一时间基准', () {
    final response =
        jsonDecode(
              File(
                'test/features/app_shell/fixtures/meta_public_5_40.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    ApiMetaResponseDto read() => standardSerializers
        .deserializeWith(MetaGetMeta200Response.serializer, response)!
        .data;
    expect(read().maintenanceNotice, isNull);
    final data = response['data']! as Map<String, Object?>;
    data['maintenanceNotice'] = {
      'title': '夜间维护',
      'content': '请提前保存草稿。',
      'startsAt': '2026-12-15T23:00:00+08:00',
      'endsAt': '2026-12-15T16:30:00Z',
    };
    final notice = read().maintenanceNotice!;
    expect(notice.title, '夜间维护');
    expect(notice.content, '请提前保存草稿。');
    expect(notice.startsAt, DateTime.utc(2026, 12, 15, 15));
    expect(notice.endsAt, DateTime.utc(2026, 12, 15, 16, 30));
  });
}
