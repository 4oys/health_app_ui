import 'package:flutter/material.dart';

import '../../../core/theme.dart';

class WaterTracker extends StatelessWidget {
  const WaterTracker({
    super.key,
    required this.volumeMl,
    required this.lastAddedMl,
    required this.goalMl,
    required this.onGoalChanged,
    required this.onAdd,
    required this.onUndo,
  });

  static const _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(10)),
  );
  static final _secondaryButton = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    shape: _buttonShape,
    side: const BorderSide(color: AppColors.cardOutline),
  );

  final int volumeMl;
  final int? lastAddedMl;
  final int goalMl;
  final ValueChanged<int> onGoalChanged;
  final ValueChanged<int> onAdd;
  final VoidCallback onUndo;

  Future<void> _showVolumeDialog(BuildContext context, {int? goal}) async {
    final onSubmit = goal == null ? onAdd : onGoalChanged;
    final volume = await showDialog<int>(
      context: context,
      builder: (_) => _VolumeDialog(initialGoal: goal),
    );
    if (context.mounted && volume != null) onSubmit(volume);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final progress = (volumeMl / goalMl).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Вода за день', style: theme.titleLarge)),
              IconButton(
                onPressed: lastAddedMl == null ? null : onUndo,
                tooltip: lastAddedMl == null
                    ? 'Нет добавлений для отмены'
                    : 'Отменить добавление $lastAddedMl мл',
                icon: const Icon(Icons.undo),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$volumeMl мл', style: theme.headlineMedium),
                    const SizedBox(height: 2),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        alignment: AlignmentDirectional.centerStart,
                      ),
                      onPressed: () => _showVolumeDialog(context, goal: goalMl),
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Цель на день: $goalMl мл'),
                          const Icon(Icons.edit_outlined, size: 16),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      progress == 1
                          ? 'Цель достигнута'
                          : 'Осталось ${goalMl - volumeMl} мл',
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 650),
                  curve: Curves.easeInOutCubic,
                  builder: (context, level, _) => CustomPaint(
                    size: const Size(66, 99),
                    painter: _BottlePainter(level),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: _buttonShape,
                ),
                onPressed: () => onAdd(250),
                child: const Text('+250 мл'),
              ),
              OutlinedButton(
                style: _secondaryButton,
                onPressed: () => onAdd(500),
                child: const Text('+500 мл'),
              ),
              OutlinedButton(
                style: _secondaryButton,
                onPressed: () => _showVolumeDialog(context),
                child: const Text('Свой объём'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VolumeDialog extends StatefulWidget {
  const _VolumeDialog({this.initialGoal});

  final int? initialGoal;

  @override
  State<_VolumeDialog> createState() => _VolumeDialogState();
}

class _VolumeDialogState extends State<_VolumeDialog> {
  final _form = GlobalKey<FormState>();
  late final _initialText = widget.initialGoal?.toString() ?? '';
  late final _controller = TextEditingController.fromValue(
    TextEditingValue(
      text: _initialText,
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: _initialText.length,
      ),
    ),
  );
  bool get _editingGoal => widget.initialGoal != null;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, int.parse(_controller.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_editingGoal ? 'Цель на день' : 'Свой объём'),
    scrollable: true,
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: _editingGoal ? 'Цель в мл' : 'Сколько выпили, мл',
        ),
        validator: (value) {
          final volume = int.tryParse(value?.trim() ?? '');
          return volume != null && volume > 0 && volume <= 100000
              ? null
              : 'Введите целое число от 1 до 100 000 мл';
        },
        onFieldSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        onPressed: _save,
        child: Text(_editingGoal ? 'Сохранить' : 'Добавить'),
      ),
    ],
  );
}

class _BottlePainter extends CustomPainter {
  const _BottlePainter(this.level);

  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 88, size.height / 132);

    final bottle = Path()
      ..moveTo(30, 20)
      ..lineTo(58, 20)
      ..lineTo(58, 31)
      ..cubicTo(58, 38, 74, 39, 74, 52)
      ..lineTo(74, 113)
      ..quadraticBezierTo(74, 127, 60, 127)
      ..lineTo(28, 127)
      ..quadraticBezierTo(14, 127, 14, 113)
      ..lineTo(14, 52)
      ..cubicTo(14, 39, 30, 38, 30, 31)
      ..close();

    canvas.drawPath(bottle, Paint()..color = const Color(0xFFEAF7F6));
    if (level > 0) {
      final surface = 127 - 98 * level;
      final waveHeight = level < .08 ? 3 * level / .08 : 3.0;
      final water = Path()
        ..moveTo(12, surface)
        ..cubicTo(
          32,
          surface - waveHeight,
          54,
          surface + waveHeight,
          76,
          surface,
        )
        ..lineTo(76, 128)
        ..lineTo(12, 128)
        ..close();
      canvas.save();
      canvas.clipPath(bottle);
      canvas.drawPath(
        water,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF75DCC8), Color(0xFF38A5B6)],
          ).createShader(Rect.fromLTRB(12, surface, 76, 128)),
      );
      canvas.restore();
    }
    canvas.drawPath(
      bottle,
      Paint()
        ..color = const Color(0xFF317C82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final tick = Paint()
      ..color = const Color(0xFF317C82)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (final y in [55.0, 79.0, 103.0]) {
      canvas.drawLine(Offset(59, y), Offset(67, y), tick);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(28, 7, 60, 21),
        const Radius.circular(4),
      ),
      Paint()..color = AppColors.green,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BottlePainter oldDelegate) => oldDelegate.level != level;
}
