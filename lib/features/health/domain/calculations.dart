import 'models.dart';

typedef NutritionTargets = ({
  int calories,
  int protein,
  int fat,
  int carbs,
  double restingEnergy,
  double activityFactor,
  int adjustment,
});

class HealthCalculations {
  static NutritionTargets nutritionTargets(
    UserProfile user, {
    bool useManual = true,
  }) {
    final restingEnergy =
        10 * user.weightKg +
        6.25 * user.heightCm -
        5 * user.age +
        (user.sex == 'Женский' ? -161 : 5);
    final activityFactor = switch (user.activityLevel) {
      'Минимальная' || 'Минимальный' => 1.2,
      'Лёгкая' || 'Лёгкий' => 1.375,
      'Высокая' || 'Высокий' => 1.725,
      'Очень высокая' || 'Очень высокий' => 1.9,
      _ => 1.55,
    };
    final int adjustment = switch (user.goal) {
      Goal.lose => -300,
      Goal.gain => 200,
      Goal.maintain => 0,
    };
    final estimate = restingEnergy * activityFactor + adjustment;
    final automaticCalories = estimate > 0 && user.age >= 18
        ? estimate.round()
        : user.calorieTarget;
    final calories = useManual
        ? user.manualCalorieTarget ?? automaticCalories
        : automaticCalories;
    final proteinShare = user.goal == Goal.lose ? .25 : .20;
    final carbShare = user.goal == Goal.lose ? .45 : .50;
    final macros = user.manualMacroTargets;
    return (
      calories: calories,
      protein: macros?.protein ?? (calories * proteinShare / 4).round(),
      fat: macros?.fat ?? (calories * .30 / 9).round(),
      carbs: macros?.carbs ?? (calories * carbShare / 4).round(),
      restingEnergy: restingEnergy,
      activityFactor: activityFactor,
      adjustment: adjustment,
    );
  }

  static double bmi(double weightKg, double heightCm) =>
      heightCm <= 0 ? 0 : weightKg / (heightCm / 100 * heightCm / 100);
  static String bmiStatus(double value) => value < 18.5
      ? 'Недостаточный вес'
      : value < 25
      ? 'Нормальный вес'
      : value < 30
      ? 'Избыточный вес'
      : 'Ожирение';
  static double progress(num value, num target) =>
      target <= 0 ? 0 : (value / target).clamp(0, 1).toDouble();
  static int remainingCalories(
    int target,
    Iterable<FoodEntry> entries, {
    int burnedCalories = 0,
  }) =>
      target +
      burnedCalories -
      entries.fold<double>(0, (sum, entry) => sum + entry.kcal).round();
  static double totalProtein(Iterable<FoodEntry> entries) =>
      entries.fold(0, (sum, entry) => sum + entry.protein);
  static double totalFat(Iterable<FoodEntry> entries) =>
      entries.fold(0, (sum, entry) => sum + entry.fat);
  static double totalCarbs(Iterable<FoodEntry> entries) =>
      entries.fold(0, (sum, entry) => sum + entry.carbs);
}
