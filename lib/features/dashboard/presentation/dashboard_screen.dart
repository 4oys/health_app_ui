import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/domain/calculations.dart';
import '../../health/data/device_services.dart';
import '../../health/domain/models.dart';
import 'water_tracker.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.user,
    required this.entries,
    required this.activity,
    required this.date,
    required this.waterMl,
    required this.lastWaterAdditionMl,
    required this.waterGoalMl,
    required this.onWaterGoalChanged,
    required this.onAddWater,
    required this.onUndoWater,
    this.healthConnected = false,
    this.healthSyncEnabled = false,
  });
  final UserProfile user;
  final List<FoodEntry> entries;
  final DailyDeviceHealth activity;
  final bool healthConnected;
  final bool healthSyncEnabled;
  final DateTime date;
  final int waterMl;
  final int? lastWaterAdditionMl;
  final int waterGoalMl;
  final ValueChanged<int> onWaterGoalChanged;
  final ValueChanged<int> onAddWater;
  final VoidCallback onUndoWater;

  @override
  Widget build(BuildContext context) {
    final kcal = entries.fold<double>(0, (sum, e) => sum + e.kcal).round();
    final targets = HealthCalculations.nutritionTargets(user);
    final remaining = HealthCalculations.remainingCalories(
      targets.calories,
      entries,
    );
    final weekday = [
      'ПОНЕДЕЛЬНИК',
      'ВТОРНИК',
      'СРЕДА',
      'ЧЕТВЕРГ',
      'ПЯТНИЦА',
      'СУББОТА',
      'ВОСКРЕСЕНЬЕ',
    ][date.weekday - 1];
    final month = [
      'ЯНВАРЯ',
      'ФЕВРАЛЯ',
      'МАРТА',
      'АПРЕЛЯ',
      'МАЯ',
      'ИЮНЯ',
      'ИЮЛЯ',
      'АВГУСТА',
      'СЕНТЯБРЯ',
      'ОКТЯБРЯ',
      'НОЯБРЯ',
      'ДЕКАБРЯ',
    ][date.month - 1];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
      children: [
        Text(
          '$weekday, ${date.day} $month',
          style: const TextStyle(
            color: AppColors.green,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Привет, ${user.name}!',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        if (healthConnected || healthSyncEnabled || activity.readFailed) ...[
          const SizedBox(height: 5),
          Text(
            activity.readFailed
                ? '●  Часть данных здоровья недоступна'
                : healthConnected
                ? '●  Данные системы здоровья'
                : '●  Синхронизация включена, данных за день нет',
            style: const TextStyle(fontSize: 11, color: AppColors.green),
          ),
        ],
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Баланс энергии',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  _Badge('Норма ${targets.calories} ккал'),
                ],
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  height: 92,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _EnergyArcPainter(
                      progress: HealthCalculations.progress(
                        kcal,
                        targets.calories,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${remaining.abs()} ккал',
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                            Text(
                              remaining < 0 ? 'Сверх нормы' : 'Осталось',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _EnergyValue(value: '$kcal', label: 'Съедено'),
                  ),
                  Container(height: 28, width: 1, color: AppColors.cardOutline),
                  Expanded(
                    child: _EnergyValue(
                      value: activity.burnedCalories?.toString() ?? '—',
                      label: 'Активные ккал',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.cardOutline),
              const SizedBox(height: 12),
              _Macro(
                NutrientStyle.protein,
                HealthCalculations.totalProtein(entries),
                targets.protein,
              ),
              const SizedBox(height: 8),
              _Macro(
                NutrientStyle.fat,
                HealthCalculations.totalFat(entries),
                targets.fat,
              ),
              const SizedBox(height: 8),
              _Macro(
                NutrientStyle.carbs,
                HealthCalculations.totalCarbs(entries),
                targets.carbs,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _ActivityMetric(
                    icon: Icons.favorite_border,
                    label: 'Пульс',
                    value: activity.heartRate == null
                        ? 'Нет данных'
                        : '${activity.heartRate} уд/мин',
                    detail: activity.heartRate == null
                        ? null
                        : 'Последнее измерение',
                  ),
                ),
                const VerticalDivider(width: 20, color: AppColors.cardOutline),
                Expanded(
                  child: _ActivityMetric(
                    icon: Icons.directions_walk_outlined,
                    label: 'Шаги',
                    value: activity.steps == null
                        ? 'Нет данных'
                        : '${activity.steps} шагов',
                    detail: 'Цель: 10 000 шагов',
                    progress: activity.steps == null
                        ? null
                        : HealthCalculations.progress(activity.steps!, 10000),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        WaterTracker(
          volumeMl: waterMl,
          lastAddedMl: lastWaterAdditionMl,
          goalMl: waterGoalMl,
          onGoalChanged: onWaterGoalChanged,
          onAdd: onAddWater,
          onUndo: onUndoWater,
        ),
      ],
    );
  }
}

class _ActivityMetric extends StatelessWidget {
  const _ActivityMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    this.progress,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.green),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: text.bodySmall)),
          ],
        ),
        const SizedBox(height: 3),
        Text(value, style: text.titleMedium),
        if (progress case final fraction?) ...[
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: fraction,
            minHeight: 3,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: AppColors.pale,
          ),
        ],
        if (detail != null) ...[
          const SizedBox(height: 3),
          Text(
            detail!,
            style: text.bodySmall?.copyWith(color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.pale,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        color: AppColors.green,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EnergyValue extends StatelessWidget {
  const _EnergyValue({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      const SizedBox(height: 3),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      ),
    ],
  );
}

class _EnergyArcPainter extends CustomPainter {
  const _EnergyArcPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(7, 7, size.width - 7, size.height * 2 - 21);
    const start = math.pi;
    const sweep = math.pi;
    final track = Paint()
      ..color = AppColors.pale
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, track);
    if (progress <= 0) return;
    final fill = Paint()
      ..color = const Color(0xFF45B98B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep * progress, false, fill);
  }

  @override
  bool shouldRepaint(covariant _EnergyArcPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _Macro extends StatelessWidget {
  const _Macro(this.nutrient, this.value, this.target);
  final NutrientStyle nutrient;
  final double value;
  final int target;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 3,
        child: Text(
          nutrient.label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: nutrient.foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 4,
        child: LinearProgressIndicator(
          value: HealthCalculations.progress(value, target),
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
          color: nutrient.foreground,
          backgroundColor: nutrient.background,
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 3,
        child: Text(
          '${value.round()} / $target г',
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: nutrient.foreground),
        ),
      ),
    ],
  );
}
