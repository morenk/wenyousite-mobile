import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_number_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_snack_bar.dart';

Future<void> showDiscussionNavigation<S>({
  required BuildContext context,
  required DiscussionNavigation<S> navigation,
  required bool replies,
  required int maxNumber,
  required VoidCallback onCancelPending,
}) async {
  navigation.reading.close();
  var completed = false;
  var locating = false;
  var cleared = false;
  final revision = navigation.revision;
  await showDiscussionNumberSheet(
    context: context,
    replies: replies,
    currentNumber: navigation.reading.visibleBookmark?.number,
    maxNumber: maxNumber,
    onLocate: (number, active) async {
      locating = true;
      try {
        cleared = await navigation.jump(number, active);
        completed = active() && navigation.revision != revision;
      } finally {
        locating = false;
      }
    },
  );
  if (!context.mounted) return;
  if (locating) onCancelPending();
  if (!completed || ModalRoute.of(context)?.isCurrent == false) return;
  showDiscussionNavigationResult(
    context: context,
    navigation: navigation,
    replies: replies,
    cleared: cleared,
  );
}

void showDiscussionNavigationResult<S>({
  required BuildContext context,
  required DiscussionNavigation<S> navigation,
  required bool replies,
  required bool cleared,
}) {
  final route = ModalRoute.of(context);
  final revision = navigation.revision;
  bool active() =>
      context.mounted &&
      route?.isCurrent != false &&
      navigation.revision == revision;
  Future<void> returnToPrevious() async {
    if (!active()) return;
    try {
      await navigation.returnToPrevious(active: active);
    } on Object catch (error) {
      if (!active()) return;
      final failure = mapApplicationFailure(error, '返回失败，请重试。');
      if (failure.httpStatus == 404) navigation.forgetPrevious();
      if (!context.mounted) return;
      showWenyouSnackBar(
        context,
        failure.userMessage,
        tone: WenyouSnackBarTone.error,
        actionLabel: navigation.canReturn ? '重试' : null,
        onAction: navigation.canReturn ? returnToPrevious : null,
      );
    }
  }

  showWenyouSnackBar(
    context,
    cleared ? '已取消发言者筛选并定位。' : '已定位到目标${replies ? '回复' : '楼层'}。',
    actionLabel: navigation.canReturn ? '回到刚才' : null,
    onAction: navigation.canReturn ? returnToPrevious : null,
  );
}
