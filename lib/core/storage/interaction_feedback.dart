import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 设备级偏好。没有平台通道时不影响点赞、收藏，也不冒充操作已成功。
class InteractionFeedback extends ChangeNotifier {
  static final device = InteractionFeedback();
  static const _key = 'interaction_haptics_v1';
  bool _enabled = false;
  bool _saving = false;
  bool get enabled => _enabled;
  bool get saving => _saving;

  Future<void> load() async {
    try {
      _enabled = (await SharedPreferences.getInstance()).getBool(_key) ?? false;
    } on Object catch (error) {
      debugPrint('读取触感偏好失败（${error.runtimeType}）');
    }
  }

  Future<bool> change(bool enabled) async {
    if (_saving) return false;
    _saving = true;
    notifyListeners();
    try {
      if (!await (await SharedPreferences.getInstance()).setBool(
        _key,
        enabled,
      )) {
        return false;
      }
      _enabled = enabled;
      return true;
    } on Object catch (error) {
      debugPrint('保存触感偏好失败（${error.runtimeType}）');
      return false;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> pulse() async {
    if (!_enabled) return;
    try {
      await HapticFeedback.selectionClick();
    } on PlatformException catch (error) {
      debugPrint('系统触感不可用（${error.code}）');
    } on MissingPluginException {
      // 桌面测试环境和没有触感硬件的设备无需替代振动。
      return;
    }
  }
}
