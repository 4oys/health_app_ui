import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../health/data/device_services.dart';
import '../../help/presentation/help_screen.dart';
import 'daily_summary_screen.dart';
import 'reminder_settings_screen.dart';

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
    required this.onSamsungCalories,
    required this.phoneStepsAvailable,
    required this.phoneStepsEnabled,
    required this.onPhoneStepsChanged,
    required this.healthPartial,
    required this.healthInstallRequired,
    required this.onInstallHealth,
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
  final VoidCallback? onSamsungCalories;
  final bool phoneStepsAvailable;
  final bool phoneStepsEnabled;
  final ValueChanged<bool>? onPhoneStepsChanged;
  final bool healthPartial;
  final bool healthInstallRequired;
  final VoidCallback onInstallHealth;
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
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Тема'),
              subtitle: Text(_themeLabel(themeMode)),
              trailing: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    tooltip: 'Светлая тема',
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    tooltip: 'Тёмная тема',
                  ),
                ],
                selected: {themeMode},
                onSelectionChanged: (selection) =>
                    onThemeChanged(selection.single),
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Источники активности'),
              children: [
                if (healthInstallRequired)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Health Connect'),
                    subtitle: const Text(
                      'Установить или обновить в Google Play',
                    ),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: onInstallHealth,
                  )
                else
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Health Connect'),
                    subtitle: Text(
                      !healthAvailable
                          ? 'Недоступно на этом устройстве'
                          : healthPartial
                          ? 'Часть показателей разрешена'
                          : 'Шаги, пульс, фазы сна и активные калории',
                    ),
                    value: healthConnected,
                    onChanged: healthAvailable ? onHealthChanged : null,
                  ),
                if (onSamsungCalories != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Samsung Health'),
                    subtitle: const Text('Шаги и потраченные калории'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onSamsungCalories,
                  ),
                if (phoneStepsAvailable)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Шаги с телефона'),
                    subtitle: const Text(
                      'Считать шаги, если их нет в Health Connect',
                    ),
                    value: phoneStepsEnabled,
                    onChanged: onPhoneStepsChanged,
                  ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Напоминания'),
                    subtitle: const Text('Расписание и итоги дня'),
                    onTap: DeviceServices.supportsReminders
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _RemindersMenu(enabled: reminders),
                            ),
                          )
                        : null,
                  ),
                ),
                Semantics(
                  label: 'Уведомления ANVIA',
                  child: Switch(
                    value: reminders,
                    onChanged: DeviceServices.supportsReminders
                        ? onRemindersChanged
                        : null,
                  ),
                ),
              ],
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

class _RemindersMenu extends StatelessWidget {
  const _RemindersMenu({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Напоминания')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Расписание напоминаний'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReminderSettingsScreen(enabled: enabled),
                  ),
                ),
              ),
              if (DeviceServices.supportsDailySummary) ...[
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Итоги дня'),
                  subtitle: const Text('Уведомление о дневных целях'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          DailySummaryScreen(notificationsEnabled: enabled),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
