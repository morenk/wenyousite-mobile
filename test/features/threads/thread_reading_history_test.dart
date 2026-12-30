import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/data/shared_preferences_thread_reading_history.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_reading_visit.dart';

import 'thread_detail_page_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = (accountId: 'me', threadId: 'topic', subthreadId: 'main');
  const point = (postId: 'p9', number: 9, offset: 120.0);
  const earlier = (postId: 'p3', number: 3, offset: -15.0);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('足迹首次读取异常不缓存空结果，不覆盖原记录，存储恢复后可重试', () async {
    const storageKey = 'thread_reading_v1:me';
    final original = jsonEncode([
      ['topic', 'main', 15, null],
    ]);
    SharedPreferences.setMockInitialValues({storageKey: original});
    var unavailable = true;
    final history = SharedPreferencesThreadReadingHistory(
      openStorage: () async {
        if (unavailable) throw StateError('暂不可用');
        return SharedPreferences.getInstance();
      },
    );
    await expectLater(history.recent('me'), throwsStateError);
    expect(await history.read(key), isNull);
    await history.confirm(key, 8);
    final storage = await SharedPreferences.getInstance();
    expect(storage.getString(storageKey), original);
    unavailable = false;
    expect(await history.recent('me'), [key]);
    expect((await history.read(key))?.upperBound, 15);
  });

  test('仅清空本人最近阅读和续读锚点，重开后另一账号不受影响', () async {
    final history = SharedPreferencesThreadReadingHistory();
    const other = (accountId: 'them', threadId: 'topic', subthreadId: 'main');
    const side = (accountId: 'me', threadId: 'topic', subthreadId: 'side');
    for (final entry in [key, other, side, key]) {
      await history.confirm(entry, 100);
      await history.save(entry, point);
    }
    expect(await history.recent('me'), [key, side]);
    await history.clear('me');
    final reopened = SharedPreferencesThreadReadingHistory();
    expect(await reopened.recent('me'), isEmpty);
    expect(await reopened.read(key), isNull);
    expect((await reopened.read(other))?.point, point);
  });

  test('重启后按三项隔离，倒序阅读与旧窗口不回退已确认上界，磁盘仅保留坐标', () async {
    final history = SharedPreferencesThreadReadingHistory();
    await Future.wait([
      history.confirm(key, 100),
      history.save(key, point),
      history.confirm(key, 50),
      history.save(key, earlier),
    ]);
    final reopened = SharedPreferencesThreadReadingHistory();
    expect(await reopened.read(key), (upperBound: 100, point: earlier));
    for (final other in [
      (accountId: 'other', threadId: 'topic', subthreadId: 'main'),
      (accountId: 'me', threadId: 'another', subthreadId: 'main'),
      (accountId: 'me', threadId: 'topic', subthreadId: 'other'),
    ]) {
      expect(await reopened.read(other), isNull);
    }
    final storage = await SharedPreferences.getInstance();
    expect(jsonDecode(storage.getString(storage.getKeys().single)!), [
      [
        'topic',
        'main',
        100,
        ['p3', 3, -15],
      ],
    ]);
    await reopened.forget(key, 'p9');
    expect((await reopened.read(key))?.point, earlier);
    await reopened.forget(key, 'p3');
    expect(await SharedPreferencesThreadReadingHistory().read(key), (
      upperBound: 100,
      point: null,
    ));
  });

  test('撤权清理同账号主题，不影响其他主题和账号', () async {
    final history = SharedPreferencesThreadReadingHistory();
    const side = (accountId: 'me', threadId: 'topic', subthreadId: 'side');
    const other = (accountId: 'them', threadId: 'topic', subthreadId: 'main');
    const topic = (accountId: 'me', threadId: 'two', subthreadId: 'main');
    for (final item in [key, side, other, topic]) {
      await history.confirm(item, 100);
      await history.save(item, point);
    }
    await history.forgetThread('me', 'topic');
    final reopened = SharedPreferencesThreadReadingHistory();
    expect(await reopened.read(key), isNull);
    expect(await reopened.read(side), isNull);
    expect((await reopened.read(topic))?.point, point);
    expect((await reopened.read(other))?.point, point);
  });

  test('异常或残缺的记录不能生成阅读入口，仍可再次保存', () async {
    for (final raw in [
      '{',
      '[["topic","main","x",0,9,1]]',
      '[null,["topic","main","x",9,2,8]]',
    ]) {
      SharedPreferences.setMockInitialValues({'thread_reading_v1:me': raw});
      final history = SharedPreferencesThreadReadingHistory();
      expect(await history.read(key), isNull);
      await history.confirm(key, 100);
      await history.save(key, point);
      expect(
        (await SharedPreferencesThreadReadingHistory().read(key))?.point,
        point,
      );
    }
  });

  test('访问时已有 100 楼，阅读停在 20 楼，正倒序均从第 101 楼起才标新增', () async {
    final history = SharedPreferencesThreadReadingHistory();
    await history.confirm(key, 100);
    await history.save(key, (postId: 'f20', number: 20, offset: 30.0));
    final record = (await SharedPreferencesThreadReadingHistory().read(key))!;
    expect(record.point!.number, 20);
    ThreadFloorModel floor(int n) => ThreadFloorModel(
      id: 'f$n',
      floorNumber: n,
      author: threadDetailPageTestAuthor,
      body: const ThreadBodyModel(markdown: '内容'),
      createdAt: threadDetailPageTestRecentFixtureTime,
      isDeleted: false,
      replyCount: 0,
      replies: const [],
    );
    for (final order in ThreadFloorOrder.values) {
      ThreadDetailState page(List<int> ids) => ThreadDetailState(
        floorOrder: order,
        floors: sortThreadFloors(ids.map(floor).toList(), order),
      );
      expect(firstNewFloor(page([20, 21, 22, 23]), record.upperBound), isNull);
      expect(
        firstNewFloor(page([99, 100, 101, 102]), record.upperBound),
        'f101',
      );
      expect(firstNewFloor(page([99, 103, 104]), record.upperBound), 'f103');
      expect(
        firstNewFloor(
          page([100, 101]).copyWith(floorAuthorId: 'player'),
          record.upperBound,
        ),
        isNull,
      );
    }
  });

  test('新增分界按自然编号跨空洞，倒序与置顶不误标，半截窗口不猜起点', () {
    final low = threadDetailPageTestMainFloor;
    final high = threadDetailPageTestTargetFloor;
    final pin = threadDetailPageTestPaginatedFloor;
    for (final order in ThreadFloorOrder.values) {
      final state = ThreadDetailState(
        floorOrder: order,
        pinnedFloors: [pin],
        floors: [
          pin,
          ...sortThreadFloors([high, low], order),
        ],
      );
      expect(firstNewFloor(state, 1), high.id);
      expect(firstNewFloor(state, 9), isNull);
    }
    final tail = ThreadDetailState(
      floorOrder: ThreadFloorOrder.newest,
      floors: [high],
      hasMore: true,
    );
    expect(firstNewFloor(tail, 3), isNull);
    expect(firstNewFloor(tail, 8), high.id);
  });
}
