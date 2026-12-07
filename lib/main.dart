import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme.dart';
import 'features/dashboard/presentation/dashboard_screen.dart';
import 'features/diary/presentation/diary_screen.dart';
import 'features/diary/presentation/meal_template_screen.dart';
import 'features/health/data/local_health_store.dart';
import 'features/health/data/device_services.dart';
import 'features/health/domain/calculations.dart';
import 'features/health/domain/models.dart';
import 'features/health/presentation/analytics_screen.dart';
import 'features/profile/presentation/nutrition_targets_dialog.dart';
import 'features/profile/presentation/profile_settings_screen.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();
  runApp(HealthUiApp(onReady: binding.allowFirstFrame));
}

class HealthUiApp extends StatefulWidget {
  const HealthUiApp({super.key, this.onReady});

  final VoidCallback? onReady;
  @override
  State<HealthUiApp> createState() => _HealthUiAppState();
}

class _HealthUiAppState extends State<HealthUiApp> {
  int step = -1;
  ThemeMode themeMode = ThemeMode.dark;
  LocalHealthStore? store;
  bool busy = false;
  final entries = <FoodEntry>[];
  final water = <String, WaterIntake>{};
  int waterGoalMl = LocalHealthStore.defaultWaterGoalMl;
  MealTemplates templates = const MealTemplates();

  @override
  void initState() {
    super.initState();
    unawaited(load().whenComplete(() => widget.onReady?.call()));
  }

  Future<void> load() async {
    try {
      final local = store ??= await LocalHealthStore.open();
      final saved = await local.loadProfile();
      final savedTheme = await local.loadThemeMode();
      final loadedMode = savedTheme == 'light'
          ? ThemeMode.light
          : ThemeMode.dark;
      await DeviceServices.setLaunchDarkMode(loadedMode == ThemeMode.dark);
      final savedEntries = await local.loadEntries();
      final savedWater = await local.loadWater();
      final savedWaterGoal = await local.loadWaterGoal();
      final savedTemplates = await local.loadTemplates();
      if (!mounted) return;
      setState(() {
        profile = saved.profile ?? const UserProfile();
        themeMode = loadedMode;
        entries
          ..clear()
          ..addAll(savedEntries);
        water
          ..clear()
          ..addAll(savedWater);
        waterGoalMl = savedWaterGoal;
        templates = savedTemplates;
        step = saved.active ? 4 : 0;
      });
    } catch (error) {
      debugPrint('Не удалось открыть хранилище ANVIA: $error');
      if (mounted) setState(() => step = -2);
    }
  }

  Future<void> openProfile(UserProfile user) async {
    if (busy) return;
    busy = true;
    try {
      await store!.saveProfile(user);
      await load();
    } catch (error) {
      debugPrint('Не удалось сохранить профиль: $error');
      if (mounted) setState(() => step = -2);
    } finally {
      busy = false;
    }
  }

  UserProfile profile = const UserProfile();
  UserProfile? registrationProfile;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ANVIA',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: themeMode,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: switch (step) {
      -1 => const Scaffold(body: Center(child: CircularProgressIndicator())),
      -2 => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Не удалось открыть локальные данные.'),
              TextButton(
                onPressed: () {
                  setState(() => step = -1);
                  load();
                },
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      ),
      0 => WelcomeScreen(
        onStart: () => setState(() => step = 2),
        onSignIn: () => setState(() => step = 1),
      ),
      1 => AccountScreen(
        isRegistration: false,
        onBack: () => setState(() => step = 0),
        onSwitch: () => setState(() => step = 2),
        onContinue: (_, _) => openProfile(profile),
      ),
      2 => AccountScreen(
        isRegistration: true,
        onBack: () => setState(() => step = 0),
        onSwitch: () => setState(() => step = 1),
        onContinue: (name, email) => setState(() {
          registrationProfile = profile.copyWith(name: name, email: email);
          step = 3;
        }),
      ),
      3 => SetupScreen(
        user: registrationProfile ?? profile,
        onBack: () => setState(() => step = 2),
        onContinue: openProfile,
      ),
      _ => AppShell(
        user: profile,
        store: store!,
        entries: entries,
        water: water,
        waterGoalMl: waterGoalMl,
        themeMode: themeMode,
        onThemeChanged: (value) => setState(() => themeMode = value),
        onWaterGoalChanged: (value) => setState(() => waterGoalMl = value),
        templates: templates,
        onTemplatesChanged: (value) => setState(() => templates = value),
        onProfileChanged: (value) => setState(() => profile = value),
        onExit: () => setState(() => step = 0),
      ),
    },
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onStart,
    required this.onSignIn,
  });
  final VoidCallback onStart;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Spacer(),
            Image.asset('assets/logo.png', width: 88, height: 88),
            const SizedBox(height: 24),
            Text('ANVIA', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Твой путь к здоровью',
              style: TextStyle(color: context.colors.muted, fontSize: 16),
            ),
            const Spacer(),
            PrimaryButton(text: 'Начать', onPressed: onStart),
            TextButton(
              onPressed: onSignIn,
              child: const Text('У меня уже есть аккаунт'),
            ),
          ],
        ),
      ),
    ),
  );
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.isRegistration,
    required this.onBack,
    required this.onSwitch,
    required this.onContinue,
  });
  final bool isRegistration;
  final VoidCallback onBack;
  final VoidCallback onSwitch;
  final void Function(String name, String email) onContinue;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController(text: 'Александр');
  final email = TextEditingController();
  final password = TextEditingController();
  bool visible = false;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: BackButton(onPressed: widget.onBack)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          Text(
            'ANVIA',
            style: TextStyle(
              color: context.colors.green,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.isRegistration ? 'Создать аккаунт' : 'Войти',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 24),
          AppCard(
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  if (widget.isRegistration) ...[
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Ваше имя'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Введите имя'
                          : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Электронная почта',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    obscureText: !visible,
                    decoration: InputDecoration(
                      labelText: 'Пароль',
                      suffixIcon: IconButton(
                        tooltip: visible ? 'Скрыть пароль' : 'Показать пароль',
                        onPressed: () => setState(() => visible = !visible),
                        icon: Icon(
                          visible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    text: widget.isRegistration
                        ? 'Продолжить к настройке'
                        : 'Войти',
                    onPressed: () {
                      widget.onContinue(
                        name.text.trim().isEmpty
                            ? 'Александр'
                            : name.text.trim(),
                        email.text.trim(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: widget.onSwitch,
            child: Text(
              widget.isRegistration
                  ? 'Уже есть аккаунт? Войти'
                  : 'Нет аккаунта? Создать',
            ),
          ),
        ],
      ),
    ),
  );
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.user,
    this.editing = false,
    required this.onBack,
    required this.onContinue,
  });
  final UserProfile user;
  final bool editing;
  final VoidCallback onBack;
  final ValueChanged<UserProfile> onContinue;
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

String _activityKey(String value) => switch (value) {
  'Минимальный' => 'Минимальная',
  'Лёгкий' => 'Лёгкая',
  'Умеренный' => 'Умеренная',
  'Высокий' => 'Высокая',
  'Очень высокий' => 'Очень высокая',
  _ => value,
};

class _SetupScreenState extends State<SetupScreen> {
  final formKey = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.user.name);
  late final email = TextEditingController(text: widget.user.email);
  late final age = TextEditingController(text: widget.user.age.toString());
  late final height = TextEditingController(
    text: widget.user.heightCm.toStringAsFixed(0),
  );
  late final weight = TextEditingController(
    text: widget.user.weightKg.toStringAsFixed(1),
  );
  late final target = TextEditingController(
    text: widget.user.targetKg.toStringAsFixed(1),
  );
  late Goal goal = widget.user.goal;
  late String sex = widget.user.sex;
  late String activityLevel = widget.user.activityLevel;
  @override
  void dispose() {
    name.dispose();
    email.dispose();
    age.dispose();
    height.dispose();
    weight.dispose();
    target.dispose();
    super.dispose();
  }

  String? validNumber(String? value) {
    final number = double.tryParse((value ?? '').replaceAll(',', '.'));
    return number == null || !number.isFinite || number <= 0 || number > 300
        ? 'Введите корректное значение'
        : null;
  }

  double number(TextEditingController controller) =>
      double.parse(controller.text.replaceAll(',', '.'));
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: BackButton(onPressed: widget.onBack)),
    body: SafeArea(
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
        children: [
          Text(
            widget.editing ? 'Редактировать профиль' : 'Настройка профиля',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 20),
          AppCard(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.editing) ...[
                    TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Имя'),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? 'Введите имя' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Электронная почта',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: sex,
                    style: Theme.of(context).textTheme.bodyLarge,
                    decoration: const InputDecoration(labelText: 'Пол'),
                    items: ['Мужской', 'Женский']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => sex = value ?? sex),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: age,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Возраст, лет',
                    ),
                    validator: (value) {
                      final years = int.tryParse(value ?? '');
                      return years == null || years < 18 || years > 120
                          ? 'Укажите возраст от 18 до 120 лет'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: height,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Рост, см'),
                    validator: validNumber,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: weight,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Текущий вес, кг',
                    ),
                    validator: validNumber,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: target,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Желаемый вес, кг',
                    ),
                    validator: validNumber,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Цель',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in Goal.values)
                        ChoiceChip(
                          label: Text(option.title),
                          selected: goal == option,
                          onSelected: (_) => setState(() => goal = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Уровень активности',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (final option in const [
                    (
                      'Минимальная',
                      'Сидячая работа, почти нет прогулок и тренировок.',
                    ),
                    (
                      'Лёгкая',
                      'Прогулки или лёгкие тренировки 1–2 раза в неделю.',
                    ),
                    (
                      'Умеренная',
                      'Тренировки или активные прогулки 3–4 раза в неделю.',
                    ),
                    ('Высокая', 'Интенсивные тренировки 5–6 раз в неделю.'),
                    (
                      'Очень высокая',
                      'Физическая работа или тяжёлые тренировки каждый день.',
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => activityLevel = option.$1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Icon(
                                _activityKey(activityLevel) ==
                                        _activityKey(option.$1)
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: context.colors.green,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.$1,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      option.$2,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    text: widget.editing
                        ? 'Сохранить профиль'
                        : 'Открыть главную',
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        widget.onContinue(
                          widget.user.copyWith(
                            name: name.text.trim(),
                            email: email.text.trim(),
                            age: int.parse(age.text),
                            sex: sex,
                            heightCm: number(height),
                            weightKg: number(weight),
                            targetKg: number(target),
                            goal: goal,
                            activityLevel: activityLevel,
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

const _catalog = <Product>[
  Product(
    id: 1,
    name: 'Овсяная каша',
    kcal: 112,
    protein: 3.6,
    fat: 4,
    carbs: 15.2,
  ),
  Product(
    id: 2,
    name: 'Куриная грудка',
    kcal: 165,
    protein: 31,
    fat: 3.6,
    carbs: 0,
  ),
];

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.onExit,
    required this.user,
    required this.store,
    required this.entries,
    required this.water,
    required this.waterGoalMl,
    required this.onWaterGoalChanged,
    required this.themeMode,
    required this.onThemeChanged,
    required this.templates,
    required this.onTemplatesChanged,
    required this.onProfileChanged,
  });
  final LocalHealthStore store;
  final List<FoodEntry> entries;
  final Map<String, WaterIntake> water;
  final int waterGoalMl;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<int> onWaterGoalChanged;
  final MealTemplates templates;
  final ValueChanged<MealTemplates> onTemplatesChanged;
  final ValueChanged<UserProfile> onProfileChanged;
  final VoidCallback onExit;
  final UserProfile user;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;
  final _pages = PageController();
  bool _settingsOpen = false;
  DateTime _today = DateUtils.dateOnly(DateTime.now());
  DateTime? _selectedDate;
  Timer? _midnightTimer;
  late final AppLifecycleListener _lifecycle;
  List<WeightRecord> _weights = [];
  Map<String, bool> _healthStatus = {};
  Map<String, bool> _phoneStepsStatus = {};
  bool _samsungCaloriesAvailable = false;
  int? _samsungCalories;
  DailyDeviceHealth _deviceHealth = const DailyDeviceHealth();
  bool _reminders = false;
  bool _changingDeviceSettings = false;
  int _healthRequest = 0;

  DateTime get date => _selectedDate ?? _today;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resume);
    _refreshToday();
    unawaited(_loadWeights());
    unawaited(_refreshDeviceData());
    unawaited(_loadReminders());
  }

  @override
  void dispose() {
    _pages.dispose();
    _midnightTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _refreshToday() {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    if (!DateUtils.isSameDay(_today, today)) {
      setState(() {
        _today = today;
        if (DateUtils.isSameDay(_selectedDate, today)) _selectedDate = null;
        if (_selectedDate == null) {
          _deviceHealth = const DailyDeviceHealth();
          _samsungCalories = null;
        }
      });
      unawaited(_refreshDeviceData());
    }
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer?.cancel();
    _midnightTimer = Timer(midnight.difference(now), _refreshToday);
  }

  void _selectDate(DateTime value) {
    setState(() {
      _selectedDate = DateUtils.isSameDay(value, _today) ? null : value;
      _deviceHealth = const DailyDeviceHealth();
      _samsungCalories = null;
    });
    unawaited(_refreshDeviceData());
  }

  void _resume() {
    _refreshToday();
    if (!_changingDeviceSettings) {
      unawaited(_refreshDeviceData());
      unawaited(_loadReminders());
    }
  }

  Future<void> _loadWeights() async {
    try {
      final weights = await widget.store.loadWeights();
      if (mounted) setState(() => _weights = weights);
    } catch (error) {
      debugPrint('Не удалось загрузить историю веса: $error');
    }
  }

  Future<void> _refreshDeviceData({bool? enable}) async {
    final request = ++_healthRequest;
    final day = date;
    try {
      final status = await DeviceServices.healthStatus(enable: enable);
      if (!mounted || request != _healthRequest) return;
      final phoneSteps = await DeviceServices.phoneStepsStatus();
      final samsungAvailable = await DeviceServices.samsungCaloriesAvailable();
      final samsungRead = samsungAvailable
          ? DeviceServices.readSamsungCalories(day)
          : Future<int?>.value();
      final data =
          status['connected'] == true ||
              phoneSteps['enabled'] == true ||
              samsungAvailable
          ? await DeviceServices.readHealth(day)
          : const DailyDeviceHealth();
      final samsungCalories = await samsungRead;
      if (!mounted || request != _healthRequest) return;
      setState(() {
        _healthStatus = status;
        _phoneStepsStatus = phoneSteps;
        _samsungCaloriesAvailable = samsungAvailable;
        _samsungCalories = samsungCalories;
        _deviceHealth = data;
      });
      if (enable == true && status['connected'] != true) {
        _deviceMessage('Разрешите доступ к показателям в Health Connect.');
      }
    } catch (error) {
      if (!mounted || request != _healthRequest) return;
      setState(() => _deviceHealth = const DailyDeviceHealth(readFailed: true));
      if (enable != null) {
        _deviceMessage('Не удалось настроить Health Connect.');
      }
      debugPrint('Health Connect: $error');
    }
  }

  Future<void> _connectSamsungCalories() async {
    try {
      final granted = await DeviceServices.connectSamsungCalories();
      if (!mounted) return;
      if (!granted) {
        _deviceMessage(
          'Разрешите ANVIA читать данные активности в Samsung Health.',
        );
      }
      await _refreshDeviceData();
    } catch (error) {
      if (mounted) {
        _deviceMessage('Samsung Health не предоставил доступ к активности.');
      }
      debugPrint('Samsung Health: $error');
    }
  }

  Future<void> _changePhoneSteps(bool enabled) async {
    try {
      final status = await DeviceServices.phoneStepsStatus(enable: enabled);
      if (!mounted) return;
      if (enabled && status['enabled'] != true) {
        _deviceMessage('Разрешите ANVIA доступ к физической активности.');
      }
      await _refreshDeviceData();
    } catch (error) {
      if (mounted) _deviceMessage('Не удалось настроить шаги с телефона.');
      debugPrint('Шаги с телефона ANVIA: $error');
    }
  }

  Future<void> _loadReminders({bool? enable}) async {
    try {
      final enabled = await DeviceServices.remindersEnabled(enable: enable);
      if (!mounted) return;
      setState(() => _reminders = enabled);
      if (enable == true && !enabled) {
        _deviceMessage('Разрешите уведомления ANVIA в настройках устройства.');
      }
    } catch (error) {
      if (mounted && enable != null) {
        _deviceMessage('Не удалось настроить напоминания.');
      }
      debugPrint('Напоминания ANVIA: $error');
    }
  }

  void _deviceMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _changeDeviceSetting(Future<void> Function() change) async {
    if (_changingDeviceSettings) return;
    setState(() => _changingDeviceSettings = true);
    try {
      await change();
    } finally {
      if (mounted) setState(() => _changingDeviceSettings = false);
    }
  }

  Future<bool> _recordWeight(WeightRecord record) => write(() async {
    if (DateUtils.isSameDay(record.date, DateTime.now())) {
      final updated = user.copyWith(weightKg: record.kg);
      await widget.store.saveProfile(updated, weightDate: record.date);
      if (mounted) widget.onProfileChanged(updated);
    } else {
      await widget.store.saveWeight(record);
    }
    await _loadWeights();
  });

  int _waterForDay(DateTime day) =>
      widget.water[LocalHealthStore.dayKey(day)]?.volumeMl ?? 0;

  List<FoodEntry> get entries => widget.entries;
  Future<void> pendingWrite = Future<void>.value();
  bool exiting = false;

  Future<bool> write(Future<void> Function() action) {
    if (exiting) return Future.value(false);
    final operation = pendingWrite.then((_) async {
      try {
        await action();
        if (mounted) setState(() {});
        return true;
      } catch (error) {
        debugPrint('Не удалось сохранить изменения: $error');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Изменения не сохранены. Повторите действие.'),
            ),
          );
        }
        return false;
      }
    });
    pendingWrite = operation.then((_) {});
    return operation;
  }

  Future<bool> _saveNutritionTargets(int? calories, MacroTargets? macros) =>
      write(() async {
        final updated = user.copyWith(
          manualCalorieTarget: calories,
          resetCalorieTarget: calories == null,
          manualMacroTargets: macros,
          resetMacroTargets: macros == null,
        );
        await widget.store.saveProfile(updated);
        if (mounted) widget.onProfileChanged(updated);
      });

  Future<void> editProfile() async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute(
        builder: (context) => SetupScreen(
          user: user,
          editing: true,
          onBack: () => Navigator.pop(context),
          onContinue: (value) => Navigator.pop(context, value),
        ),
      ),
    );
    if (!mounted || updated == null) return;
    await write(() async {
      final changedWeight = updated.weightKg != user.weightKg;
      await widget.store.saveProfile(
        updated,
        weightDate: changedWeight ? DateTime.now() : null,
      );
      if (mounted) widget.onProfileChanged(updated);
      if (changedWeight) await _loadWeights();
    });
  }

  void editTemplates() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MealTemplateScreen(
          templates: widget.templates,
          onSave: (value) => write(() async {
            await widget.store.saveTemplates(value);
            if (mounted) widget.onTemplatesChanged(value);
          }),
        ),
      ),
    );
  }

  void changeWater({int? additionMl}) {
    final day = _selectedDate ?? DateTime.now();
    write(() async {
      widget.water[LocalHealthStore.dayKey(day)] = additionMl == null
          ? await widget.store.undoWater(day)
          : await widget.store.addWater(day, additionMl);
    });
  }

  Future<void> signOut() async {
    if (exiting) return;
    exiting = true;
    try {
      await pendingWrite;
      await widget.store.signOut();
      if (mounted) widget.onExit();
    } catch (error) {
      exiting = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось выйти из профиля.')),
        );
      }
    }
  }

  UserProfile get user => widget.user;
  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: !_settingsOpen,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _settingsOpen) setState(() => _settingsOpen = false);
    },
    child: Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.background,
        leading: _settingsOpen
            ? BackButton(onPressed: () => setState(() => _settingsOpen = false))
            : Padding(
                padding: const EdgeInsets.all(10),
                child: Image.asset('assets/logo.png'),
              ),
        titleSpacing: _settingsOpen ? null : 0,
        title: _settingsOpen
            ? const Text('Настройки')
            : Row(
                children: [
                  const Text(
                    'ANVIA',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 22,
                    child: VerticalDivider(
                      width: 1,
                      color: context.colors.cardOutline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      ['Главная', 'Дневник', 'Аналитика', 'Профиль'][tab],
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
        actions: [
          if (!_settingsOpen && tab != 3)
            IconButton(
              tooltip: 'Выбрать дату',
              icon: Icon(
                Icons.calendar_today_outlined,
                color: context.colors.green,
              ),
              onPressed: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  locale: const Locale('ru'),
                );
                if (mounted && selected != null) _selectDate(selected);
              },
            ),
          if (!_settingsOpen && tab != 3)
            IconButton(
              tooltip: 'Профиль',
              icon: Icon(Icons.person_outline, color: context.colors.green),
              onPressed: () => _pages.jumpToPage(3),
            ),
          if (!_settingsOpen && tab == 3)
            IconButton(
              tooltip: 'Настройки',
              icon: Icon(Icons.settings_outlined, color: context.colors.green),
              onPressed: () => setState(() => _settingsOpen = true),
            ),
        ],
      ),
      body: IndexedStack(
        index: _settingsOpen ? 1 : 0,
        children: [
          PageView(
            controller: _pages,
            onPageChanged: (value) => setState(() => tab = value),
            children: [
              _KeptTab(
                child: DashboardScreen(
                  user: user,
                  entries: entries
                      .where((entry) => DateUtils.isSameDay(entry.date, date))
                      .toList(),
                  activity: _deviceHealth,
                  samsungActiveCalories: _samsungCalories,
                  healthConnected: _healthStatus['connected'] == true,
                  healthSyncEnabled: _healthStatus['enabled'] == true,
                  date: date,
                  waterMl: _waterForDay(date),
                  lastWaterAdditionMl:
                      widget.water[LocalHealthStore.dayKey(date)]?.lastAddedMl,
                  waterGoalMl: widget.waterGoalMl,
                  onWaterGoalChanged: (goalMl) => write(() async {
                    await widget.store.saveWaterGoal(goalMl);
                    if (mounted) widget.onWaterGoalChanged(goalMl);
                  }),
                  onAddWater: (amountMl) => changeWater(additionMl: amountMl),
                  onUndoWater: changeWater,
                ),
              ),
              _KeptTab(
                child: DiaryScreen(
                  history: entries,
                  entries: entries
                      .where((entry) => DateUtils.isSameDay(entry.date, date))
                      .toList(),
                  catalog: _catalog,
                  date: date,
                  onDateSelected: _selectDate,
                  plannedMeals: widget.templates.forDate(date),
                  onAddEntries: (items) => write(() async {
                    await widget.store.addEntries(items);
                    entries.addAll(items);
                  }),
                  onDeleteMeal: (day, meal) => write(() async {
                    await widget.store.deleteMeal(day, meal);
                    entries.removeWhere(
                      (entry) =>
                          DateUtils.isSameDay(entry.date, day) &&
                          entry.meal == meal,
                    );
                  }),
                  onDeleteEntry: (entry) => write(() async {
                    await widget.store.deleteEntry(entry);
                    entries.removeWhere(
                      (item) =>
                          item.id == entry.id &&
                          DateUtils.isSameDay(item.date, entry.date),
                    );
                  }),
                  onEditPortion: (entry, grams) => write(() async {
                    final index = entries.indexWhere(
                      (item) =>
                          item.id == entry.id &&
                          DateUtils.isSameDay(item.date, entry.date),
                    );
                    if (index < 0) throw StateError('Запись порции не найдена');
                    await widget.store.updatePortion(entry, grams);
                    entries[index] = entries[index].withGrams(grams);
                  }),
                ),
              ),
              _KeptTab(
                child: AnalyticsScreen(
                  user: user,
                  weights: _weights,
                  entries: entries,
                  waterForDay: _waterForDay,
                  waterGoalMl: widget.waterGoalMl,
                  date: date,
                  sleepStages: _deviceHealth.sleepStages,
                  onRecordWeight: _recordWeight,
                ),
              ),
              _KeptTab(
                child: ProfileScreen(
                  user: user,
                  onEdit: editProfile,
                  onNutritionTargetsChanged: _saveNutritionTargets,
                ),
              ),
            ],
          ),
          ProfileSettingsScreen(
            onExit: signOut,
            onTemplates: editTemplates,
            themeMode: widget.themeMode,
            onThemeChanged: (value) => write(() async {
              await widget.store.saveThemeMode(value.name);
              await DeviceServices.setLaunchDarkMode(value == ThemeMode.dark);
              if (mounted) widget.onThemeChanged(value);
            }),
            healthConnected: _healthStatus['connected'] == true,
            healthAvailable: _healthStatus['available'] == true,
            onSamsungCalories:
                _samsungCaloriesAvailable && !_changingDeviceSettings
                ? () => _changeDeviceSetting(_connectSamsungCalories)
                : null,
            phoneStepsAvailable: _phoneStepsStatus['available'] == true,
            phoneStepsEnabled: _phoneStepsStatus['enabled'] == true,
            onPhoneStepsChanged: _changingDeviceSettings
                ? null
                : (value) =>
                      _changeDeviceSetting(() => _changePhoneSteps(value)),
            healthPartial: _healthStatus['partial'] == true,
            healthInstallRequired: _healthStatus['installRequired'] == true,
            onInstallHealth: () async {
              try {
                await DeviceServices.openHealthConnectStore();
              } catch (_) {
                if (mounted) _deviceMessage('Не удалось открыть Google Play.');
              }
            },
            reminders: _reminders,
            onHealthChanged: _changingDeviceSettings
                ? null
                : (value) => _changeDeviceSetting(
                    () => _refreshDeviceData(enable: value),
                  ),
            onRemindersChanged: _changingDeviceSettings
                ? null
                : (value) =>
                      _changeDeviceSetting(() => _loadReminders(enable: value)),
          ),
        ],
      ),
      bottomNavigationBar: _settingsOpen
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: context.colors.cardOutline),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: NavigationBar(
                  height: 68,
                  backgroundColor: context.colors.field,
                  surfaceTintColor: Colors.transparent,
                  indicatorColor: context.colors.mint,
                  selectedIndex: tab,
                  onDestinationSelected: _pages.jumpToPage,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.monitor_heart_outlined),
                      label: 'Главная',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.restaurant_outlined),
                      label: 'Дневник',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.analytics_outlined),
                      label: 'Аналитика',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.account_circle_outlined),
                      label: 'Профиль',
                    ),
                  ],
                ),
              ),
            ),
    ),
  );
}

class _KeptTab extends StatefulWidget {
  const _KeptTab({required this.child});

  final Widget child;

  @override
  State<_KeptTab> createState() => _KeptTabState();
}

class _KeptTabState extends State<_KeptTab>
    with AutomaticKeepAliveClientMixin<_KeptTab> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.user,
    required this.onEdit,
    required this.onNutritionTargetsChanged,
  });

  final UserProfile user;
  final VoidCallback onEdit;
  final Future<bool> Function(int?, MacroTargets?) onNutritionTargetsChanged;

  @override
  Widget build(BuildContext context) {
    final targets = HealthCalculations.nutritionTargets(user);
    final bmi = HealthCalculations.bmi(user.weightKg, user.heightCm);
    final remaining = (user.weightKg - user.targetKg).abs();
    final targetNote = remaining < 0.05
        ? 'Цель достигнута'
        : 'Осталось ${remaining.toStringAsFixed(1)} кг';
    final activityDescription = switch (_activityKey(user.activityLevel)) {
      'Минимальная' => 'Почти без тренировок',
      'Лёгкая' => '1–2 тренировки в неделю',
      'Умеренная' => '3–4 тренировки в неделю',
      'Высокая' => '5–6 тренировок в неделю',
      'Очень высокая' => 'Активность каждый день',
      _ => '',
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text('Мой профиль', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: context.colors.mint,
                    child: Icon(
                      Icons.person_outline,
                      size: 32,
                      color: context.colors.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'ANVIA · Твой путь к здоровью',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.colors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Редактировать профиль'),
                  style: FilledButton.styleFrom(
                    backgroundColor: context.colors.pale,
                    foregroundColor: context.colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '✧ ИМТ ${bmi.toStringAsFixed(1)} · ${HealthCalculations.bmiStatus(bmi)}',
            style: TextStyle(
              color: context.colors.green,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                'Рост',
                '${user.heightCm.toStringAsFixed(0)} см',
                icon: Icons.height,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                'Текущий вес',
                '${user.weightKg.toStringAsFixed(1)} кг',
                icon: Icons.monitor_weight_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                'Желаемый вес',
                '${user.targetKg.toStringAsFixed(1)} кг',
                icon: Icons.flag_outlined,
                note: targetNote,
                noteColor: context.colors.orange,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                'Активность',
                user.activityLevel,
                icon: Icons.directions_run,
                note: activityDescription,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Моя программа',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Chip(label: Text(user.goal.title)),
              Text('${targets.calories} ккал в день'),
              if (user.manualCalorieTarget != null)
                const Text('Калории заданы вручную'),
              Text(
                'Белки ${targets.protein} г · Жиры ${targets.fat} г · Углеводы ${targets.carbs} г',
              ),
              if (user.manualMacroTargets != null)
                const Text('БЖУ заданы вручную'),
              TextButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => NutritionTargetsDialog(
                    user: user,
                    onSave: onNutritionTargetsChanged,
                  ),
                ),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Изменить КБЖУ'),
              ),
              if (user.manualCalorieTarget == null)
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Как рассчитана цель'),
                      content: Text(
                        user.age < 18 || targets.restingEnergy <= 0
                            ? 'Уточните данные профиля для персонального расчёта.'
                            : 'Расход в покое по Миффлину — Сан Жеору: '
                                  '${targets.restingEnergy.round()} ккал.\n'
                                  'Коэффициент активности: ${targets.activityFactor}.\n'
                                  'Поправка по цели: ${targets.adjustment} ккал.\n'
                                  'Итоговая цель: ${targets.calories} ккал в день.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Закрыть'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Как рассчитана цель'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard(
    this.title,
    this.value, {
    super.key,
    required this.icon,
    this.note,
    this.noteColor,
  });
  final String title;
  final String value;
  final IconData icon;
  final String? note;
  final Color? noteColor;
  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(16),
    child: SizedBox(
      height: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 15, color: context.colors.ink),
                ),
              ),
              CircleAvatar(
                radius: 18,
                backgroundColor: context.colors.pale,
                child: Icon(icon, color: context.colors.green, size: 19),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: context.colors.ink,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          if (note != null)
            Text(
              note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: noteColor ?? context.colors.muted,
              ),
            )
          else
            const SizedBox(height: 28),
        ],
      ),
    ),
  );
}
