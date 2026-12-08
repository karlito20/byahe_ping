import 'package:material_ui/material_ui.dart';

abstract final class AppColors {
  static const primary = Color(0xFF7652D6);
  static const primaryDark = Color(0xFF5935B5);
  static const primaryLight = Color(0xFFA58AEF);
  static const background = Color(0xFFF8F7FC);
  static const surface = Color(0xFFFFFFFF);
  static const primaryText = Color(0xFF211B2D);
  static const secondaryText = Color(0xFF817B8C);
  static const border = Color(0xFFEAE6F1);
  static const error = Color(0xFFD9536F);
  static const success = Color(0xFF319B78);
}

abstract final class AppTheme {
  static ThemeData get light => _buildTheme(isDark: false);
  static ThemeData get dark => _buildTheme(isDark: true);

  static ThemeData _buildTheme({required bool isDark}) {
    final scheme = isDark
        ? const ColorScheme.dark(
            primary: AppColors.primaryLight,
            onPrimary: Color(0xFF21163D),
            primaryContainer: Color(0xFF39275F),
            onPrimaryContainer: Color(0xFFE9E0FF),
            secondary: AppColors.primaryLight,
            onSecondary: Color(0xFF21163D),
            surface: Color(0xFF211B2D),
            onSurface: Color(0xFFF4EFFA),
            onSurfaceVariant: Color(0xFFC1B8CC),
            outline: Color(0xFF51475F),
            error: Color(0xFFF27C91),
            surfaceContainerHighest: Color(0xFF302A3A),
          )
        : const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            primaryContainer: Color(0xFFEEE8FB),
            onPrimaryContainer: AppColors.primaryDark,
            secondary: AppColors.primaryDark,
            onSecondary: Colors.white,
            surface: AppColors.surface,
            onSurface: AppColors.primaryText,
            onSurfaceVariant: AppColors.secondaryText,
            outline: AppColors.border,
            error: AppColors.error,
            surfaceContainerHighest: AppColors.background,
          );
    final pageBackground = isDark
        ? const Color(0xFF17131F)
        : AppColors.background;
    final secondaryText = isDark
        ? const Color(0xFFC1B8CC)
        : AppColors.secondaryText;
    final border = scheme.outline;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: pageBackground,
      fontFamily: 'Inter',
      textTheme: _textTheme(scheme, secondaryText),
      appBarTheme: AppBarTheme(
        backgroundColor: pageBackground,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: _inter(
          20,
          FontWeight.w600,
          scheme.onSurface,
          height: 1.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(scheme.onPrimary),
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: WidgetStatePropertyAll(
            _interLabel(14, FontWeight.w600, height: 1.2),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(scheme.primary),
          minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: WidgetStatePropertyAll(
            _interLabel(14, FontWeight.w600, height: 1.2),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(scheme.primary),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          textStyle: WidgetStatePropertyAll(
            _interLabel(14, FontWeight.w600, height: 1.2),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: _inter(14, FontWeight.w400, secondaryText),
        labelStyle: _inter(14, FontWeight.w400, secondaryText),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.primary.withValues(alpha: 0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.primary : secondaryText,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return _inter(
            11,
            selected ? FontWeight.w600 : FontWeight.w500,
            selected ? scheme.primary : secondaryText,
            height: 1.1,
          );
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        titleTextStyle: _inter(20, FontWeight.w600, scheme.onSurface),
        contentTextStyle: _inter(
          14,
          FontWeight.w400,
          secondaryText,
          height: 1.4,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        modalBackgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF393244)
            : AppColors.primaryText,
        contentTextStyle: _inter(14, FontWeight.w500, Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.primary.withValues(alpha: 0.18),
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
        trackHeight: 4,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : secondaryText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStatePropertyAll(border),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      iconTheme: IconThemeData(color: secondaryText, size: 22),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme, Color secondaryText) {
    return TextTheme(
      displayLarge: _inter(30, FontWeight.w700, scheme.onSurface, height: 1.12),
      displayMedium: _inter(
        28,
        FontWeight.w700,
        scheme.onSurface,
        height: 1.14,
      ),
      displaySmall: _inter(26, FontWeight.w700, scheme.onSurface, height: 1.16),
      headlineLarge: _inter(
        24,
        FontWeight.w700,
        scheme.onSurface,
        height: 1.18,
      ),
      headlineMedium: _inter(
        22,
        FontWeight.w600,
        scheme.onSurface,
        height: 1.2,
      ),
      headlineSmall: _inter(
        20,
        FontWeight.w600,
        scheme.onSurface,
        height: 1.22,
      ),
      titleLarge: _inter(18, FontWeight.w600, scheme.onSurface, height: 1.25),
      titleMedium: _inter(16, FontWeight.w600, scheme.onSurface, height: 1.3),
      titleSmall: _inter(14, FontWeight.w600, scheme.onSurface, height: 1.3),
      bodyLarge: _inter(16, FontWeight.w400, scheme.onSurface, height: 1.45),
      bodyMedium: _inter(14, FontWeight.w400, secondaryText, height: 1.45),
      bodySmall: _inter(12, FontWeight.w400, secondaryText, height: 1.4),
      labelLarge: _inter(14, FontWeight.w600, scheme.onSurface, height: 1.2),
      labelMedium: _inter(12, FontWeight.w500, secondaryText, height: 1.2),
      labelSmall: _inter(11, FontWeight.w500, secondaryText, height: 1.2),
    );
  }

  static TextStyle _inter(
    double size,
    FontWeight weight,
    Color color, {
    double height = 1.3,
  }) {
    return TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
    );
  }

  static TextStyle _interLabel(
    double size,
    FontWeight weight, {
    double height = 1.3,
  }) {
    return TextStyle(
      fontFamily: 'Inter',
      fontSize: size,
      fontWeight: weight,
      height: height,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
    );
  }
}
