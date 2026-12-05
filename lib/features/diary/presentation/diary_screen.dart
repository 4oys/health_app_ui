import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/domain/models.dart';
import 'meal_icon.dart';
import 'product_picker.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({
    super.key,
    required this.entries,
    required this.date,
    required this.catalog,
    required this.plannedMeals,
    required this.onDateSelected,
    required this.onAddEntries,
    required this.onDeleteMeal,
    required this.onDeleteEntry,
    required this.onEditPortion,
  });

  final List<FoodEntry> entries;
  final DateTime date;
  final List<Product> catalog;
  final List<String> plannedMeals;
  final ValueChanged<DateTime> onDateSelected;
  final Future<bool> Function(List<FoodEntry>) onAddEntries;
  final Future<bool> Function(DateTime, String) onDeleteMeal;
  final Future<bool> Function(FoodEntry) onDeleteEntry;
  final Future<bool> Function(FoodEntry, double) onEditPortion;

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final expanded = <String>{};

  Future<void> editPortion(FoodEntry entry) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PortionDialog(
      entry: entry,
      onSave: (grams) => widget.onEditPortion(entry, grams),
    ),
  );

  Future<void> addProducts(String meal) async {
    final saved = await showProductPicker(
      context,
      meal: meal,
      date: widget.date,
      catalog: widget.catalog,
      onSave: widget.onAddEntries,
    );
    if (saved && mounted) setState(() => expanded.add(meal));
  }

  Future<void> addCustomMeal() async {
    final meal = await showMealNameDialog(context);
    if (!mounted || meal == null) return;
    await addProducts(meal);
  }

  Future<bool> confirm(String title, String detail) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Удалить'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> clearMeal(String meal) async {
    final date = widget.date;
    if (await confirm(
          'Очистить приём пищи?',
          'Все продукты из «$meal» будут удалены.',
        ) &&
        mounted) {
      await widget.onDeleteMeal(date, meal);
    }
  }

  Future<void> removeProduct(FoodEntry entry) async {
    if (await confirm(
          'Удалить продукт?',
          '«${entry.product.name}» будет удалён из приёма пищи.',
        ) &&
        mounted) {
      await widget.onDeleteEntry(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final byMeal = <String, List<FoodEntry>>{
      for (final meal in widget.plannedMeals) meal: [],
    };
    for (final entry in widget.entries) {
      byMeal.putIfAbsent(entry.meal, () => []).add(entry);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Text(
          'Дневник питания',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 5),
        const Text(
          'Рацион за выбранный день',
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 66,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var offset = -3; offset <= 3; offset++)
                _DayButton(
                  date: DateTime(
                    widget.date.year,
                    widget.date.month,
                    widget.date.day + offset,
                  ),
                  selected: offset == 0,
                  onSelected: (date) {
                    setState(expanded.clear);
                    widget.onDateSelected(date);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final item in byMeal.entries) ...[
          _mealCard(item.key, item.value),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: addCustomMeal,
          icon: const Icon(Icons.add),
          label: const Text('Добавить свой приём пищи'),
        ),
      ],
    );
  }

  Widget _mealCard(String meal, List<FoodEntry> entries) {
    final isOpen = expanded.contains(meal);
    final kcal = entries.fold<double>(0, (sum, entry) => sum + entry.kcal);
    return WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() {
              if (isOpen) {
                expanded.remove(meal);
              } else {
                expanded.add(meal);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  MealIcon(meal: meal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meal,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          entries.isEmpty
                              ? 'Нет продуктов'
                              : '${kcal.round()} ккал',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(isOpen ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (isOpen) ...[
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(entry.product.name),
                      subtitle: Text(
                        '${_formatGrams(entry.grams)} г · ${entry.kcal.round()} ккал',
                      ),
                      onTap: () => editPortion(entry),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => editPortion(entry),
                            icon: const Icon(Icons.edit_outlined),
                            tooltip: 'Изменить порцию: ${entry.product.name}',
                          ),
                          IconButton(
                            onPressed: () => removeProduct(entry),
                            icon: const Icon(Icons.close),
                            tooltip: 'Удалить продукт ${entry.product.name}',
                          ),
                        ],
                      ),
                    ),
                    _NutrientBadges(entry: entry),
                    if (entry.foodWater case final water?) ...[
                      const SizedBox(height: 4),
                      Text('Вода в продукте: ${_formatGrams(water)} г'),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => addProducts(meal),
                    icon: const Icon(Icons.add),
                    label: const Text('Добавить продукты'),
                  ),
                ),
                if (entries.isNotEmpty)
                  IconButton(
                    tooltip: 'Очистить приём пищи $meal',
                    onPressed: () => clearMeal(meal),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _formatGrams(double value) => value
    .toStringAsFixed(1)
    .replaceFirst(RegExp(r'\.0$'), '')
    .replaceFirst('.', ',');

class _NutrientBadges extends StatelessWidget {
  const _NutrientBadges({required this.entry});

  final FoodEntry entry;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final (label, amount, background, foreground) in [
        (
          'Белки',
          entry.protein,
          const Color(0xFFE7F0FD),
          const Color(0xFF214F89),
        ),
        ('Жиры', entry.fat, const Color(0xFFFFEFE3), const Color(0xFF8A421C)),
        ('Углеводы', entry.carbs, AppColors.mint, AppColors.green),
      ])
        DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              '$label ${_formatGrams(amount)} г',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: foreground),
            ),
          ),
        ),
    ],
  );
}

class _PortionDialog extends StatefulWidget {
  const _PortionDialog({required this.entry, required this.onSave});
  final FoodEntry entry;
  final Future<bool> Function(double) onSave;

  @override
  State<_PortionDialog> createState() => _PortionDialogState();
}

class _PortionDialogState extends State<_PortionDialog> {
  late final initialText = widget.entry.grams
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '')
      .replaceAll('.', ',');
  late final controller = TextEditingController.fromValue(
    TextEditingValue(
      text: initialText,
      selection: TextSelection(baseOffset: 0, extentOffset: initialText.length),
    ),
  );
  bool saving = false;
  bool failed = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> save(double grams) async {
    if (saving) return;
    setState(() {
      saving = true;
      failed = false;
    });
    final saved = await widget.onSave(grams);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() {
        saving = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final grams = parsePortionGrams(controller.text);
    final preview = grams == null ? null : widget.entry.withGrams(grams);
    return PopScope(
      canPop: !saving,
      child: AlertDialog(
        title: const Text('Изменить порцию'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.entry.product.name),
            const SizedBox(height: 12),
            const Text('Сколько граммов?'),
            const SizedBox(height: 6),
            TextField(
              controller: controller,
              autofocus: true,
              enabled: !saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => failed = false),
              onSubmitted: (_) {
                if (grams != null) save(grams);
              },
              decoration: InputDecoration(
                suffixText: 'г',
                errorText: failed
                    ? 'Не удалось сохранить порцию'
                    : grams == null && controller.text.isNotEmpty
                    ? 'Введите вес больше 0 и не более 100 000 г'
                    : null,
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 12),
              Text('${preview.kcal.round()} ккал'),
              const SizedBox(height: 6),
              _NutrientBadges(entry: preview),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: saving || grams == null ? null : () => save(grams),
            child: Text(saving ? 'Сохранение…' : 'Сохранить'),
          ),
        ],
      ),
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.date,
    required this.selected,
    required this.onSelected,
  });
  final DateTime date;
  final bool selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.green : Colors.white,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => onSelected(date),
          child: SizedBox(
            width: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  weekdays[date.weekday - 1],
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.muted,
                  ),
                ),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<String?> showMealNameDialog(
  BuildContext context, {
  String initialName = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _MealNameDialog(initialName: initialName),
);

class _MealNameDialog extends StatefulWidget {
  const _MealNameDialog({required this.initialName});

  final String initialName;
  @override
  State<_MealNameDialog> createState() => _MealNameDialogState();
}

class _MealNameDialogState extends State<_MealNameDialog> {
  late String name = widget.initialName;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Название приёма пищи'),
    content: TextFormField(
      initialValue: widget.initialName,
      autofocus: true,
      maxLength: 40,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(hintText: 'Например, поздний завтрак'),
      onChanged: (value) => setState(() => name = value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: name.isEmpty ? null : () => Navigator.pop(context, name),
        child: const Text('Продолжить'),
      ),
    ],
  );
}
