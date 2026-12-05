import 'package:flutter/material.dart';

class AppColors {
  static const background = Color(0xFFF4F9F4);
  static const card = Color(0xFFEBFAF1);
  static const cardOutline = Color(0xFFC5DCD1);
  static const field = Color(0xFFFAFCF9);
  static const green = Color(0xFF006F51);
  static const mint = Color(0xFFDCF8EB);
  static const pale = Color(0xFFD4ECE0);
  static const ink = Color(0xFF142033);
  static const muted = Color(0xFF52685C);
  static const orange = Color(0xFFFF8740);
  static const blue = Color(0xFF2868D9);
}

enum NutrientStyle {
  protein('Белки', Color(0xFFE7F0FD), Color(0xFF214F89)),
  fat('Жиры', Color(0xFFFFEFE3), Color(0xFF8A421C)),
  carbs('Углеводы', AppColors.mint, AppColors.green);

  const NutrientStyle(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      surface: AppColors.field,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.ink,
      surfaceTintColor: Colors.transparent,
    ),
    fontFamily: 'Roboto',
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 25,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      bodyMedium: TextStyle(fontSize: 14, color: AppColors.ink),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: AppCard.shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.field,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: AppColors.cardOutline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: AppColors.cardOutline),
      ),
    ),
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  static const radius = BorderRadius.all(Radius.circular(16));
  static const shape = RoundedRectangleBorder(
    borderRadius: radius,
    side: BorderSide(color: AppColors.cardOutline),
  );

  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    shape: shape,
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: padding,
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
  });
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 52,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon ?? Icons.arrow_forward, size: 20),
      label: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
  );
}
