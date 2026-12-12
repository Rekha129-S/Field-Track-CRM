import 'package:flutter/material.dart';

/// Central design system for Fildo by OnTym.
///
/// The reference design language is a clean white canvas with a royal-blue
/// brand colour, soft rounded cards, subtle borders and modern typography.
///
/// NOTE: the public constant names are intentionally kept backwards compatible
/// (`emerald*`, `navy`, `slate*`, ...) because they are referenced by hundreds
/// of widgets across the app. Only their values and the derived [ThemeData]
/// have been refreshed.
class FtTheme {
  // --- Brand (royal blue) ---------------------------------------------------
  static const Color emerald = Color(0xFF2B59E0); // primary royal blue
  static const Color emeraldDark = Color(0xFF1E43B8);
  static const Color emeraldSoft = Color(0xFFE9F0FE);

  // --- Semantic -------------------------------------------------------------
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerSoft = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0EA5E9);
  static const Color infoSoft = Color(0xFFE0F2FE);
  static const Color violet = Color(0xFF7C5CE7);
  static const Color violetSoft = Color(0xFFEDE9FE);

  // --- Neutrals -------------------------------------------------------------
  static const Color navy = Color(0xFF0F1E3D); // headings
  static const Color slate900 = Color(0xFF16233D); // body strong
  static const Color slate700 = Color(0xFF64748B); // body muted
  static const Color slate100 = Color(0xFFF1F5FB);
  static const Color slate50 = Color(0xFFFFFFFF);
  static const Color page = Color(0xFFF5F7FB); // app background
  static const Color border = Color(0xFFE6EBF4);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? const Color(0xFF0B1220) : page;

  static Color surface(BuildContext context) =>
      isDark(context) ? const Color(0xFF172033) : Colors.white;

  static Color raisedSurface(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E293B) : slate100;

  static Color outline(BuildContext context) =>
      isDark(context) ? const Color(0xFF334155) : border;

  static Color primaryText(BuildContext context) =>
      isDark(context) ? const Color(0xFFE5E7EB) : slate900;

  static Color secondaryText(BuildContext context) =>
      isDark(context) ? const Color(0xFFADB9CC) : slate700;

  // --- Radii ----------------------------------------------------------------
  static const double cardRadius = 18;
  static const double controlRadius = 13;
  static const double pillRadius = 999;

  // --- Gradients ------------------------------------------------------------
  static const List<Color> brandGradient = [
    Color(0xFF3B6EF5),
    Color(0xFF1E43B8),
  ];
  static const List<Color> headerGradient = [
    Color(0xFF2B59E0),
    Color(0xFF1B3FA8),
  ];

  static const LinearGradient brandLinear = LinearGradient(
    colors: brandGradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient headerLinear = LinearGradient(
    colors: headerGradient,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x140F1E3D), blurRadius: 18, offset: Offset(0, 8)),
  ];

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: emerald,
        brightness: Brightness.light,
        primary: emerald,
        onPrimary: Colors.white,
        secondary: const Color(0xFF4A8BFA),
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: page,
      visualDensity: VisualDensity.standard,
      iconTheme: const IconThemeData(color: emeraldDark),
    );

    return base.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: emeraldDark,
          disabledBackgroundColor: Colors.white,
          disabledForegroundColor: emeraldDark,
          shape: const CircleBorder(),
        ),
      ),
      textTheme: base.textTheme
          .apply(bodyColor: slate900, displayColor: slate900)
          .copyWith(
            headlineLarge: base.textTheme.headlineLarge?.copyWith(
              color: navy,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
            headlineMedium: base.textTheme.headlineMedium?.copyWith(
              color: navy,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
            headlineSmall: base.textTheme.headlineSmall?.copyWith(
              color: navy,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
            titleLarge: base.textTheme.titleLarge?.copyWith(
              color: navy,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
            titleMedium: base.textTheme.titleMedium?.copyWith(
              color: navy,
              fontWeight: FontWeight.w700,
            ),
            titleSmall: base.textTheme.titleSmall?.copyWith(
              color: navy,
              fontWeight: FontWeight.w700,
            ),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(
              color: slate900,
              height: 1.35,
            ),
            bodySmall: base.textTheme.bodySmall?.copyWith(color: slate700),
            labelLarge: base.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: emerald,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        toolbarHeight: 60,
        centerTitle: false,
        iconTheme: IconThemeData(color: emeraldDark),
        actionsIconTheme: IconThemeData(color: emeraldDark),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -0.15,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shadowColor: const Color(0x140F1E3D),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 16,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          side: const BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: navy,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emerald,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFB9C6E4),
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: emeraldDark,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: Color(0xFFC2D2F2)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: emeraldDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: emerald,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: Colors.white,
        indicatorColor: Colors.white,
        elevation: 0,
        shadowColor: const Color(0x12152B4A),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? emeraldDark : slate700,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(color: emeraldDark, size: 23);
        }),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: emeraldDark,
        unselectedLabelColor: slate700,
        indicatorColor: emerald,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.transparent,
        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: emeraldSoft,
        side: const BorderSide(color: border),
        labelStyle: const TextStyle(
          color: slate900,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 14,
        ),
        labelStyle: const TextStyle(color: slate700, fontSize: 13),
        floatingLabelStyle: const TextStyle(color: emeraldDark, fontSize: 13),
        hintStyle: const TextStyle(color: Color(0xFF9AA6B8), fontSize: 13),
        prefixIconColor: emeraldDark,
        suffixIconColor: emeraldDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: emerald, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: danger, width: 1.6),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: emeraldDark,
        textColor: slate900,
        titleTextStyle: TextStyle(
          color: navy,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        subtitleTextStyle: TextStyle(color: slate700, fontSize: 12.5),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: emerald),
    );
  }

  static ThemeData dark() {
    const surface = Color(0xFF172033);
    const background = Color(0xFF0B1220);
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: emerald,
        brightness: Brightness.dark,
        primary: const Color(0xFF8DB5FF),
        onPrimary: const Color(0xFF0B1220),
        surface: surface,
        onSurface: const Color(0xFFE5E7EB),
      ),
      scaffoldBackgroundColor: background,
      iconTheme: const IconThemeData(color: Color(0xFF8DB5FF)),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFFE5E7EB),
        displayColor: Colors.white,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: const Color(0xFF8DB5FF),
          disabledBackgroundColor: surface,
          disabledForegroundColor: const Color(0xFF64748B),
          shape: const CircleBorder(),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: Color(0xFF334155)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1E293B),
        labelStyle: const TextStyle(color: Color(0xFFCBD5E1)),
        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
        prefixIconColor: const Color(0xFF8DB5FF),
        suffixIconColor: const Color(0xFF8DB5FF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: Color(0xFF475569)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: Color(0xFF475569)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: Color(0xFF8DB5FF), width: 1.6),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: surface,
        indicatorColor: const Color(0xFF263B5B),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected
                ? const Color(0xFFB7D0FF)
                : const Color(0xFFADB9CC),
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => const IconThemeData(color: Color(0xFFB7D0FF), size: 23),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF263449),
        contentTextStyle: const TextStyle(color: Color(0xFFF1F5F9)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xFFB7D0FF),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF3569D4),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF334155),
          disabledForegroundColor: const Color(0xFFCBD5E1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
      ),
    );
  }
}
