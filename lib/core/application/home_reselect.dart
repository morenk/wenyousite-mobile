import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 只通知当前列表，离开首页后不重放。
final homeReselectProvider = StateProvider<int>((ref) => 0);
