import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';

abstract final class AppTheme {
  static final ThemeData light = _build(
    brightness: Brightness.light,
    tokens: WenyouThemeTokens.light,
  );

  static final ThemeData dark = _build(
    brightness: Brightness.dark,
    tokens: WenyouThemeTokens.dark,
  );

  static final ThemeData lightReduced = _build(
    brightness: Brightness.light,
    tokens: WenyouThemeTokens.light,
    reduced: true,
  );
  static final ThemeData darkReduced = _build(
    brightness: Brightness.dark,
    tokens: WenyouThemeTokens.dark,
    reduced: true,
  );

  static ThemeData _build({
    required Brightness brightness,
    required WenyouThemeTokens tokens,
    bool reduced = false,
  }) {
    final feedback = reduced ? Duration.zero : tokens.feedbackDuration;
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: tokens.actionSurface,
          brightness: brightness,
          surface: tokens.panel,
        ).copyWith(
          primary: tokens.actionSurface,
          onPrimary: tokens.onActionSurface,
          primaryContainer: tokens.brandSurface,
          onPrimaryContainer: tokens.onBrandSurface,
          secondary: tokens.secondary,
          onSecondary: tokens.onSecondary,
          secondaryContainer: tokens.infoSoft,
          onSecondaryContainer: tokens.info,
          tertiary: tokens.brandForeground,
          onTertiary: tokens.panel,
          tertiaryContainer: tokens.accentedBackground,
          onTertiaryContainer: tokens.onAccentedBackground,
          surface: tokens.panel,
          onSurface: tokens.text,
          surfaceDim: tokens.background,
          surfaceBright: tokens.panel,
          surfaceContainerLowest: tokens.background,
          surfaceContainerLow: tokens.panel,
          surfaceContainer: tokens.softPanel,
          surfaceContainerHigh: tokens.softPanel,
          surfaceContainerHighest: tokens.accentedBackground,
          onSurfaceVariant: tokens.mutedText,
          outline: tokens.input,
          outlineVariant: tokens.border,
          inverseSurface: tokens.text,
          onInverseSurface: tokens.panel,
          inversePrimary: tokens.brandSurface,
          error: tokens.destructive,
          onError: tokens.onDestructive,
          errorContainer: tokens.destructiveSoft,
          onErrorContainer: tokens.destructive,
        );
    final baseTextTheme =
        (brightness == Brightness.dark ? ThemeData.dark() : ThemeData.light())
            .textTheme
            .apply(bodyColor: tokens.text, displayColor: tokens.text);
    final pageTitle = wenyouFoundationTypeStyle(
      baseTextTheme.displayLarge!,
      'pageTitle',
    );
    final sectionTitle = wenyouFoundationTypeStyle(
      baseTextTheme.headlineMedium!,
      'sectionTitle',
    );
    final subsectionTitle = wenyouFoundationTypeStyle(
      baseTextTheme.headlineSmall!,
      'subsectionTitle',
    );
    final body = wenyouFoundationTypeStyle(baseTextTheme.bodyLarge!, 'body');
    final compactBody = wenyouFoundationTypeStyle(
      baseTextTheme.bodyMedium!,
      'compactBody',
    );
    final label = wenyouFoundationTypeStyle(baseTextTheme.labelLarge!, 'label');
    final caption = wenyouFoundationTypeStyle(
      baseTextTheme.bodySmall!,
      'caption',
      color: tokens.mutedText,
    );
    final textTheme = baseTextTheme.copyWith(
      displayLarge: pageTitle,
      displayMedium: pageTitle,
      displaySmall: pageTitle,
      headlineLarge: pageTitle,
      headlineMedium: sectionTitle,
      headlineSmall: subsectionTitle,
      titleLarge: wenyouFoundationTypeStyle(
        baseTextTheme.titleLarge!,
        'sectionTitle',
        fontWeight: FontWeight.w600,
      ),
      titleMedium: wenyouFoundationTypeStyle(
        baseTextTheme.titleMedium!,
        'subsectionTitle',
        fontWeight: FontWeight.w600,
      ),
      titleSmall: wenyouFoundationTypeStyle(
        baseTextTheme.titleSmall!,
        'compactBody',
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: body,
      bodyMedium: compactBody,
      bodySmall: caption,
      labelLarge: label,
      labelMedium: wenyouFoundationTypeStyle(
        baseTextTheme.labelMedium!,
        'caption',
        fontWeight: FontWeight.w500,
        color: tokens.mutedText,
      ),
      labelSmall: caption,
    );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(tokens.radiusControl),
    );
    final controlSize = Size(0, tokens.minimumTouchTarget);

    final secondaryForeground = WidgetStateProperty.resolveWith<Color?>((
      states,
    ) {
      if (states.contains(WidgetState.disabled)) return tokens.mutedText;
      if (states.contains(WidgetState.focused)) return tokens.focus;
      return tokens.text;
    });
    WidgetStateProperty<Color?> interaction(Color ink) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return null;
          if (states.contains(WidgetState.pressed)) {
            return ink.withValues(alpha: 0.18);
          }
          if (states.contains(WidgetState.focused)) {
            return ink.withValues(alpha: 0.14);
          }
          if (states.contains(WidgetState.hovered)) {
            return ink.withValues(alpha: 0.08);
          }
          return null;
        });
    final secondaryInteraction = interaction(tokens.focus);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
      extensions: [tokens],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: WenyouPageTransitionsBuilder()},
      ),
      scaffoldBackgroundColor: tokens.background,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      focusColor: tokens.focus,
      hoverColor: tokens.accentedBackground,
      splashColor: tokens.accentedBackground,
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.background.withValues(alpha: 0.94),
        foregroundColor: tokens.text,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.wenyouSectionTitle,
      ),
      cardTheme: CardThemeData(
        color: tokens.panel,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusCard),
          side: BorderSide(color: tokens.border),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.actionSurface,
        foregroundColor: tokens.onActionSurface,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusControl),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          overlayColor: interaction(tokens.onActionSurface),
          minimumSize: WidgetStatePropertyAll(controlSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          shape: WidgetStatePropertyAll(controlShape),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? tokens.border
                : tokens.actionSurface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? tokens.mutedText
                : tokens.onActionSurface,
          ),
          textStyle: WidgetStatePropertyAll(textTheme.wenyouLabel),
          animationDuration: feedback,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(controlSize),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          shape: WidgetStatePropertyAll(controlShape),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? BorderSide(color: tokens.focus, width: 2)
                : BorderSide(color: tokens.border),
          ),
          foregroundColor: secondaryForeground,
          overlayColor: secondaryInteraction,
          animationDuration: feedback,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(controlSize),
          shape: WidgetStatePropertyAll(controlShape),
          foregroundColor: secondaryForeground,
          overlayColor: secondaryInteraction,
          textStyle: WidgetStatePropertyAll(textTheme.wenyouLabel),
          animationDuration: feedback,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(
            Size.square(tokens.minimumTouchTarget),
          ),
          foregroundColor: secondaryForeground,
          overlayColor: secondaryInteraction,
          animationDuration: feedback,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.panel,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: textTheme.wenyouCompactBody.copyWith(
          color: tokens.mutedText,
        ),
        helperStyle: textTheme.wenyouCaption,
        prefixIconColor: tokens.mutedText,
        suffixIconColor: tokens.mutedText,
        border: _inputBorder(tokens.border, tokens.radiusControl),
        enabledBorder: _inputBorder(tokens.border, tokens.radiusControl),
        disabledBorder: _inputBorder(
          tokens.border.withValues(alpha: 0.72),
          tokens.radiusControl,
        ),
        focusedBorder: _inputBorder(
          tokens.focus,
          tokens.radiusControl,
          width: 2,
        ),
        errorBorder: _inputBorder(colorScheme.error, tokens.radiusControl),
        focusedErrorBorder: _inputBorder(
          colorScheme.error,
          tokens.radiusControl,
          width: 2,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(controlSize),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: tokens.space12),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? tokens.brandForeground
                : tokens.mutedText,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? tokens.accentedBackground
                : tokens.panel,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: tokens.border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusControl),
            ),
          ),
          animationDuration: feedback,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.panel,
        selectedColor: tokens.accentedBackground,
        disabledColor: tokens.softPanel,
        side: BorderSide(color: tokens.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusControl),
        ),
        padding: EdgeInsets.symmetric(horizontal: tokens.space8),
        labelStyle: textTheme.wenyouLabel.copyWith(color: tokens.text),
        secondaryLabelStyle: textTheme.wenyouLabel.copyWith(
          color: tokens.brandForeground,
        ),
      ),
      listTileTheme: ListTileThemeData(
        minVerticalPadding: tokens.space12,
        contentPadding: EdgeInsets.symmetric(horizontal: tokens.space16),
        iconColor: tokens.mutedText,
        textColor: tokens.text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusCompact),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: tokens.brandForeground,
        textColor: tokens.panel,
        textStyle: textTheme.wenyouUtilityCaption.copyWith(
          fontWeight: FontWeight.w700,
        ),
        padding: EdgeInsets.symmetric(horizontal: tokens.space4),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.panel,
        indicatorColor: tokens.accentedBackground,
        height: 68,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.wenyouCaption.copyWith(
            color: states.contains(WidgetState.selected)
                ? tokens.text
                : tokens.mutedText,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? tokens.brandForeground
                : tokens.mutedText,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.panel,
        elevation: WenyouOverlayContract.elevation['popup'],
        titleTextStyle: textTheme.wenyouOverlayTitle,
        contentTextStyle: textTheme.wenyouBody,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusPanel),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        dragHandleSize: Size(tokens.space32, tokens.space4),
        dragHandleColor: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.pressed) ||
                  states.contains(WidgetState.hovered)
              ? tokens.brandForeground
              : tokens.mutedText,
        ),
        backgroundColor: tokens.panel,
        elevation: WenyouOverlayContract.elevation['floating'],
        modalElevation: WenyouOverlayContract.elevation['floating'],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.radiusPanel),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.panel,
        surfaceTintColor: Colors.transparent,
        shadowColor: colorScheme.shadow.withValues(alpha: 0.16),
        menuPadding: EdgeInsets.all(tokens.space4),
        textStyle: textTheme.wenyouCompactBody,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.wenyouCompactBody.copyWith(
            color: states.contains(WidgetState.disabled)
                ? tokens.mutedText
                : tokens.text,
          ),
        ),
        elevation: WenyouOverlayContract.elevation['popup'],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusPanel),
          side: BorderSide(color: tokens.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: tokens.panel,
        elevation: WenyouOverlayContract.elevation['floating'],
        insetPadding: EdgeInsets.all(tokens.space16),
        contentTextStyle: textTheme.wenyouCompactBody.copyWith(
          color: tokens.text,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusPanel),
          side: BorderSide(color: tokens.border),
        ),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(
    Color color,
    double radius, {
    double width = 1,
  }) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
