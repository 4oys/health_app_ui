import 'package:flutter/material.dart';

import '../../../core/theme.dart';

String formatGrams(double value) => value
    .toStringAsFixed(1)
    .replaceFirst(RegExp(r'\.0$'), '')
    .replaceFirst('.', ',');

class NutrientBadges extends StatelessWidget {
  const NutrientBadges({
    super.key,
    required this.protein,
    required this.fat,
    required this.carbs,
  });

  final double protein;
  final double fat;
  final double carbs;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final (label, amount, background, foreground) in [
        ('Белки', protein, const Color(0xFFE7F0FD), const Color(0xFF214F89)),
        ('Жиры', fat, const Color(0xFFFFEFE3), const Color(0xFF8A421C)),
        ('Углеводы', carbs, AppColors.mint, AppColors.green),
      ])
        DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              '$label ${formatGrams(amount)} г',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: foreground),
            ),
          ),
        ),
    ],
  );
}
