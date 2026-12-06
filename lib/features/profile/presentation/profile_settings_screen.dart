import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/data/device_services.dart';
import '../../help/presentation/help_screen.dart';

String _themeLabel(ThemeMode mode) =>
    mode == ThemeMode.light ? 'Светлая' : 'Тёмная';

class ProfileSettingsScreen extends StatelessWidget {
  const ProfileSettingsScreen({
    super.key,
    required this.onExit,
    required this.onTemplates,
    required this.themeMode,
    required this.onThemeChanged,
    required this.healthConnected,
    required this.healthAvailable,
    required this.healthPartial,
    required this.reminders,
    required this.onHealthChanged,
    required this.onRemindersChanged,
  });

  final VoidCallback onExit;
  final VoidCallback onTemplates;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final bool healthConnected;
  final bool healthAvailable;
  final bool healthPartial;
  final bool reminders;
  final ValueChanged<bool>? onHealthChanged;
  final ValueChanged<bool>? onRemindersChanged;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
    children: [
      AppCard(
        child: Column(
          children: [
            Semantics(
              container: true,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Тема'),
                subtitle: Text(_themeLabel(themeMode)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final mode = await showDialog<ThemeMode>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: const Text('Тема'),
                      children: [
                        for (final option in [ThemeMode.light, ThemeMode.dark])
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(context, option),
                            child: Row(
                              children: [
                                Expanded(child: Text(_themeLabel(option))),
                                if (option == themeMode)
                                  const Icon(Icons.check),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                  if (context.mounted && mode != null && mode != themeMode) {
                    onThemeChanged(mode);
                  }
                },
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Health Connect'),
              subtitle: Text(
                !healthAvailable
                    ? 'Доступно на Android 14 и новее'
                    : healthPartial
                    ? 'Часть показателей разрешена'
                    : 'Шаги, пульс, фазы сна и активные калории',
              ),
              value: healthConnected,
              onChanged: healthAvailable ? onHealthChanged : null,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Напоминания'),
              subtitle: const Text('Вес около 08:00, вода около 11:00 и 16:00'),
              value: reminders,
              onChanged: DeviceServices.supportsReminders
                  ? onRemindersChanged
                  : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: onTemplates,
              leading: const Icon(Icons.calendar_view_week),
              title: const Text('Шаблоны приёмов пищи'),
              trailing: const Icon(Icons.chevron_right),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const HelpScreen()),
              ),
              leading: const Icon(Icons.help_outline),
              title: const Text('Помощь и вопросы'),
              trailing: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        onPressed: onExit,
        icon: const Icon(Icons.logout),
        label: const Text('Выйти из аккаунта'),
      ),
    ],
  );
}
