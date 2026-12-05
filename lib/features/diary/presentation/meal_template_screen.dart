import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/domain/models.dart';
import 'diary_screen.dart';
import 'meal_icon.dart';

const _dayLabels = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const _allDays = {1, 2, 3, 4, 5, 6, 7};
const _defaultName = 'По умолчанию';

String _daySummary(Set<int> days) => days.isEmpty
    ? 'Нет назначенных дней'
    : days.length == 7
    ? 'Все дни'
    : [
        for (final day in _allDays)
          if (days.contains(day)) _dayLabels[day - 1],
      ].join(', ');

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
  late MealTemplates templates = widget.templates;
  bool saving = false;

  Future<bool> apply(MealTemplates value) async {
    if (saving) return false;
    setState(() => saving = true);
    final saved = await widget.onSave(value);
    if (!mounted) return saved;
    setState(() {
      saving = false;
      if (saved) templates = value;
    });
    return saved;
  }

  Future<void> edit([MealTemplate? existing]) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _TemplateEditor(
            existing: existing,
            templates: templates,
            onSave: (template) => apply(templates.assign(template)),
          ),
        ),
      );

  Future<void> delete(MealTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить шаблон?'),
        content: const Text(
          'Для его дней снова будет действовать стандартный шаблон. Записи в дневнике сохранятся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await apply(templates.remove(template.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final assigned = {
      for (final template in templates.custom) ...template.days,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Шаблоны приёмов пищи')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Шаблон задаёт карточки для выбранных дней недели.'),
            const SizedBox(height: 16),
            _summary(
              _defaultName,
              defaultMeals,
              _allDays.difference(assigned),
              const Icon(Icons.calendar_today_outlined),
            ),
            for (final template in templates.custom) ...[
              const SizedBox(height: 12),
              _summary(
                template.name,
                template.meals,
                template.days,
                PopupMenuButton<String>(
                  enabled: !saving,
                  tooltip: 'Действия с шаблоном',
                  onSelected: (action) {
                    if (action == 'edit') {
                      edit(template);
                    } else {
                      delete(template);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Редактировать')),
                    PopupMenuItem(value: 'delete', child: Text('Удалить')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              text: 'Создать шаблон',
              icon: Icons.add,
              onPressed: saving ? null : () => edit(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(
    String name,
    List<String> meals,
    Set<int> days,
    Widget action,
  ) => WhiteCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                _daySummary(days),
                style: const TextStyle(color: AppColors.green),
              ),
              const SizedBox(height: 4),
              Text(
                meals.isEmpty
                    ? 'Без запланированных приёмов'
                    : meals.join(' · '),
              ),
            ],
          ),
        ),
        action,
      ],
    ),
  );
}

class _TemplateEditor extends StatefulWidget {
  const _TemplateEditor({
    required this.existing,
    required this.templates,
    required this.onSave,
  });
  final MealTemplate? existing;
  final MealTemplates templates;
  final Future<bool> Function(MealTemplate) onSave;

  @override
  State<_TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends State<_TemplateEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.existing?.name ?? '');
  late final meals = List.of(widget.existing?.meals ?? defaultMeals);
  late final days = Set.of(widget.existing?.days ?? <int>{});
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> putMeal([int? index]) async {
    final meal = await showMealNameDialog(
      context,
      initialName: index == null ? '' : meals[index],
    );
    if (!mounted || meal == null) return;
    if (meals.asMap().entries.any(
      (row) =>
          row.key != index && row.value.toLowerCase() == meal.toLowerCase(),
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Такое название уже есть в шаблоне.')),
      );
      return;
    }
    setState(() {
      if (index == null) {
        meals.add(meal);
      } else {
        meals[index] = meal;
      }
    });
  }

  void reorderMeal(int oldIndex, int newIndex) => setState(() {
    final meal = meals.removeAt(oldIndex);
    meals.insert(newIndex, meal);
  });

  String? validateName(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (normalized.isEmpty) return 'Введите название шаблона';
    if (normalized == _defaultName.toLowerCase() ||
        widget.templates.custom.any(
          (template) =>
              template.id != widget.existing?.id &&
              template.name.toLowerCase() == normalized,
        )) {
      return 'Выберите другое название';
    }
    return null;
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    final reassign = widget.templates.custom.any(
      (template) =>
          template.id != widget.existing?.id &&
          template.days.intersection(days).isNotEmpty,
    );
    if (reassign) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Переназначить дни?'),
          content: const Text(
            'Некоторые выбранные дни уже назначены другому шаблону. Для них будет действовать этот шаблон.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Переназначить'),
            ),
          ],
        ),
      );
      if (!mounted || confirm != true || saving) return;
    }
    setState(() => saving = true);
    final saved = await widget.onSave(
      MealTemplate(
        id:
            widget.existing?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: name.text.trim(),
        meals: List.of(meals),
        days: Set.of(days),
      ),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Создать шаблон' : 'Редактировать шаблон',
        ),
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(24),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverList.list(
                      children: [
                        TextFormField(
                          controller: name,
                          enabled: !saving,
                          maxLength: 40,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Название шаблона',
                          ),
                          validator: validateName,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Дни недели',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final day in _allDays)
                              FilterChip(
                                label: Text(_dayLabels[day - 1]),
                                selected: days.contains(day),
                                onSelected: saving
                                    ? null
                                    : (selected) => setState(() {
                                        if (selected) {
                                          days.add(day);
                                        } else {
                                          days.remove(day);
                                        }
                                      }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'В невыбранные дни продолжит действовать назначенный ранее шаблон или стандартный.',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Порядок приёмов пищи',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (meals.isNotEmpty) ...[
                          const Text(
                            'Потяните за полоски справа, чтобы изменить порядок. Смахните карточку влево, чтобы убрать.',
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                    SliverReorderableList(
                      itemCount: meals.length,
                      onReorderItem: reorderMeal,
                      itemBuilder: (context, index) {
                        final meal = meals[index];
                        return Padding(
                          key: ValueKey(meal),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Dismissible(
                            key: ValueKey(meal),
                            direction: saving
                                ? DismissDirection.none
                                : DismissDirection.endToStart,
                            onDismissed: (_) =>
                                setState(() => meals.remove(meal)),
                            background: Container(
                              alignment: AlignmentDirectional.centerEnd,
                              padding: const EdgeInsetsDirectional.only(
                                end: 20,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .errorContainer,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Убрать',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onErrorContainer,
                                ),
                              ),
                            ),
                            child: ReorderableDelayedDragStartListener(
                              index: index,
                              enabled: !saving,
                              child: WhiteCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    MealIcon(meal: meal),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(meal)),
                                    IconButton(
                                      onPressed: saving
                                          ? null
                                          : () => putMeal(index),
                                      tooltip: 'Переименовать $meal',
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    ReorderableDragStartListener(
                                      index: index,
                                      enabled: !saving,
                                      child: const Tooltip(
                                        message: 'Перетащить приём пищи',
                                        child: SizedBox(
                                          width: 40,
                                          height: 48,
                                          child: Icon(Icons.drag_handle),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    SliverList.list(
                      children: [
                        OutlinedButton.icon(
                          onPressed: saving ? null : () => putMeal(),
                          icon: const Icon(Icons.add),
                          label: const Text('Добавить приём пищи'),
                        ),
                        const SizedBox(height: 12),
                        PrimaryButton(
                          text: saving ? 'Сохранение…' : 'Сохранить шаблон',
                          onPressed: saving ? null : save,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
