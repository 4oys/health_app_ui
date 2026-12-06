import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/data/device_services.dart';

const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key, required this.enabled});

  final bool enabled;

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen> {
  late Future<List<ReminderSchedule>> _entries =
      DeviceServices.loadReminderSchedule();
  bool _saving = false;

  Future<void> _save(List<ReminderSchedule> entries) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await DeviceServices.saveReminderSchedule(entries);
      if (mounted) {
        setState(() {
          _entries = Future.value(entries);
        });
      }
    } catch (error) {
      debugPrint('Расписание напоминаний ANVIA: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить расписание.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(List<ReminderSchedule> entries, {int? index}) async {
    final entry = await showModalBottomSheet<ReminderSchedule>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _ReminderEditor(entry: index == null ? null : entries[index]),
    );
    if (!mounted || entry == null) return;
    final updated = [...entries];
    if (index == null) {
      updated.add(entry);
    } else {
      updated[index] = entry;
    }
    await _save(updated);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Расписание напоминаний')),
    body: FutureBuilder<List<ReminderSchedule>>(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() {
                _entries = DeviceServices.loadReminderSchedule();
              }),
              child: const Text('Повторить загрузку расписания'),
            ),
          );
        }
        final entries = snapshot.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (!widget.enabled)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  'Уведомления выключены. Расписание можно настроить заранее.',
                ),
              ),
            if (entries.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text('Напоминаний пока нет.'),
              ),
            for (final (index, entry) in entries.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ListTile(
                    leading: const Icon(Icons.notifications_none),
                    title: Text(entry.title),
                    subtitle: Text(
                      '${_formatTime(context, entry)} · '
                      '${entry.days.length == 7 ? 'Каждый день' : [for (final (index, day) in _weekdays.indexed)
                              if (entry.days.contains(index + 1)) day].join(', ')}',
                    ),
                    onTap: _saving ? null : () => _edit(entries, index: index),
                    trailing: IconButton(
                      tooltip: 'Удалить напоминание',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: _saving
                          ? null
                          : () => _save([...entries]..removeAt(index)),
                    ),
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed:
                  _saving || entries.length >= ReminderSchedule.maxEntries
                  ? null
                  : () => _edit(entries),
              icon: const Icon(Icons.add),
              label: const Text('Добавить напоминание'),
            ),
            if (entries.length >= ReminderSchedule.maxEntries)
              const Text('Можно добавить до 8 напоминаний.'),
          ],
        );
      },
    ),
  );
}

String _formatTime(BuildContext context, ReminderSchedule entry) =>
    TimeOfDay(hour: entry.hour, minute: entry.minute).format(context);

class _ReminderEditor extends StatefulWidget {
  const _ReminderEditor({this.entry});

  final ReminderSchedule? entry;

  @override
  State<_ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<_ReminderEditor> {
  late final _title = TextEditingController(text: widget.entry?.title);
  late TimeOfDay _time = widget.entry == null
      ? const TimeOfDay(hour: 11, minute: 0)
      : TimeOfDay(hour: widget.entry!.hour, minute: widget.entry!.minute);
  late final _days = {...widget.entry?.days ?? ReminderSchedule.allDays};

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.entry == null
                ? 'Новое напоминание'
                : 'Редактировать напоминание',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Название напоминания',
            ),
            onChanged: (_) => setState(() {}),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: const Text('Время'),
            trailing: Text(_time.format(context)),
            onTap: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _time,
              );
              if (mounted && time != null) setState(() => _time = time);
            },
          ),
          const Text('Дни недели'),
          Wrap(
            spacing: 6,
            children: [
              for (final (index, day) in _weekdays.indexed)
                FilterChip(
                  label: Text(day),
                  showCheckmark: false,
                  selected: _days.contains(index + 1),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _days.add(index + 1);
                    } else {
                      _days.remove(index + 1);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _days.isEmpty || _title.text.trim().isEmpty
                ? null
                : () => Navigator.pop(
                    context,
                    ReminderSchedule(
                      title: _title.text.trim(),
                      hour: _time.hour,
                      minute: _time.minute,
                      days: _days,
                    ),
                  ),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    ),
  );
}
