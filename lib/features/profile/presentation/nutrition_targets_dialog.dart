import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../health/domain/calculations.dart';
import '../../health/domain/models.dart';

class NutritionTargetsDialog extends StatefulWidget {
  const NutritionTargetsDialog({
    super.key,
    required this.user,
    required this.onSave,
  });

  final UserProfile user;
  final Future<bool> Function(int?, MacroTargets?) onSave;

  @override
  State<NutritionTargetsDialog> createState() => _NutritionTargetsDialogState();
}

class _NutritionTargetsDialogState extends State<NutritionTargetsDialog> {
  late final _current = HealthCalculations.nutritionTargets(widget.user);
  late final _calories = TextEditingController(text: '${_current.calories}');
  late final _protein = TextEditingController(text: '${_current.protein}');
  late final _fat = TextEditingController(text: '${_current.fat}');
  late final _carbs = TextEditingController(text: '${_current.carbs}');
  late bool _manualCalories = widget.user.manualCalorieTarget != null;
  late bool _manualMacros = widget.user.manualMacroTargets != null;
  bool _saving = false;

  MacroTargets? get _macros {
    final protein = int.tryParse(_protein.text);
    final fat = int.tryParse(_fat.text);
    final carbs = int.tryParse(_carbs.text);
    if (protein == null || fat == null || carbs == null) return null;
    return (protein: protein, fat: fat, carbs: carbs);
  }

  @override
  void dispose() {
    _calories.dispose();
    _protein.dispose();
    _fat.dispose();
    _carbs.dispose();
    super.dispose();
  }

  Future<void> _save(int? calories, MacroTargets? macros) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(calories, macros);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final calories = _manualCalories ? int.tryParse(_calories.text) : null;
    final macros = _manualMacros ? _macros : null;
    final canSave =
        (!_manualCalories || (calories ?? 0) > 0) &&
        (!_manualMacros || macros != null);
    final automatic = HealthCalculations.nutritionTargets(
      widget.user.copyWith(
        manualCalorieTarget: calories,
        resetCalorieTarget: calories == null || calories <= 0,
        resetMacroTargets: true,
      ),
    );
    return AlertDialog(
      scrollable: true,
      title: const Text('Дневные цели КБЖУ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Калории вручную'),
            value: _manualCalories,
            onChanged: _saving
                ? null
                : (value) => setState(() => _manualCalories = value),
          ),
          if (_manualCalories)
            _field('Калории', _calories, 'ккал', TextInputAction.done)
          else
            Text('${automatic.calories} ккал · Автоматически'),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('БЖУ вручную'),
            value: _manualMacros,
            onChanged: _saving
                ? null
                : (value) => setState(() {
                    if (value) {
                      _protein.text = '${automatic.protein}';
                      _fat.text = '${automatic.fat}';
                      _carbs.text = '${automatic.carbs}';
                    }
                    _manualMacros = value;
                  }),
          ),
          if (_manualMacros) ...[
            _field('Белки', _protein, 'г', TextInputAction.next),
            const SizedBox(height: 12),
            _field('Жиры', _fat, 'г', TextInputAction.next),
            const SizedBox(height: 12),
            _field('Углеводы', _carbs, 'г', TextInputAction.done),
          ] else
            Text(
              'Белки ${automatic.protein} г · Жиры ${automatic.fat} г · Углеводы ${automatic.carbs} г',
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _saving || !canSave ? null : () => _save(calories, macros),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String unit,
    TextInputAction action,
  ) => TextField(
    controller: controller,
    enabled: !_saving,
    keyboardType: TextInputType.number,
    textInputAction: action,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(5),
    ],
    decoration: InputDecoration(labelText: label, suffixText: unit),
    onChanged: (_) => setState(() {}),
  );
}
