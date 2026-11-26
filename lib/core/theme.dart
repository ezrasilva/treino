import 'package:flutter/material.dart';

/// Cores de destaque do app (kcal, proteína, treino, peso).
class AppColors {
  static const kcal = Color(0xFFFF6A2B);
  static const protein = Color(0xFF1FD6A0);
  static const workoutA = Color(0xFF7B4DFF);
  static const workoutB = Color(0xFFFF4D8D);
  static const weight = Color(0xFFFFC53D);
  static const seed = Color(0xFFFF6A2B);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.seed,
    brightness: brightness,
  );
  final surface = dark ? const Color(0xFF191A20) : Colors.white;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? const Color(0xFF0E0F13)
        : const Color(0xFFF6F3EF),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF14151A) : Colors.white,
      indicatorColor: AppColors.kcal.withValues(alpha: 0.2),
      labelTextStyle: WidgetStatePropertyAll(
        const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.kcal,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
  );
}

const _gradientEnds = {
  'superior': Color(0xFFB04DFF),
  'inferior': Color(0xFFFF8A4D),
};

/// Cor de destaque de um plano: roxo para "superior", rosa para "inferior";
/// os demais alternam entre azul, verde-água e laranja conforme a posição.
Color planAccent(String name, int order) {
  final n = name.toLowerCase();
  if (n.contains('inferior')) return AppColors.workoutB;
  if (n.contains('superior')) return AppColors.workoutA;
  const extra = [Color(0xFF1F7AE0), Color(0xFF2BB5A0), Color(0xFFE8833A)];
  return extra[order % extra.length];
}

List<Color> planGradient(String name, int order) {
  final n = name.toLowerCase();
  final end = n.contains('inferior')
      ? _gradientEnds['inferior']!
      : n.contains('superior')
      ? _gradientEnds['superior']!
      : planAccent(name, order).withValues(alpha: 0.7);
  return [planAccent(name, order), end];
}
