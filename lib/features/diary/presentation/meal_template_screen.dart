import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/domain/models.dart';
import 'diary_screen.dart';
import 'meal_icon.dart';

class MealTemplateScreen extends StatefulWidget {
  const MealTemplateScreen({
    super.key,
    required this.templates,
    required this.onSave,
  });
  final MealTemplates templates;
  final Future<bool> Function(MealTemplates) onSave;

  @override
  State<MealTemplateScreen> createState() => _MealTemplateScreenState();
}

class _MealTemplateScreenState extends State<MealTemplateScreen> {
  late final weekdays = List.of(widget.templates.weekdays);
  late final weekends = List.of(widget.templates.weekends);
  bool weekend = false;
  bool saving = false;

  List<String> get meals => weekend ? weekends : weekdays;

  Future<void> putMeal([int? index]) async {
    final list = meals;
    final name = await showMealNameDialog(context);
    if (!mounted || name == null) return;
    if (list.asMap().entries.any(
      (row) =>
          row.key != index && row.value.toLowerCase() == name.toLowerCase(),
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Такое название уже есть в шаблоне.')),
      );
      return;
    }
    setState(() {
      if (index == null) {
        list.add(name);
      } else {
        list[index] = name;
      }
    });
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    final ok = await widget.onSave(
      MealTemplates(weekdays: List.of(weekdays), weekends: List.of(weekends)),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => saving = false);
    }
  }

  void move(int index, int delta) => setState(() {
    final meal = meals.removeAt(index);
    meals.insert(index + delta, meal);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Шаблоны приёмов пищи')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Задайте порядок карточек для будней и выходных. Сохранённые продукты останутся на своих датах.',
          ),
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Будни')),
              ButtonSegment(value: true, label: Text('Выходные')),
            ],
            selected: {weekend},
            onSelectionChanged: saving
                ? null
                : (values) => setState(() => weekend = values.single),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < meals.length; i++) ...[
            WhiteCard(
              child: Column(
                children: [
                  Row(
                    children: [
                      MealIcon(meal: meals[i]),
                      const SizedBox(width: 8),
                      Expanded(child: Text(meals[i])),
                      IconButton(
                        onPressed: saving ? null : () => putMeal(i),
                        tooltip: 'Переименовать',
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: saving || i == 0 ? null : () => move(i, -1),
                        tooltip: 'Выше',
                        icon: const Icon(Icons.keyboard_arrow_up),
                      ),
                      IconButton(
                        onPressed: saving || i == meals.length - 1
                            ? null
                            : () => move(i, 1),
                        tooltip: 'Ниже',
                        icon: const Icon(Icons.keyboard_arrow_down),
                      ),
                      IconButton(
                        onPressed: saving
                            ? null
                            : () => setState(() => meals.removeAt(i)),
                        tooltip: 'Убрать из шаблона',
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: saving ? null : () => putMeal(),
            icon: const Icon(Icons.add),
            label: const Text('Добавить приём пищи'),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            text: 'Сохранить шаблоны',
            onPressed: saving ? null : save,
          ),
        ],
      ),
    ),
  );
}
