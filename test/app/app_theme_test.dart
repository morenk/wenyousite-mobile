import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_theme.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    test('按钮区分按下、聚焦与禁用，抽屉把手保留拖动提示 ${theme.brightness}', () {
      final tokens = theme.extension<WenyouThemeTokens>()!;
      for (final style in [
        theme.filledButtonTheme.style!,
        theme.outlinedButtonTheme.style!,
        theme.textButtonTheme.style!,
        theme.iconButtonTheme.style!,
      ]) {
        final overlay = style.overlayColor!;
        expect(
          overlay.resolve({WidgetState.pressed}),
          isNot(overlay.resolve({})),
        );
        expect(overlay.resolve({WidgetState.focused}), isNotNull);
        expect(
          overlay.resolve({WidgetState.disabled, WidgetState.pressed}),
          isNull,
        );
        expect(
          style.foregroundColor!.resolve({WidgetState.disabled}),
          tokens.mutedText,
        );
      }
      final handle = theme.bottomSheetTheme.dragHandleColor!;
      expect(
        WidgetStateProperty.resolveAs(handle, {WidgetState.pressed}),
        tokens.brandForeground,
      );
      expect(
        theme.outlinedButtonTheme.style!.side!.resolve({
          WidgetState.focused,
        })?.color,
        tokens.focus,
      );
    });
  }

  test('移动主题完整映射 Foundation 核心 Token', () {
    const tokens = WenyouThemeTokens.light;

    expect(WenyouFoundationVersion.value, '7.6.1');
    expect(WenyouFoundationVersion.schema, 3);
    expect(WenyouFoundationMobile.radiusCard, 10);
    expect(WenyouCollectionContract.cardGap, 8);
    expect(WenyouEditorContract.surfaces, [
      'page',
      'expandableSheet',
      'inline',
    ]);
    expect(
      WenyouEditorContract.keyboardToolbarPlacement,
      'above-keyboard-dock',
    );
    expect(WenyouEditorContract.morePresentation, 'inline');
    expect(WenyouCollectionContract.fillAvailableWidth, isTrue);
    expect(WenyouCollectionContract.contentSizedExceptions, contains('badge'));
    expect(
      WenyouCollectionContract.mobileDomainLayoutExceptions['moments-feed'],
      'two-column-waterfall',
    );
    expect(
      WenyouEditorContract.mobileRenderingExceptions,
      contains('inline-code-padding-uses-flutter-quill-native-bounds'),
    );
    expect(WenyouControlContract.minimumTarget, 48);
    expect(WenyouLevelContract.resolve(4)?.id, 'rose');
    expect(tokens.brandSurface, WenyouFoundationPalette.primary);
    expect(tokens.brandForeground, WenyouFoundationPalette.brandStrong);
    expect(tokens.onBrandSurface, WenyouFoundationPalette.onPrimary);
    expect(tokens.actionSurface, WenyouFoundationPalette.actionPrimary);
    expect(tokens.onActionSurface, WenyouFoundationPalette.onActionPrimary);
    expect(tokens.background, WenyouFoundationPalette.background);
    expect(tokens.panel, WenyouFoundationPalette.surface);
    expect(tokens.softPanel, WenyouFoundationPalette.muted);
    expect(tokens.border, WenyouFoundationPalette.border);
    expect(tokens.input, WenyouFoundationPalette.input);
    expect(tokens.text, WenyouFoundationPalette.foreground);
    expect(tokens.mutedText, WenyouFoundationPalette.mutedForeground);
    expect(tokens.accentedBackground, WenyouFoundationPalette.accent);
    expect(tokens.onAccentedBackground, WenyouFoundationPalette.onAccent);
    expect(tokens.secondary, WenyouFoundationPalette.secondary);
    expect(tokens.onSecondary, WenyouFoundationPalette.onSecondary);
    expect(tokens.focus, WenyouFoundationPalette.brandStrong);
    expect([
      tokens.space4,
      tokens.space8,
      tokens.space12,
      tokens.space16,
      tokens.space20,
      tokens.space24,
      tokens.space32,
    ], WenyouFoundationMobile.spacing);
    expect(
      [tokens.radiusCompact, tokens.radiusControl, tokens.radiusPanel],
      [
        WenyouFoundationMobile.radiusCompact,
        WenyouFoundationMobile.radiusControl,
        WenyouFoundationMobile.radiusPanel,
      ],
    );
    expect(tokens.radiusCard, WenyouFoundationMobile.radiusCard);
    expect(WenyouFoundationMobile.radiusUsage['accountSection'], 'card');
    expect(WenyouFoundationMobile.radiusUsage['button'], 'control');
    expect(WenyouFoundationMobile.radiusUsage['dialog'], 'panel');
    expect(tokens.cardGap, WenyouCollectionContract.cardGap);
    expect(
      tokens.minimumTouchTarget,
      WenyouFoundationMobile.minimumTouchTarget,
    );
    expect(
      tokens.compactHorizontalPadding,
      WenyouFoundationMobile.compactHorizontalPadding,
    );
    expect(
      tokens.regularHorizontalPadding,
      WenyouFoundationMobile.regularHorizontalPadding,
    );
    expect(
      tokens.regularHorizontalPaddingFrom,
      WenyouFoundationMobile.regularHorizontalPaddingFrom,
    );
    expect(
      tokens.pageContentMaxWidth,
      WenyouFoundationMobile.pageContentMaxWidth,
    );
    expect(
      tokens.wideContainerMaxWidth,
      WenyouFoundationMobile.wideContainerMaxWidth,
    );
    expect(tokens.feedbackDuration, WenyouFoundationMotion.fast);
  });

  test('明暗主题按语义设置控件、卡片和浮层圆角', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final tokens = theme.extension<WenyouThemeTokens>()!;
      BorderRadius radius(ShapeBorder shape) =>
          (shape as RoundedRectangleBorder).borderRadius as BorderRadius;

      expect(
        radius(theme.cardTheme.shape!),
        BorderRadius.circular(tokens.radiusCard),
      );
      expect(
        radius(theme.filledButtonTheme.style!.shape!.resolve({})!),
        BorderRadius.circular(tokens.radiusControl),
      );
      expect(
        radius(theme.outlinedButtonTheme.style!.shape!.resolve({})!),
        BorderRadius.circular(tokens.radiusControl),
      );
      expect(
        radius(theme.textButtonTheme.style!.shape!.resolve({})!),
        BorderRadius.circular(tokens.radiusControl),
      );
      expect(
        radius(theme.chipTheme.shape!),
        BorderRadius.circular(tokens.radiusControl),
      );
      expect(
        (theme.inputDecorationTheme.border! as OutlineInputBorder).borderRadius,
        BorderRadius.circular(tokens.radiusControl),
      );
      expect(
        radius(theme.dialogTheme.shape!),
        BorderRadius.circular(tokens.radiusPanel),
      );
      expect(
        radius(theme.popupMenuTheme.shape!),
        BorderRadius.circular(tokens.radiusPanel),
      );
      expect(
        radius(theme.snackBarTheme.shape!),
        BorderRadius.circular(tokens.radiusPanel),
      );
      expect(
        (theme.bottomSheetTheme.shape! as RoundedRectangleBorder).borderRadius,
        BorderRadius.vertical(top: Radius.circular(tokens.radiusPanel)),
      );
      expect(tokens.minimumTouchTarget, greaterThanOrEqualTo(48));
    }
  });

  test('所有可用作文字或图标前景的语义色满足普通文字 AA 对比度', () {
    for (final tokens in [WenyouThemeTokens.light, WenyouThemeTokens.dark]) {
      expect(
        _contrastRatio(tokens.brandSurface, tokens.onBrandSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.actionSurface, tokens.onActionSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.panel, tokens.brandForeground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.accentedBackground, tokens.onAccentedBackground),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.panel, tokens.text),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.panel, tokens.mutedText),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.panel, tokens.focus),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  test('黑夜主题完整映射 Foundation 深色语义 Token', () {
    const tokens = WenyouThemeTokens.dark;

    expect(tokens.background, WenyouFoundationDarkPalette.background);
    expect(tokens.panel, WenyouFoundationDarkPalette.surface);
    expect(tokens.softPanel, WenyouFoundationDarkPalette.muted);
    expect(tokens.border, WenyouFoundationDarkPalette.border);
    expect(tokens.input, WenyouFoundationDarkPalette.input);
    expect(tokens.text, WenyouFoundationDarkPalette.foreground);
    expect(tokens.mutedText, WenyouFoundationDarkPalette.mutedForeground);
    expect(tokens.brandSurface, WenyouFoundationDarkPalette.primary);
    expect(tokens.onBrandSurface, WenyouFoundationDarkPalette.onPrimary);
    expect(tokens.actionSurface, WenyouFoundationDarkPalette.actionPrimary);
    expect(tokens.onActionSurface, WenyouFoundationDarkPalette.onActionPrimary);
    expect(tokens.destructive, WenyouFoundationDarkPalette.destructive);
    expect(tokens.successSoft, WenyouFoundationDarkPalette.successSoft);
    expect(tokens.warningSoft, WenyouFoundationDarkPalette.warningSoft);
    expect(tokens.infoSoft, WenyouFoundationDarkPalette.infoSoft);
  });

  test('主题注册 Foundation 色板、系统字体角色与最小触控高度', () {
    final theme = AppTheme.light;
    final tokens = theme.extension<WenyouThemeTokens>();
    final filledMinimum = theme.filledButtonTheme.style!.minimumSize!.resolve(
      {},
    );
    final textMinimum = theme.textButtonTheme.style!.minimumSize!.resolve({});
    final segmentedMinimum = theme.segmentedButtonTheme.style!.minimumSize!
        .resolve({});

    expect(tokens, isNotNull);
    expect(theme.colorScheme.primary, WenyouThemeTokens.light.actionSurface);
    expect(
      theme.colorScheme.onPrimary,
      WenyouThemeTokens.light.onActionSurface,
    );
    expect(
      theme.colorScheme.primaryContainer,
      WenyouThemeTokens.light.brandSurface,
    );
    expect(
      theme.colorScheme.onPrimaryContainer,
      WenyouThemeTokens.light.onBrandSurface,
    );
    expect(theme.colorScheme.secondary, WenyouFoundationPalette.secondary);
    expect(theme.colorScheme.error, WenyouFoundationPalette.destructive);
    final platformFamily = ThemeData.light().textTheme.bodyLarge!.fontFamily;
    for (final style in [
      theme.textTheme.bodyLarge!,
      theme.textTheme.titleLarge!,
      theme.textTheme.wenyouPageTitle,
      theme.textTheme.wenyouSectionTitle,
      theme.textTheme.wenyouListTitle,
      theme.textTheme.wenyouOverlayTitle,
      theme.textTheme.wenyouStatusTitle,
      theme.appBarTheme.titleTextStyle!,
      theme.textTheme.labelSmall!,
    ]) {
      expect(style.fontFamily, platformFamily);
      expect(style.fontFamilyFallback, isNull);
    }
    expect(filledMinimum!.height, 48);
    expect(textMinimum!.height, 48);
    expect(segmentedMinimum!.height, 48);
    expect(filledMinimum.width, 0);
    expect(
      theme.chipTheme.selectedColor,
      WenyouThemeTokens.light.accentedBackground,
    );
    expect(
      theme.listTileTheme.minVerticalPadding,
      WenyouThemeTokens.light.space12,
    );
    expect(
      theme.badgeTheme.backgroundColor,
      WenyouThemeTokens.light.brandForeground,
    );
    expect(
      theme.dialogTheme.elevation,
      WenyouOverlayContract.elevation['popup'],
    );
    expect(
      theme.bottomSheetTheme.modalElevation,
      WenyouOverlayContract.elevation['floating'],
    );
    expect(
      theme.popupMenuTheme.elevation,
      WenyouOverlayContract.elevation['popup'],
    );
    final androidTransition =
        theme.pageTransitionsTheme.builders[TargetPlatform.android];
    expect(androidTransition, isA<WenyouPageTransitionsBuilder>());
  });

  test('语义字阶完整锁定 Foundation 移动端排版', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final text = theme.textTheme;
      final platformFamily =
          (theme.brightness == Brightness.dark
                  ? ThemeData.dark()
                  : ThemeData.light())
              .textTheme
              .bodyLarge!
              .fontFamily;
      _expectTextRole(
        text.wenyouPageTitle,
        role: 'pageTitle',
        familyRole: 'display',
      );
      _expectTextRole(
        text.wenyouSectionTitle,
        role: 'sectionTitle',
        familyRole: 'display',
      );
      _expectTextRole(
        text.wenyouSubsectionTitle,
        role: 'subsectionTitle',
        familyRole: 'display',
      );
      _expectTextRole(text.wenyouBody, role: 'body');
      _expectTextRole(text.wenyouCompactBody, role: 'compactBody');
      _expectTextRole(text.wenyouLabel, role: 'label');
      _expectTextRole(text.wenyouCaption, role: 'caption');
      _expectTextRole(text.wenyouReadingBody, role: 'reading');

      expect(text.wenyouListTitle.fontSize, 18);
      expect(text.wenyouListTitle.fontFamily, platformFamily);
      expect(text.wenyouListTitle.fontWeight, FontWeight.w600);
      expect(text.wenyouRowTitle.fontSize, 16);
      expect(text.wenyouRowTitle.fontFamily, platformFamily);
      expect(text.wenyouRowTitle.fontWeight, FontWeight.w600);
      expect(text.wenyouCompactTitle.fontSize, 14);
      expect(text.wenyouCompactTitle.fontWeight, FontWeight.w600);
      expect(text.wenyouUtilityCaption.fontFamily, platformFamily);
      expect(
        text.wenyouUtilityCaption.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(text.wenyouUtilityCaption.fontSize, 12);
      expect(text.wenyouMetricValue.fontFamily, platformFamily);
      expect(
        text.wenyouMetricValue.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(text.wenyouMetricValue.fontSize, 22);
      expect(text.wenyouMetricValue.fontWeight, FontWeight.w700);
    }
  });

  test('Material 字体槽位只映射到 Foundation 字阶', () {
    final text = AppTheme.light.textTheme;
    expect(
      [
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
      ].map((style) => style!.fontSize),
      everyElement(22),
    );
    expect(text.headlineMedium!.fontSize, 18);
    expect(text.headlineSmall!.fontSize, 16);
    expect(text.titleLarge!.fontSize, 18);
    expect(text.titleMedium!.fontSize, 16);
    expect(text.titleSmall!.fontSize, 14);
    expect(text.bodyLarge!.fontSize, 16);
    expect(text.bodyMedium!.fontSize, 14);
    expect(text.bodySmall!.fontSize, 12);
    expect(text.labelLarge!.fontSize, 14);
    expect(text.labelMedium!.fontSize, 12);
    expect(text.labelSmall!.fontSize, 12);
  });

  test('亮色与黑夜 ThemeData 分别注册正确亮度和语义操作色', () {
    for (final (theme, tokens, brightness) in [
      (AppTheme.light, WenyouThemeTokens.light, Brightness.light),
      (AppTheme.dark, WenyouThemeTokens.dark, Brightness.dark),
    ]) {
      expect(theme.brightness, brightness);
      expect(theme.extension<WenyouThemeTokens>(), same(tokens));
      expect(theme.colorScheme.primary, tokens.actionSurface);
      expect(theme.colorScheme.onPrimary, tokens.onActionSurface);
      expect(theme.colorScheme.primaryContainer, tokens.brandSurface);
      expect(theme.colorScheme.onPrimaryContainer, tokens.onBrandSurface);
      expect(theme.scaffoldBackgroundColor, tokens.background);
    }
  });

  test('亮色与黑夜 ThemeData 使用稳定实例避免应用根重复构造', () {
    expect(AppTheme.light, same(AppTheme.light));
    expect(AppTheme.dark, same(AppTheme.dark));
  });
}

void _expectTextRole(
  TextStyle style, {
  required String role,
  String familyRole = 'body',
}) {
  expect(WenyouFoundationTypography.mobileFamilies[role], familyRole);
  expect(style.fontFamilyFallback, isNull);
  expect(style.fontSize, WenyouFoundationTypography.mobileSizes[role]);
  expect(style.height, WenyouFoundationTypography.mobileLineHeights[role]);
  final weight = WenyouFoundationTypography.mobileWeights[role]!;
  expect(style.fontWeight, FontWeight.values[(weight ~/ 100) - 1]);
}

double _contrastRatio(Color first, Color second) {
  final lighter = first.computeLuminance() > second.computeLuminance()
      ? first
      : second;
  final darker = identical(lighter, first) ? second : first;
  return (lighter.computeLuminance() + 0.05) /
      (darker.computeLuminance() + 0.05);
}
