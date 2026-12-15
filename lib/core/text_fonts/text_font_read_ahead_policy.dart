/// 动态正文的本地提前加载策略。所有上限均基于已协商的真实额度收紧，
/// 不改变服务端策略、累计注册账本和网络滑动窗口。
abstract final class TextFontReadAheadPolicy {
  static const forwardScreens = 1.5;
  static const backwardScreens = 0.5;
  static const jumpScreens = 0.5;
  static const maximumParagraphs = 8;
  static const maximumNewVersions = 2;
  static const maximumUnreadKeys = 16;

  // 每项额度都给当前正文保留最后四分之一。相同额度内，提前传输
  // 最多占四分之一，不可卸载且尚未读到的原生输入最多占八分之一。
  static int softLimit(int maximum) => maximum * 3 ~/ 4;
  static int networkLimit(int maximum) => maximum ~/ 4;
  static int unreadLimit(int maximum) => maximum ~/ 8;

  /// 可见文字另行处理。距离以有效视口为单位，阅读方向优先于身后。
  static double? rank(double screens, {required bool forward}) {
    if (screens >= (forward ? forwardScreens : backwardScreens)) return null;
    return forward ? screens : screens + forwardScreens;
  }
}
