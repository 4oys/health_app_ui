import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CalorieTargetDialog extends StatefulWidget {
  const CalorieTargetDialog({
    super.key,
    required this.currentCalories,
    required this.isManual,
    required this.onSave,
  });

  final int currentCalories;
  final bool isManual;
  final Future<bool> Function(int?) onSave;

  @override
  State<CalorieTargetDialog> createState() => _CalorieTargetDialogState();
}

class _CalorieTargetDialogState extends State<CalorieTargetDialog> {
  late final _controller = TextEditingController(
    text: widget.currentCalories.toString(),
  );
  int? get _calories => int.tryParse(_controller.text);
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save(int? calories) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await widget.onSave(calories);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Норма калорий'),
    content: TextField(
      controller: _controller,
      enabled: !_saving,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      decoration: const InputDecoration(
        labelText: 'Калории в день',
        suffixText: 'ккал',
      ),
      onChanged: (_) => setState(() {}),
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
        onPressed: _saving || (_calories ?? 0) <= 0
            ? null
            : () => _save(_calories),
        child: const Text('Сохранить'),
      ),
    ],
  );
}
