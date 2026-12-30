import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';

@immutable
class WenyouThemeTokens extends ThemeExtension<WenyouThemeTokens> {
  const WenyouThemeTokens({
    required this.brandSurface,
    required this.brandForeground,
    required this.onBrandSurface,
    required this.actionSurface,
    required this.onActionSurface,
    required this.background,
    required this.panel,
    required this.softPanel,
    required this.border,
    required this.input,
    required this.text,
    required this.mutedText,
    required this.accentedBackground,
    required this.onAccentedBackground,
    required this.secondary,
    required this.onSecondary,
    required this.focus,
    required this.like,
    required this.bookmark,
    required this.destructive,
    required this.onDestructive,
    required this.destructiveSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.imageViewerBackground,
    required this.onImageViewerBackground,
    required this.space4,
    required this.space8,
    required this.space12,
    required this.space16,
    required this.space20,
    required this.space24,
    required this.space32,
    required this.radiusCompact,
    required this.radiusCard,
    required this.radiusControl,
    required this.radiusPanel,
    required this.radiusPill,
    required this.cardGap,
    required this.minimumTouchTarget,
    required this.compactHorizontalPadding,
    required this.regularHorizontalPadding,
    required this.regularHorizontalPaddingFrom,
    required this.pageContentMaxWidth,
    required this.wideContainerMaxWidth,
    required this.feedbackDuration,
  });

  static const light = WenyouThemeTokens(
    brandSurface: WenyouFoundationPalette.primary,
    brandForeground: WenyouFoundationPalette.brandStrong,
    onBrandSurface: WenyouFoundationPalette.onPrimary,
    actionSurface: WenyouFoundationPalette.actionPrimary,
    onActionSurface: WenyouFoundationPalette.onActionPrimary,
    background: WenyouFoundationPalette.background,
    panel: WenyouFoundationPalette.surface,
    softPanel: WenyouFoundationPalette.muted,
    border: WenyouFoundationPalette.border,
    input: WenyouFoundationPalette.input,
    text: WenyouFoundationPalette.foreground,
    mutedText: WenyouFoundationPalette.mutedForeground,
    accentedBackground: WenyouFoundationPalette.accent,
    onAccentedBackground: WenyouFoundationPalette.onAccent,
    secondary: WenyouFoundationPalette.secondary,
    onSecondary: WenyouFoundationPalette.onSecondary,
    focus: WenyouFoundationPalette.brandStrong,
    like: WenyouFoundationPalette.like,
    bookmark: WenyouFoundationPalette.bookmark,
    destructive: WenyouFoundationPalette.destructive,
    onDestructive: WenyouFoundationPalette.onDestructive,
    destructiveSoft: WenyouFoundationPalette.destructiveSoft,
    success: WenyouFoundationPalette.success,
    successSoft: WenyouFoundationPalette.successSoft,
    warning: WenyouFoundationPalette.warning,
    warningSoft: WenyouFoundationPalette.warningSoft,
    info: WenyouFoundationPalette.info,
    infoSoft: WenyouFoundationPalette.infoSoft,
    imageViewerBackground: WenyouFoundationPalette.foreground,
    onImageViewerBackground: WenyouFoundationPalette.surface,
    space4: WenyouFoundationMobile.space4,
    space8: WenyouFoundationMobile.space8,
    space12: WenyouFoundationMobile.space12,
    space16: WenyouFoundationMobile.space16,
    space20: WenyouFoundationMobile.space20,
    space24: WenyouFoundationMobile.space24,
    space32: WenyouFoundationMobile.space32,
    radiusCompact: WenyouFoundationMobile.radiusCompact,
    radiusCard: WenyouFoundationMobile.radiusCard,
    radiusControl: WenyouFoundationMobile.radiusControl,
    radiusPanel: WenyouFoundationMobile.radiusPanel,
    radiusPill: WenyouFoundationMobile.radiusPill,
    cardGap: WenyouCollectionContract.cardGap,
    minimumTouchTarget: WenyouFoundationMobile.minimumTouchTarget,
    compactHorizontalPadding: WenyouFoundationMobile.compactHorizontalPadding,
    regularHorizontalPadding: WenyouFoundationMobile.regularHorizontalPadding,
    regularHorizontalPaddingFrom:
        WenyouFoundationMobile.regularHorizontalPaddingFrom,
    pageContentMaxWidth: WenyouFoundationMobile.pageContentMaxWidth,
    wideContainerMaxWidth: WenyouFoundationMobile.wideContainerMaxWidth,
    feedbackDuration: WenyouFoundationMotion.fast,
  );

  static const dark = WenyouThemeTokens(
    brandSurface: WenyouFoundationDarkPalette.primary,
    brandForeground: WenyouFoundationDarkPalette.brandStrong,
    onBrandSurface: WenyouFoundationDarkPalette.onPrimary,
    actionSurface: WenyouFoundationDarkPalette.actionPrimary,
    onActionSurface: WenyouFoundationDarkPalette.onActionPrimary,
    background: WenyouFoundationDarkPalette.background,
    panel: WenyouFoundationDarkPalette.surface,
    softPanel: WenyouFoundationDarkPalette.muted,
    border: WenyouFoundationDarkPalette.border,
    input: WenyouFoundationDarkPalette.input,
    text: WenyouFoundationDarkPalette.foreground,
    mutedText: WenyouFoundationDarkPalette.mutedForeground,
    accentedBackground: WenyouFoundationDarkPalette.accent,
    onAccentedBackground: WenyouFoundationDarkPalette.onAccent,
    secondary: WenyouFoundationDarkPalette.secondary,
    onSecondary: WenyouFoundationDarkPalette.onSecondary,
    focus: WenyouFoundationDarkPalette.brandStrong,
    like: WenyouFoundationDarkPalette.like,
    bookmark: WenyouFoundationDarkPalette.bookmark,
    destructive: WenyouFoundationDarkPalette.destructive,
    onDestructive: WenyouFoundationDarkPalette.onDestructive,
    destructiveSoft: WenyouFoundationDarkPalette.destructiveSoft,
    success: WenyouFoundationDarkPalette.success,
    successSoft: WenyouFoundationDarkPalette.successSoft,
    warning: WenyouFoundationDarkPalette.warning,
    warningSoft: WenyouFoundationDarkPalette.warningSoft,
    info: WenyouFoundationDarkPalette.info,
    infoSoft: WenyouFoundationDarkPalette.infoSoft,
    imageViewerBackground: WenyouFoundationDarkPalette.background,
    onImageViewerBackground: WenyouFoundationDarkPalette.foreground,
    space4: WenyouFoundationMobile.space4,
    space8: WenyouFoundationMobile.space8,
    space12: WenyouFoundationMobile.space12,
    space16: WenyouFoundationMobile.space16,
    space20: WenyouFoundationMobile.space20,
    space24: WenyouFoundationMobile.space24,
    space32: WenyouFoundationMobile.space32,
    radiusCompact: WenyouFoundationMobile.radiusCompact,
    radiusCard: WenyouFoundationMobile.radiusCard,
    radiusControl: WenyouFoundationMobile.radiusControl,
    radiusPanel: WenyouFoundationMobile.radiusPanel,
    radiusPill: WenyouFoundationMobile.radiusPill,
    cardGap: WenyouCollectionContract.cardGap,
    minimumTouchTarget: WenyouFoundationMobile.minimumTouchTarget,
    compactHorizontalPadding: WenyouFoundationMobile.compactHorizontalPadding,
    regularHorizontalPadding: WenyouFoundationMobile.regularHorizontalPadding,
    regularHorizontalPaddingFrom:
        WenyouFoundationMobile.regularHorizontalPaddingFrom,
    pageContentMaxWidth: WenyouFoundationMobile.pageContentMaxWidth,
    wideContainerMaxWidth: WenyouFoundationMobile.wideContainerMaxWidth,
    feedbackDuration: WenyouFoundationMotion.fast,
  );

  final Color brandSurface;
  final Color brandForeground;
  final Color onBrandSurface;
  final Color actionSurface;
  final Color onActionSurface;
  final Color background;
  final Color panel;
  final Color softPanel;
  final Color border;
  final Color input;
  final Color text;
  final Color mutedText;
  final Color accentedBackground;
  final Color onAccentedBackground;
  final Color secondary;
  final Color onSecondary;
  final Color focus;
  final Color like;
  final Color bookmark;
  final Color destructive;
  final Color onDestructive;
  final Color destructiveSoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color imageViewerBackground;
  final Color onImageViewerBackground;

  final double space4;
  final double space8;
  final double space12;
  final double space16;
  final double space20;
  final double space24;
  final double space32;

  final double radiusCompact;
  final double radiusCard;
  final double radiusControl;
  final double radiusPanel;
  final double radiusPill;
  final double cardGap;
  final double minimumTouchTarget;
  final double compactHorizontalPadding;
  final double regularHorizontalPadding;
  final double regularHorizontalPaddingFrom;
  final double pageContentMaxWidth;
  final double wideContainerMaxWidth;
  final Duration feedbackDuration;

  @override
  WenyouThemeTokens copyWith({
    Color? brandSurface,
    Color? brandForeground,
    Color? onBrandSurface,
    Color? actionSurface,
    Color? onActionSurface,
    Color? background,
    Color? panel,
    Color? softPanel,
    Color? border,
    Color? input,
    Color? text,
    Color? mutedText,
    Color? accentedBackground,
    Color? onAccentedBackground,
    Color? secondary,
    Color? onSecondary,
    Color? focus,
    Color? like,
    Color? bookmark,
    Color? destructive,
    Color? onDestructive,
    Color? destructiveSoft,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    Color? imageViewerBackground,
    Color? onImageViewerBackground,
    double? space4,
    double? space8,
    double? space12,
    double? space16,
    double? space20,
    double? space24,
    double? space32,
    double? radiusCompact,
    double? radiusCard,
    double? radiusControl,
    double? radiusPanel,
    double? radiusPill,
    double? cardGap,
    double? minimumTouchTarget,
    double? compactHorizontalPadding,
    double? regularHorizontalPadding,
    double? regularHorizontalPaddingFrom,
    double? pageContentMaxWidth,
    double? wideContainerMaxWidth,
    Duration? feedbackDuration,
  }) {
    return WenyouThemeTokens(
      brandSurface: brandSurface ?? this.brandSurface,
      brandForeground: brandForeground ?? this.brandForeground,
      onBrandSurface: onBrandSurface ?? this.onBrandSurface,
      actionSurface: actionSurface ?? this.actionSurface,
      onActionSurface: onActionSurface ?? this.onActionSurface,
      background: background ?? this.background,
      panel: panel ?? this.panel,
      softPanel: softPanel ?? this.softPanel,
      border: border ?? this.border,
      input: input ?? this.input,
      text: text ?? this.text,
      mutedText: mutedText ?? this.mutedText,
      accentedBackground: accentedBackground ?? this.accentedBackground,
      onAccentedBackground: onAccentedBackground ?? this.onAccentedBackground,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      focus: focus ?? this.focus,
      like: like ?? this.like,
      bookmark: bookmark ?? this.bookmark,
      destructive: destructive ?? this.destructive,
      onDestructive: onDestructive ?? this.onDestructive,
      destructiveSoft: destructiveSoft ?? this.destructiveSoft,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      imageViewerBackground:
          imageViewerBackground ?? this.imageViewerBackground,
      onImageViewerBackground:
          onImageViewerBackground ?? this.onImageViewerBackground,
      space4: space4 ?? this.space4,
      space8: space8 ?? this.space8,
      space12: space12 ?? this.space12,
      space16: space16 ?? this.space16,
      space20: space20 ?? this.space20,
      space24: space24 ?? this.space24,
      space32: space32 ?? this.space32,
      radiusCompact: radiusCompact ?? this.radiusCompact,
      radiusCard: radiusCard ?? this.radiusCard,
      radiusControl: radiusControl ?? this.radiusControl,
      radiusPanel: radiusPanel ?? this.radiusPanel,
      radiusPill: radiusPill ?? this.radiusPill,
      cardGap: cardGap ?? this.cardGap,
      minimumTouchTarget: minimumTouchTarget ?? this.minimumTouchTarget,
      compactHorizontalPadding:
          compactHorizontalPadding ?? this.compactHorizontalPadding,
      regularHorizontalPadding:
          regularHorizontalPadding ?? this.regularHorizontalPadding,
      regularHorizontalPaddingFrom:
          regularHorizontalPaddingFrom ?? this.regularHorizontalPaddingFrom,
      pageContentMaxWidth: pageContentMaxWidth ?? this.pageContentMaxWidth,
      wideContainerMaxWidth:
          wideContainerMaxWidth ?? this.wideContainerMaxWidth,
      feedbackDuration: feedbackDuration ?? this.feedbackDuration,
    );
  }

  @override
  WenyouThemeTokens lerp(covariant WenyouThemeTokens? other, double t) {
    if (other == null) return this;
    return WenyouThemeTokens(
      brandSurface: Color.lerp(brandSurface, other.brandSurface, t)!,
      brandForeground: Color.lerp(brandForeground, other.brandForeground, t)!,
      onBrandSurface: Color.lerp(onBrandSurface, other.onBrandSurface, t)!,
      actionSurface: Color.lerp(actionSurface, other.actionSurface, t)!,
      onActionSurface: Color.lerp(onActionSurface, other.onActionSurface, t)!,
      background: Color.lerp(background, other.background, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      softPanel: Color.lerp(softPanel, other.softPanel, t)!,
      border: Color.lerp(border, other.border, t)!,
      input: Color.lerp(input, other.input, t)!,
      text: Color.lerp(text, other.text, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      accentedBackground: Color.lerp(
        accentedBackground,
        other.accentedBackground,
        t,
      )!,
      onAccentedBackground: Color.lerp(
        onAccentedBackground,
        other.onAccentedBackground,
        t,
      )!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      like: Color.lerp(like, other.like, t)!,
      bookmark: Color.lerp(bookmark, other.bookmark, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
      onDestructive: Color.lerp(onDestructive, other.onDestructive, t)!,
      destructiveSoft: Color.lerp(destructiveSoft, other.destructiveSoft, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      imageViewerBackground: Color.lerp(
        imageViewerBackground,
        other.imageViewerBackground,
        t,
      )!,
      onImageViewerBackground: Color.lerp(
        onImageViewerBackground,
        other.onImageViewerBackground,
        t,
      )!,
      space4: _lerpDouble(space4, other.space4, t),
      space8: _lerpDouble(space8, other.space8, t),
      space12: _lerpDouble(space12, other.space12, t),
      space16: _lerpDouble(space16, other.space16, t),
      space20: _lerpDouble(space20, other.space20, t),
      space24: _lerpDouble(space24, other.space24, t),
      space32: _lerpDouble(space32, other.space32, t),
      radiusCompact: _lerpDouble(radiusCompact, other.radiusCompact, t),
      radiusCard: _lerpDouble(radiusCard, other.radiusCard, t),
      radiusControl: _lerpDouble(radiusControl, other.radiusControl, t),
      radiusPanel: _lerpDouble(radiusPanel, other.radiusPanel, t),
      radiusPill: _lerpDouble(radiusPill, other.radiusPill, t),
      cardGap: _lerpDouble(cardGap, other.cardGap, t),
      minimumTouchTarget: _lerpDouble(
        minimumTouchTarget,
        other.minimumTouchTarget,
        t,
      ),
      compactHorizontalPadding: _lerpDouble(
        compactHorizontalPadding,
        other.compactHorizontalPadding,
        t,
      ),
      regularHorizontalPadding: _lerpDouble(
        regularHorizontalPadding,
        other.regularHorizontalPadding,
        t,
      ),
      regularHorizontalPaddingFrom: _lerpDouble(
        regularHorizontalPaddingFrom,
        other.regularHorizontalPaddingFrom,
        t,
      ),
      pageContentMaxWidth: _lerpDouble(
        pageContentMaxWidth,
        other.pageContentMaxWidth,
        t,
      ),
      wideContainerMaxWidth: _lerpDouble(
        wideContainerMaxWidth,
        other.wideContainerMaxWidth,
        t,
      ),
      feedbackDuration: t < 0.5 ? feedbackDuration : other.feedbackDuration,
    );
  }
}

extension WenyouThemeContext on BuildContext {
  /// 夜间信息流略提亮卡片底色，保留主题边框和正文对比。
  Color get wenyouFeedSurface {
    final tokens = wenyouTokens;
    return Theme.of(this).brightness == Brightness.dark
        ? Color.lerp(tokens.panel, tokens.softPanel, 0.6)!
        : tokens.panel;
  }

  WenyouThemeTokens get wenyouTokens =>
      Theme.of(this).extension<WenyouThemeTokens>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? WenyouThemeTokens.dark
          : WenyouThemeTokens.light);
}

double _lerpDouble(double begin, double end, double t) {
  return begin + (end - begin) * t;
}
