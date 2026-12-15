import 'dart:collection';

/// 从仓储返回后记录界面实际读取的条目，区分读取和挂载。
class RecordingList<T> extends UnmodifiableListView<T> {
  RecordingList(super.source);

  final indices = <int>{};

  @override
  T operator [](int index) {
    indices.add(index);
    return super[index];
  }
}
