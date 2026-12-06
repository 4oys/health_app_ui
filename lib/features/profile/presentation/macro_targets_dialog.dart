import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../health/domain/models.dart';

class MacroTargetsDialog extends StatefulWidget {
  const MacroTargetsDialog({
    super.key,
    required this.current,
    required this.isManual,
    required this.onSave,
  });

  final MacroTargets current;
  final bool isManual;
  final Future<bool> Function(MacroTargets?) onSave;

  @override
  State<MacroTargetsDialog> createState() => _MacroTargetsDialogState();
}

class _MacroTargetsDialogState extends State<MacroTargetsDialog> {
  late final _protein = TextEditingController(
    text: widget.current.protein.toString(),
  );
  late final _fat = TextEditingController(text: widget.current.fat.toString());
  late final _carbs = TextEditingController(
    text: widget.current.carbs.toString(),
  );
  bool _saving = false;

  MacroTargets? get _targets {
    final protein = int.tryParse(_protein.text);
    final fat = int.tryParse(_fat.text);
    final carbs = int.tryParse(_carbs.text);
    if (protein == null || fat == null || carbs == null) return null;
    return (protein: protein, fat: fat, carbs: carbs);
  }

  @override
  void dispose() {
    _protein.dispose();
    _fat.dispose();
    _carbs.dispose();
    super.dispose();
  }

  Future<void> _save(MacroTargets? targets) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(targets);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    return AlertDialog(
      scrollable: true,
      title: const Text('Нормы БЖУ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field('Белки', _protein, TextInputAction.next),
          const SizedBox(height: 12),
          _field('Жиры', _fat, TextInputAction.next),
          const SizedBox(height: 12),
          _field('Углеводы', _carbs, TextInputAction.done),
        ],
      ),
      actions: [
        if (widget.isManual)
          TextButton(
            onPressed: _saving ? null : () => _save(null),
            child: const Text('Рассчитывать автоматически'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _saving || targets == null ? null : () => _save(targets),
          child: const Text('Сохранить'),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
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
    decoration: InputDecoration(labelText: label, suffixText: 'г'),
    onChanged: (_) => setState(() {}),
  );
}
