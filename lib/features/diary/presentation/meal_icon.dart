import 'package:flutter/material.dart';

import '../../../core/theme.dart';

class MealIcon extends StatelessWidget {
  const MealIcon({super.key, required this.meal});

  final String meal;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color foreground;
    final Color background;
    final dark = Theme.of(context).brightness == Brightness.dark;
    switch (meal) {
      case 'Завтрак':
        icon = Icons.wb_twilight_rounded;
        foreground = dark ? const Color(0xFFF0A77A) : const Color(0xFFE97626);
        background = dark ? const Color(0xFF413025) : const Color(0xFFFFE9DC);
      case 'Обед':
        icon = Icons.wb_sunny_rounded;
        foreground = dark ? const Color(0xFF9DBDED) : const Color(0xFF2666C8);
        background = dark ? const Color(0xFF27384E) : const Color(0xFFE2EDFF);
      case 'Перекус':
        icon = Icons.eco_rounded;
        foreground = dark ? const Color(0xFFA2CBB0) : const Color(0xFF345A48);
        background = dark ? const Color(0xFF293E34) : const Color(0xFFE7F0EA);
      case 'Ужин':
        icon = Icons.nightlight_round_rounded;
        foreground = dark ? const Color(0xFFC0AFE8) : const Color(0xFF7664A2);
        background = dark ? const Color(0xFF393049) : const Color(0xFFEDEAF8);
      default:
        icon = Icons.restaurant_menu_rounded;
        foreground = context.colors.green;
        background = context.colors.mint;
    }
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 21, color: foreground),
    );
  }
}
