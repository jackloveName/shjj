import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const paper = Color(0xFFF1EEE3);
  static const paper2 = Color(0xFFFAF8EF);
  static const card = Color(0xFFFFFDF6);
  static const card2 = Color(0xFFF5F1E6);

  static const ink = Color(0xFF1E2320);
  static const ink2 = Color(0xFF454E48);
  static const ink3 = Color(0xFF78817B);
  static const ink4 = Color(0xFFA3AAA4);

  static const line = Color(0xFFE3DDCC);
  static const line2 = Color(0xFFEEEAE0);

  static const jade = Color(0xFF2C7A66);
  static const jade2 = Color(0xFF1F6353);
  static const jadeSoft = Color(0xFFE2EFE9);

  static const cinnabar = Color(0xFFBB442F);
  static const cinnabarSoft = Color(0xFFFAE7E2);

  static const gamboge = Color(0xFFA6771B);
  static const gambogeSoft = Color(0xFFF8EFD8);

  static const indigo = Color(0xFF3B5978);
  static const indigoSoft = Color(0xFFE6EDF5);

  static const darkPaper = Color(0xFF0F1311);
  static const darkPaper2 = Color(0xFF131816);
  static const darkCard = Color(0xFF19201D);
  static const darkCard2 = Color(0xFF202825);
  static const darkInk = Color(0xFFEAE7DC);
  static const darkInk2 = Color(0xFFB7BDB6);
  static const darkInk3 = Color(0xFF88918B);
  static const darkInk4 = Color(0xFF66706A);
  static const darkLine = Color(0xFF2A322E);
  static const darkLine2 = Color(0xFF222925);
}

abstract final class AppTextStyles {
  static const sansFallback = <String>[
    'PingFang SC',
    'HarmonyOS Sans SC',
    'Noto Sans CJK SC',
    'Microsoft YaHei',
  ];

  static const serifFallback = <String>[
    'Songti SC',
    'STSongti-SC-Regular',
    'STSongti-SC-Bold',
    'Noto Serif CJK SC',
    'Noto Serif SC',
    'Source Han Serif SC',
  ];

  static TextStyle sans({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height = 1.42,
    double letterSpacing = .012,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFamily: 'PingFang SC',
      fontFamilyFallback: sansFallback,
    );
  }

  static TextStyle serif({
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height = 1.32,
    double letterSpacing = .045,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFamily: 'STSongti-SC-Regular',
      fontFamilyFallback: serifFallback,
    );
  }

  static TextStyle mono({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double height = 1.2,
    double letterSpacing = .015,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFamily: 'SF Mono',
      fontFamilyFallback: const [
        'Menlo',
        'monospace',
        'PingFang SC',
        'Hiragino Sans GB',
        'Noto Sans CJK SC',
      ],
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

abstract final class AppTheme {
  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: AppColors.jade,
      onPrimary: Color(0xFFF6FBF9),
      secondary: AppColors.cinnabar,
      onSecondary: Colors.white,
      surface: AppColors.card,
      onSurface: AppColors.ink,
      error: AppColors.cinnabar,
    );

    return _baseTheme(scheme).copyWith(
      scaffoldBackgroundColor: AppColors.paper2,
      dividerColor: AppColors.line2,
      cardColor: AppColors.card,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: TextStyle(color: AppColors.paper2, fontSize: 12.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      ),
    );
  }

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: Color(0xFF59C0A4),
      onPrimary: AppColors.darkPaper,
      secondary: Color(0xFFE27C62),
      onSecondary: AppColors.darkPaper,
      surface: AppColors.darkCard,
      onSurface: AppColors.darkInk,
      error: Color(0xFFE27C62),
    );

    return _baseTheme(scheme).copyWith(
      scaffoldBackgroundColor: AppColors.darkPaper2,
      dividerColor: AppColors.darkLine2,
      cardColor: AppColors.darkCard,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.darkInk,
        contentTextStyle: TextStyle(color: AppColors.darkPaper, fontSize: 12.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      ),
    );
  }

  static ThemeData _baseTheme(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'PingFang SC',
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: scheme.brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        hintStyle: AppTextStyles.sans(
          fontSize: 11.5,
          color: scheme.brightness == Brightness.light
              ? AppColors.ink4
              : AppColors.darkInk4,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: scheme.brightness == Brightness.light
                ? AppColors.line
                : AppColors.darkLine,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }
}

extension AppThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get paper => isDark ? AppColors.darkPaper : AppColors.paper;
  Color get paper2 => isDark ? AppColors.darkPaper2 : AppColors.paper2;
  Color get card => isDark ? AppColors.darkCard : AppColors.card;
  Color get card2 => isDark ? AppColors.darkCard2 : AppColors.card2;
  Color get ink => isDark ? AppColors.darkInk : AppColors.ink;
  Color get ink2 => isDark ? AppColors.darkInk2 : AppColors.ink2;
  Color get ink3 => isDark ? AppColors.darkInk3 : AppColors.ink3;
  Color get ink4 => isDark ? AppColors.darkInk4 : AppColors.ink4;
  Color get line => isDark ? AppColors.darkLine : AppColors.line;
  Color get line2 => isDark ? AppColors.darkLine2 : AppColors.line2;
  Color get jade => isDark ? const Color(0xFF59C0A4) : AppColors.jade;
  Color get jadeSoft => isDark ? const Color(0xFF16302A) : AppColors.jadeSoft;
  Color get cinnabar => isDark ? const Color(0xFFE27C62) : AppColors.cinnabar;
  Color get cinnabarSoft =>
      isDark ? const Color(0xFF341E18) : AppColors.cinnabarSoft;
  Color get gamboge => isDark ? const Color(0xFFD9AA4F) : AppColors.gamboge;
  Color get gambogeSoft =>
      isDark ? const Color(0xFF302612) : AppColors.gambogeSoft;
  Color get indigo => isDark ? const Color(0xFF8BACCE) : AppColors.indigo;
  Color get indigoSoft =>
      isDark ? const Color(0xFF18242F) : AppColors.indigoSoft;
}
