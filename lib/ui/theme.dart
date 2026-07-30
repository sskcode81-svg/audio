import 'package:flutter/material.dart';

/// 小学生に寄せすぎない。中3が恥ずかしがらずに使えるライン。
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF11141B);
  static const Color surface = Color(0xFF1A1F29);
  static const Color surfaceHigh = Color(0xFF232936);
  static const Color outline = Color(0xFF333B4A);

  static const Color text = Color(0xFFEDF1F7);
  static const Color textMuted = Color(0xFF8B95A7);

  static const Color human = Color(0xFF4EA8FF);
  static const Color confirmPoint = Color(0xFFFFC857);
  static const Color correct = Color(0xFF3DD68C);
  static const Color otetsuki = Color(0xFFFF6B6B);

  static const List<Color> cpu = [
    Color(0xFFFF8A5B),
    Color(0xFF9B8BFF),
    Color(0xFF4ED8C6),
  ];
}

ThemeData buildAppTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.human,
      surface: AppColors.surface,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}
