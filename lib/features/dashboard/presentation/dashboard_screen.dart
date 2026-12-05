import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/domain/calculations.dart';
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
  final ActivityRecord activity;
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
    final remaining = HealthCalculations.remainingCalories(
      user.calorieTarget,
      entries,
      burnedCalories: activity.burnedCalories,
    );
    final macroScale = user.calorieTarget / 2200;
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
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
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
        const SizedBox(height: 5),
        Text(
          healthConnected
              ? '●  Данные системы здоровья'
              : healthSyncEnabled
              ? '●  Синхронизация включена, данных за день нет'
              : '●  Пример данных активности',
          style: const TextStyle(fontSize: 11, color: AppColors.green),
        ),
        const SizedBox(height: 14),
        AppCard(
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
                  _Badge('Норма ${user.calorieTarget} ккал'),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _EnergyValue(value: '$kcal', label: 'Съедено'),
                  ),
                  SizedBox(
                    width: 154,
                    height: 154,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size.square(154),
                          painter: _EnergyArcPainter(
                            progress: HealthCalculations.progress(
                              kcal,
                              user.calorieTarget + activity.burnedCalories,
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${remaining.abs()}',
                                style: const TextStyle(
                                  fontSize: 29,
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
                      ],
                    ),
                  ),
                  Expanded(
                    child: _EnergyValue(
                      value: '${activity.burnedCalories}',
                      label: 'Сожжено',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.cardOutline),
              const SizedBox(height: 12),
              _Macro(
                'Белки',
                HealthCalculations.totalProtein(entries),
                140 * macroScale,
              ),
              const SizedBox(height: 8),
              _Macro(
                'Жиры',
                HealthCalculations.totalFat(entries),
                70 * macroScale,
              ),
              const SizedBox(height: 8),
              _Macro(
                'Углеводы',
                HealthCalculations.totalCarbs(entries),
                260 * macroScale,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _ActivityMetric(
                    icon: Icons.favorite_border,
                    label: 'Пульс',
                    value: activity.heartRate == 0
                        ? '— уд/мин'
                        : '${activity.heartRate} уд/мин',
                    detail: healthConnected
                        ? 'Последнее измерение'
                        : healthSyncEnabled
                        ? 'Данных пока нет'
                        : 'В покое: 64 уд/мин',
                  ),
                ),
                const VerticalDivider(width: 20, color: AppColors.cardOutline),
                Expanded(
                  child: _ActivityMetric(
                    icon: Icons.directions_walk_outlined,
                    label: 'Шаги',
                    value: '${activity.steps} шагов',
                    detail: 'Цель: 10 000 шагов',
                    progress: HealthCalculations.progress(
                      activity.steps,
                      10000,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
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
  final String detail;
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
        const SizedBox(height: 3),
        Text(detail, style: text.bodySmall?.copyWith(color: AppColors.muted)),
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
    final rect = Rect.fromLTWH(9, 9, size.width - 18, size.height - 18);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    final track = Paint()
      ..color = AppColors.pale
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, track);
    if (progress <= 0) return;
    final fill = Paint()
      ..color = AppColors.green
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
  const _Macro(this.label, this.value, this.target);
  final String label;
  final double value;
  final double target;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 3,
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 4,
        child: LinearProgressIndicator(
          value: HealthCalculations.progress(value, target),
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
          color: AppColors.green,
          backgroundColor: AppColors.pale,
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        flex: 3,
        child: Text(
          '${value.round()} / ${target.round()} г',
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    ],
  );
}
