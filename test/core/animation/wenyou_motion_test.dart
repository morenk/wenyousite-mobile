import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('对话框与底部面板按距离过渡，减少动画时进退都即时完成 reduced=$reduced', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    TextButton(
                      onPressed: () => showWenyouConfirmationDialog(
                        context: context,
                        title: '清空筛选？',
                        confirmLabel: '确定',
                      ),
                      child: const Text('对话框'),
                    ),
                    TextButton(
                      onPressed: () => showWenyouSheet<void>(
                        context: context,
                        builder: (_) =>
                            const SizedBox(height: 320, child: Text('选择分组')),
                      ),
                      child: const Text('面板'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('对话框'));
      await tester.pump();
      final dialog = ModalRoute.of(tester.element(find.text('清空筛选？')))!;
      expect(
        dialog.transitionDuration,
        reduced ? Duration.zero : WenyouFoundationMotion.standard,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('面板'));
      await tester.pump();
      final title = find.text('选择分组');
      final sheet = ModalRoute.of(tester.element(title))!;
      expect(
        sheet.transitionDuration,
        reduced ? Duration.zero : WenyouFoundationMotion.slow,
      );
      expect(
        sheet.reverseTransitionDuration,
        reduced ? Duration.zero : WenyouFoundationMotion.standard,
      );
      final start = tester.getTopLeft(title).dy;
      await tester.pump(WenyouFoundationMotion.slow ~/ 2);
      final middle = tester.getTopLeft(title).dy;
      await tester.pumpAndSettle();
      final end = tester.getTopLeft(title).dy;
      if (reduced) {
        expect(start, end);
        expect(middle, end);
      } else {
        expect(middle, inExclusiveRange(end, (start + end) / 2));
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });
  }
}
