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
    switch (meal) {
      case 'Завтрак':
        icon = Icons.wb_twilight_rounded;
        foreground = const Color(0xFFE97626);
        background = const Color(0xFFFFE9DC);
      case 'Обед':
        icon = Icons.wb_sunny_rounded;
        foreground = const Color(0xFF2666C8);
        background = const Color(0xFFE2EDFF);
      case 'Перекус':
        icon = Icons.eco_rounded;
        foreground = const Color(0xFF345A48);
        background = const Color(0xFFE7F0EA);
      case 'Ужин':
        icon = Icons.nightlight_round_rounded;
        foreground = const Color(0xFF7664A2);
        background = const Color(0xFFEDEAF8);
      default:
        icon = Icons.restaurant_menu_rounded;
        foreground = AppColors.green;
        background = AppColors.mint;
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
