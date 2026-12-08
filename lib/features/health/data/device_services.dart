import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DeviceServices {
  static const _channel = MethodChannel('anvia/device');

  static bool get supportsReminders =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> setLaunchDarkMode(bool dark) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setLaunchDarkMode', {'dark': dark});
    } on PlatformException catch (error) {
      debugPrint('Не удалось обновить заставку ANVIA: $error');
    } on MissingPluginException {
      // The app theme can still be applied without native splash support.
    }
  }

  static Future<Map<String, bool>> healthStatus({bool? enable}) async {
    if (!_isAndroid) return {};
    return await _channel.invokeMapMethod<String, bool>(
          enable == null ? 'healthStatus' : 'setHealthEnabled',
          enable == null ? null : {'enabled': enable},
        ) ??
        {};
  }

  static Future<void> openHealthConnectStore() =>
      _channel.invokeMethod<void>('openHealthConnectStore');

  static Future<Map<String, bool>> phoneStepsStatus({bool? enable}) async {
    if (!_isAndroid) return {};
    return await _channel.invokeMapMethod<String, bool>(
          enable == null ? 'phoneStepsStatus' : 'setPhoneStepsEnabled',
          enable == null ? null : {'enabled': enable},
        ) ??
        {};
  }

  static Future<bool> activitySourcesEnabled() async =>
      _isAndroid &&
      (await _channel.invokeMethod<bool>('activitySourcesEnabled') ?? false);

  static Future<void> setActivitySourcesEnabled(bool enabled) => _channel
      .invokeMethod<void>('setActivitySourcesEnabled', {'enabled': enabled});

  static Future<bool> samsungActivityConnected() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('samsungActivityConnected') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> samsungCaloriesAvailable() async =>
      _isAndroid &&
      (await _channel.invokeMethod<bool>('samsungCaloriesAvailable') ?? false);

  static Future<bool> connectSamsungCalories() async =>
      await _channel.invokeMethod<bool>('connectSamsungCalories') ?? false;

  static Future<int?> readSamsungCalories(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day + 1);
    try {
      return await _channel.invokeMethod<int>('readSamsungCalories', {
        'start': start.millisecondsSinceEpoch,
        'end': end.millisecondsSinceEpoch,
      });
    } on PlatformException catch (error) {
      debugPrint('Samsung Health: ${error.message}');
      return null;
    }
  }

  static Future<DailyDeviceHealth> readHealth(DateTime date) async {
    if (!_isAndroid) return const DailyDeviceHealth();
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day + 1);
    final data =
        await _channel.invokeMapMethod<String, Object?>('readHealth', {
          'start': start.millisecondsSinceEpoch,
          'end': end.millisecondsSinceEpoch,
        }) ??
        {};
    final sleep = data['sleep'] as Map<Object?, Object?>?;
    return DailyDeviceHealth(
      steps: (data['steps'] as num?)?.toInt(),
      heartRate: (data['heartRate'] as num?)?.toInt(),
      burnedCalories: (data['burnedCalories'] as num?)?.toInt(),
      readFailed: data['readFailed'] == true,
      sleepStages: {
        if (sleep != null)
          for (final entry in sleep.entries)
            entry.key as String: (entry.value as num).toInt(),
      },
    );
  }

  static bool get supportsDailySummary => _isAndroid;

  static Future<DailySummarySettings> loadDailySummary() async {
    final data = (await _channel.invokeMapMethod<String, Object>(
      'dailySummarySettings',
    ))!;
    return (
      enabled: data['enabled'] as bool,
      hour: data['hour'] as int,
      minute: data['minute'] as int,
      canRequestSteps: data['canRequestSteps'] as bool,
      stepsGranted: data['stepsGranted'] as bool,
      phoneStepsEnabled: data['phoneStepsEnabled'] == true,
    );
  }

  static Future<void> saveDailySummary({
    required bool enabled,
    required int hour,
    required int minute,
  }) => _channel.invokeMethod<void>('saveDailySummarySettings', {
    'enabled': enabled,
    'hour': hour,
    'minute': minute,
  });

  static Future<bool> allowSummarySteps() async =>
      await _channel.invokeMethod<bool>('allowSummarySteps') ?? false;

  static Future<List<ReminderSchedule>> loadReminderSchedule() async {
    final entries = await _channel.invokeListMethod<Map>('reminderSchedule');
    return [
      for (final entry in entries ?? const <Map>[])
        ReminderSchedule(
          title:
              entry['title'] as String? ??
              (entry['type'] == 'water' ? 'Пить воду' : 'Записать вес'),
          hour: entry['hour'] as int,
          minute: entry['minute'] as int,
          days: (entry['days'] as List).cast<int>().toSet(),
        ),
    ];
  }

  static Future<void> saveReminderSchedule(List<ReminderSchedule> entries) =>
      _channel.invokeMethod<void>('saveReminderSchedule', {
        'entries': [
          for (final entry in entries)
            {
              'title': entry.title,
              'hour': entry.hour,
              'minute': entry.minute,
              'days': entry.days.toList()..sort(),
            },
        ],
      });

  static Future<bool> remindersEnabled({bool? enable}) async {
    if (!supportsReminders) return false;
    return await _channel.invokeMethod<bool>(
          enable == null ? 'remindersEnabled' : 'setRemindersEnabled',
          enable == null ? null : {'enabled': enable},
        ) ??
        false;
  }
}

class DailyDeviceHealth {
  const DailyDeviceHealth({
    this.steps,
    this.heartRate,
    this.burnedCalories,
    this.readFailed = false,
    this.sleepStages = const {},
  });

  final int? steps;
  final int? heartRate;
  final int? burnedCalories;
  final bool readFailed;
  final Map<String, int> sleepStages;
}

class ReminderSchedule {
  const ReminderSchedule({
    required this.title,
    required this.hour,
    required this.minute,
    required this.days,
  });

  static const allDays = {1, 2, 3, 4, 5, 6, 7};
  static const maxEntries = 8;

  final String title;
  final int hour;
  final int minute;
  final Set<int> days;
}

typedef DailySummarySettings = ({
  bool enabled,
  int hour,
  int minute,
  bool canRequestSteps,
  bool stepsGranted,
  bool phoneStepsEnabled,
});
