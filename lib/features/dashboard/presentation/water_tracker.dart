import 'package:flutter/material.dart';

import '../../../core/theme.dart';

class WaterTracker extends StatelessWidget {
  const WaterTracker({
    super.key,
    required this.volumeMl,
    required this.onAdd,
    required this.onUndo,
  });

  static const _goalMl = 2000;

  final int volumeMl;
  final ValueChanged<int> onAdd;
  final VoidCallback onUndo;

  Future<void> _addCustomVolume(BuildContext context) async {
    final onSubmit = onAdd;
    final volume = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomVolumeDialog(),
    );
    if (context.mounted && volume != null) onSubmit(volume);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final progress = (volumeMl / _goalMl).clamp(0.0, 1.0);
    return WhiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Вода за день', style: theme.titleLarge)),
              if (volumeMl > 0)
                IconButton(
                  onPressed: onUndo,
                  tooltip: 'Убрать 250 мл',
                  icon: const Icon(Icons.undo),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$volumeMl мл', style: theme.headlineMedium),
                    const SizedBox(height: 2),
                    const Text('Цель на день: 2 л'),
                    const SizedBox(height: 6),
                    Text(
                      progress == 1
                          ? 'Цель достигнута'
                          : 'Осталось ${_goalMl - volumeMl} мл',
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
                    size: const Size(88, 132),
                    painter: _BottlePainter(level),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton.tonal(
                onPressed: () => onAdd(250),
                child: const Text('+250 мл'),
              ),
              FilledButton.tonal(
                onPressed: () => onAdd(500),
                child: const Text('+500 мл'),
              ),
              OutlinedButton(
                onPressed: () => _addCustomVolume(context),
                child: const Text('Свой объём'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomVolumeDialog extends StatefulWidget {
  const _CustomVolumeDialog();

  @override
  State<_CustomVolumeDialog> createState() => _CustomVolumeDialogState();
}

class _CustomVolumeDialogState extends State<_CustomVolumeDialog> {
  final _form = GlobalKey<FormState>();
  int? _volume;

  void _save() {
    if (_form.currentState!.validate()) Navigator.pop(context, _volume);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Свой объём'),
    scrollable: true,
    content: Form(
      key: _form,
      child: TextFormField(
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(hintText: 'Сколько выпили, мл'),
        validator: (_) {
          final volume = _volume;
          return volume != null && volume > 0 && volume <= 100000
              ? null
              : 'Введите целое число от 1 до 100 000 мл';
        },
        onChanged: (value) => _volume = int.tryParse(value),
        onFieldSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(onPressed: _save, child: const Text('Добавить')),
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
