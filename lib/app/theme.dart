import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/fonts.dart';

/// Logo and splash background.
const brandColor = Color(0xFF4338CA);
const brandAccent = Color(0xFFFF7A59);

/// Clock and battery that can be read on the app's background.
SystemUiOverlayStyle systemBarStyle(Brightness brightness) =>
    brightness == Brightness.dark
    ? SystemUiOverlayStyle.light
    : SystemUiOverlayStyle.dark;

/// Neutral greys with blue controls, after Apple's system colours.
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final blue = Color(dark ? 0xFF0A84FF : 0xFF007AFF);
  final page = Color(dark ? 0xFF000000 : 0xFFF2F2F7);
  final card = Color(dark ? 0xFF1C1C1E : 0xFFFFFFFF);
  final field = Color(dark ? 0xFF2C2C2E : 0xFFE4E4EA);
  final separator = Color(dark ? 0xFF38383A : 0xFFD1D1D6);
  final label = Color(dark ? 0xFFFFFFFF : 0xFF000000);
  final secondaryLabel = Color(dark ? 0xFFAEAEB2 : 0xFF636366);
  final scheme = ColorScheme.fromSeed(seedColor: blue, brightness: brightness)
      .copyWith(
        primary: blue,
        onPrimary: Colors.white,
        secondaryContainer: blue.withValues(alpha: dark ? 0.28 : 0.14),
        onSecondaryContainer: blue,
        surface: page,
        onSurface: label,
        onSurfaceVariant: secondaryLabel,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: field,
        outline: secondaryLabel,
        outlineVariant: separator,
        surfaceTint: Colors.transparent,
      );
  final title = TextStyle(
    fontFamily: AppFonts.latin,
    fontFamilyFallback: AppFonts.fallback,
    color: label,
    fontSize: 22,
    fontWeight: FontWeight.w700,
  );
  final button = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  final menuShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );
  return ThemeData(
    fontFamily: AppFonts.latin,
    fontFamilyFallback: AppFonts.fallback,
    colorScheme: scheme,
    textTheme: _evenSpacing,
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      scrolledUnderElevation: 0,
      systemOverlayStyle: systemBarStyle(brightness),
      titleTextStyle: title,
      actionsIconTheme: IconThemeData(color: blue),
      iconTheme: IconThemeData(color: blue),
    ),
    dividerTheme: DividerThemeData(color: separator, thickness: 0.5, space: 1),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: button),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: button),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: separator),
    ),
    popupMenuTheme: PopupMenuThemeData(shape: menuShape, color: card),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(menuShape),
        backgroundColor: WidgetStatePropertyAll(card),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: blue,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: const StadiumBorder(),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      // An invisible icon keeps the thumb the same size when off.
      thumbIcon: const WidgetStatePropertyAll(
        Icon(Icons.circle, color: Colors.transparent),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFF34C759)
            : Color(dark ? 0xFF48484A : 0xFFE4E4EA),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      shape: menuShape,
      behavior: SnackBarBehavior.floating,
      width: 480,
    ),
  );
}

/// Material spaces letters widely; Inter needs none of that.
const _even = TextStyle(letterSpacing: 0);
const _evenSpacing = TextTheme(
  bodyLarge: _even,
  bodyMedium: _even,
  bodySmall: _even,
  labelLarge: _even,
  labelMedium: _even,
  labelSmall: _even,
  titleMedium: _even,
  titleSmall: _even,
);

/// Note colours. Stored by index, so only ever append to this list.
abstract final class NotePalette {
  static const colors = <(String, Color?)>[
    ('No colour', null),
    ('Red', Color(0xFFFF6B6B)),
    ('Orange', Color(0xFFFF9F43)),
    ('Yellow', Color(0xFFFFD93D)),
    ('Green', Color(0xFF4CD39B)),
    ('Blue', Color(0xFF4DA8FF)),
    ('Purple', Color(0xFFA97BFF)),
    ('Pink', Color(0xFFFF7EB6)),
    ('Teal', Color(0xFF2EC4C6)),
  ];

  static Color cardColor(ColorScheme scheme, int index) {
    final color = index > 0 && index < colors.length ? colors[index].$2 : null;
    if (color == null) return scheme.surfaceContainerLow;
    return Color.alphaBlend(color.withValues(alpha: 0.36), scheme.surface);
  }
}
