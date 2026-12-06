import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../domain/calculations.dart';
import '../domain/models.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({
    super.key,
    required this.user,
    required this.weights,
    required this.entries,
    required this.waterForDay,
    required this.waterGoalMl,
    required this.date,
    required this.sleepStages,
    required this.onRecordWeight,
  });

  final UserProfile user;
  final List<WeightRecord> weights;
  final List<FoodEntry> entries;
  final int Function(DateTime) waterForDay;
  final int waterGoalMl;
  final DateTime date;
  final Map<String, int> sleepStages;
  final Future<bool> Function(WeightRecord) onRecordWeight;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int period = 1;

  Future<void> _recordWeight() async {
    final record = await showDialog<WeightRecord>(
      context: context,
      builder: (_) => _WeightDialog(weight: widget.user.weightKg),
    );
    if (!mounted || record == null) return;
    if (await widget.onRecordWeight(record) && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Вес сохранён')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bmi = HealthCalculations.bmi(
      widget.user.weightKg,
      widget.user.heightCm,
    );
    final targets = HealthCalculations.nutritionTargets(widget.user);
    final now = DateTime.now();
    final periodDays = [7, 30, 90, 365][period];
    final cutoff = DateTime(now.year, now.month, now.day - periodDays + 1);
    final weights = widget.weights
        .where((record) => !record.date.isBefore(cutoff))
        .toList();
    final week = [
      for (var offset = -6; offset <= 0; offset++)
        DateTime(widget.date.year, widget.date.month, widget.date.day + offset),
    ];
    final weekCalories = <DateTime, double>{for (final day in week) day: 0};
    final weekEntries = <FoodEntry>[];
    final loggedDays = <DateTime>{};
    for (final entry in widget.entries) {
      final day = DateUtils.dateOnly(entry.date);
      if (weekCalories.containsKey(day)) {
        weekCalories[day] = weekCalories[day]! + entry.kcal;
        weekEntries.add(entry);
        loggedDays.add(day);
      }
    }
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text('Аналитика и здоровье', style: theme.headlineMedium),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Индекс массы тела', style: theme.titleMedium),
              Text(bmi.toStringAsFixed(1), style: theme.headlineMedium),
              Text(HealthCalculations.bmiStatus(bmi)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Динамика веса', style: theme.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Текущий вес: ${widget.user.weightKg.toStringAsFixed(1)} кг',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final (index, label) in [
                    'Неделя',
                    'Месяц',
                    '3 месяца',
                    'Год',
                  ].indexed)
                    ChoiceChip(
                      label: Text(label),
                      selected: period == index,
                      onSelected: (_) => setState(() => period = index),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (weights.isEmpty)
                const Text('За этот период взвешиваний нет.')
              else if (weights.length == 1)
                Text(
                  'Одно взвешивание: ${weights.single.kg.toStringAsFixed(1)} кг. Добавьте ещё одно для графика.',
                )
              else ...[
                Semantics(
                  label:
                      'График веса. С ${weights.first.kg.toStringAsFixed(1)} до ${weights.last.kg.toStringAsFixed(1)} кг',
                  child: SizedBox(
                    height: 110,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _WeightChart(weights, context.colors),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_dayLabel(weights.first.date)),
                    Text(_dayLabel(weights.last.date)),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: _recordWeight,
                icon: const Icon(Icons.add),
                label: const Text('Записать вес'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Питание и вода за 7 дней', style: theme.titleMedium),
              const SizedBox(height: 4),
              Text(
                '${_dayLabel(week.first)} — ${_dayLabel(week.last)}',
                style: theme.bodySmall?.copyWith(color: context.colors.muted),
              ),
              const SizedBox(height: 10),
              _WeeklyNutrition(
                loggedDays: loggedDays.length,
                calories: weekCalories.values.fold(
                  0.0,
                  (sum, day) => sum + day,
                ),
                entries: weekEntries,
                targets: targets,
              ),
              const Divider(height: 24),
              Text('Записи по дням', style: theme.titleMedium),
              const SizedBox(height: 4),
              for (final day in week)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text(_dayLabel(day))),
                      Expanded(
                        child: Text(
                          '${weekCalories[day]!.round()} ккал',
                          textAlign: TextAlign.end,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${widget.waterForDay(day)} мл',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ),
              const Divider(),
              Text(
                'Дневные цели: ${targets.calories} ккал и ${widget.waterGoalMl} мл',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Фазы сна · ${_dayLabel(widget.date)}',
                style: theme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (widget.sleepStages.isEmpty)
                const Text('Нет данных о фазах сна')
              else
                for (final phase in widget.sleepStages.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text('${phase.key} · ${phase.value} мин'),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          text: 'Посмотреть сводку здоровья',
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Сводка здоровья'),
              content: Text(
                'ИМТ: ${bmi.toStringAsFixed(1)} · ${HealthCalculations.bmiStatus(bmi)}\n'
                'Текущий вес: ${widget.user.weightKg.toStringAsFixed(1)} кг\n'
                'Цель: ${widget.user.targetKg.toStringAsFixed(1)} кг\n'
                'Дневная цель: ${targets.calories} ккал',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Закрыть'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _dayLabel(DateTime day) =>
      '${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}';
}

class _WeeklyNutrition extends StatelessWidget {
  const _WeeklyNutrition({
    required this.loggedDays,
    required this.calories,
    required this.entries,
    required this.targets,
  });

  final int loggedDays;
  final double calories;
  final List<FoodEntry> entries;
  final NutritionTargets targets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: context.colors.muted);
    final metrics = [
      ('Калории', 'ккал', calories, targets.calories, context.colors.ink),
      (
        'Белки',
        'г',
        HealthCalculations.totalProtein(entries),
        targets.protein,
        NutrientStyle.protein.foreground(context),
      ),
      (
        'Жиры',
        'г',
        HealthCalculations.totalFat(entries),
        targets.fat,
        NutrientStyle.fat.foreground(context),
      ),
      (
        'Углеводы',
        'г',
        HealthCalculations.totalCarbs(entries),
        targets.carbs,
        NutrientStyle.carbs.foreground(context),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Дневник заполнен: $loggedDays из 7 дней',
          style: theme.titleMedium,
        ),
        const SizedBox(height: 4),
        if (loggedDays == 0)
          Text('За этот период записей о питании нет.', style: muted)
        else ...[
          Text('Среднее за дни с записями', style: muted),
          const SizedBox(height: 8),
          Row(
            children: [
              const Spacer(flex: 4),
              Expanded(
                flex: 3,
                child: Text('Среднее', textAlign: TextAlign.end, style: muted),
              ),
              Expanded(
                flex: 3,
                child: Text('Цель', textAlign: TextAlign.end, style: muted),
              ),
            ],
          ),
          for (final (label, unit, total, target, color) in metrics)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      label,
                      style: theme.bodyMedium?.copyWith(color: color),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      '${(total / loggedDays).round()} $unit',
                      textAlign: TextAlign.end,
                      style: theme.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      '$target $unit',
                      textAlign: TextAlign.end,
                      style: muted,
                    ),
                  ),
                ],
              ),
            ),
          Text('Цель — текущая суточная норма из профиля.', style: muted),
        ],
      ],
    );
  }
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog({required this.weight});
  final double weight;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  final form = GlobalKey<FormState>();
  late final text = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.weight.toStringAsFixed(1),
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: widget.weight.toStringAsFixed(1).length,
      ),
    ),
  );

  DateTime date = DateUtils.dateOnly(DateTime.now());

  Future<void> _selectDate() async {
    FocusScope.of(context).unfocus();
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateUtils.dateOnly(DateTime.now()),
      locale: Localizations.localeOf(context),
    );
    if (mounted && selected != null) setState(() => date = selected);
  }

  double? parse(String? value) =>
      double.tryParse((value ?? '').trim().replaceAll(',', '.'));

  void save() {
    if (form.currentState!.validate()) {
      Navigator.pop(context, WeightRecord(date, parse(text.text)!));
    }
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Записать вес'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            onPressed: _selectDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(
              'Дата: ${MaterialLocalizations.of(context).formatCompactDate(date)}',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: text,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Вес, кг'),
            validator: (value) {
              final kg = parse(value);
              return kg != null && kg.isFinite && kg > 0 && kg <= 300
                  ? null
                  : 'Введите вес от 0 до 300 кг, не включая ноль';
            },
            onFieldSubmitted: (_) => save(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(onPressed: save, child: const Text('Сохранить')),
    ],
  );
}

class _WeightChart extends CustomPainter {
  const _WeightChart(this.weights, this.colors);
  final AppColors colors;
  final List<WeightRecord> weights;

  @override
  void paint(Canvas canvas, Size size) {
    final sorted = weights.map((record) => record.kg).toList()..sort();
    final minimum = sorted.first - .5;
    final range = sorted.last + .5 - minimum;
    final span = weights.last.date.difference(weights.first.date).inMinutes;
    final guide = Paint()..color = colors.cardOutline;
    final line = Paint()
      ..color = colors.green
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = colors.green;
    for (var i = 0; i < 4; i++) {
      final y = 5 + (size.height - 10) * i / 3;
      canvas.drawLine(Offset(5, y), Offset(size.width - 5, y), guide);
    }
    final path = Path();
    for (final (index, record) in weights.indexed) {
      final x =
          5 +
          (size.width - 10) *
              record.date.difference(weights.first.date).inMinutes /
              span;
      final y =
          size.height - 5 - (size.height - 10) * (record.kg - minimum) / range;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3, dot);
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(_WeightChart oldDelegate) =>
      oldDelegate.weights != weights || oldDelegate.colors != colors;
}
