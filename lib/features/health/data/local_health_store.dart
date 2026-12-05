import 'package:sqflite/sqflite.dart';

import '../domain/models.dart';

class LocalHealthStore {
  LocalHealthStore(this.database);

  final Database database;

  static Future<LocalHealthStore> open() async {
    return LocalHealthStore(
      await openDatabase(
        '${await getDatabasesPath()}/anvia_local.db',
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
          CREATE TABLE profile (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            name TEXT NOT NULL, email TEXT NOT NULL,
            age INTEGER NOT NULL, sex TEXT NOT NULL,
            height REAL NOT NULL, weight REAL NOT NULL, target REAL NOT NULL,
            goal TEXT NOT NULL, calories INTEGER NOT NULL,
            activity TEXT NOT NULL, active INTEGER NOT NULL
          )
        ''');
          await db.execute('''
          CREATE TABLE food_entries (
            sequence INTEGER PRIMARY KEY AUTOINCREMENT,
            entry_id INTEGER NOT NULL, day TEXT NOT NULL,
            meal TEXT NOT NULL, grams REAL NOT NULL CHECK (grams > 0),
            product_id INTEGER NOT NULL, product_name TEXT NOT NULL,
            kcal REAL NOT NULL, protein REAL NOT NULL, fat REAL NOT NULL,
            carbs REAL NOT NULL, barcode TEXT NOT NULL
          )
        ''');
          await db.execute(
            'CREATE INDEX food_day_meal ON food_entries(day, meal)',
          );
          await db.execute('''
          CREATE TABLE water (
            day TEXT PRIMARY KEY, volume INTEGER NOT NULL CHECK (volume >= 0)
          )
        ''');
        },
      ),
    );
  }

  static String dayKey(DateTime date) => DateTime(
    date.year,
    date.month,
    date.day,
  ).toIso8601String().split('T').first;

  Future<({UserProfile? profile, bool active})> loadProfile() async {
    final rows = await database.query('profile', limit: 1);
    if (rows.isEmpty) return (profile: null, active: false);
    final row = rows.single;
    return (
      profile: UserProfile(
        name: row['name'] as String,
        email: row['email'] as String,
        age: row['age'] as int,
        sex: row['sex'] as String,
        heightCm: (row['height'] as num).toDouble(),
        weightKg: (row['weight'] as num).toDouble(),
        targetKg: (row['target'] as num).toDouble(),
        goal: Goal.values.byName(row['goal'] as String),
        calorieTarget: row['calories'] as int,
        activityLevel: row['activity'] as String,
      ),
      active: row['active'] == 1,
    );
  }

  Future<void> saveProfile(
    UserProfile profile, {
    List<FoodEntry> initialEntries = const [],
  }) async {
    await database.transaction((txn) async {
      final existing = await txn.query('profile', columns: ['id'], limit: 1);
      await txn.insert('profile', {
        'id': 1,
        'name': profile.name,
        'email': profile.email,
        'age': profile.age,
        'sex': profile.sex,
        'height': profile.heightCm,
        'weight': profile.weightKg,
        'target': profile.targetKg,
        'goal': profile.goal.name,
        'calories': profile.calorieTarget,
        'activity': profile.activityLevel,
        'active': 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (existing.isEmpty) {
        for (final entry in initialEntries) {
          await txn.insert('food_entries', _entryRow(entry));
        }
      }
    });
  }

  Future<void> signOut() async {
    await database.update('profile', {'active': 0});
  }

  static Map<String, Object> _entryRow(FoodEntry entry) => {
    'entry_id': entry.id,
    'day': dayKey(entry.date),
    'meal': entry.meal,
    'grams': entry.grams,
    'product_id': entry.product.id,
    'product_name': entry.product.name,
    'kcal': entry.product.kcal,
    'protein': entry.product.protein,
    'fat': entry.product.fat,
    'carbs': entry.product.carbs,
    'barcode': entry.product.barcode,
  };

  Future<List<FoodEntry>> loadEntries() async {
    final rows = await database.query('food_entries', orderBy: 'sequence ASC');
    return [
      for (final row in rows)
        FoodEntry(
          id: row['entry_id'] as int,
          date: DateTime.parse(row['day'] as String),
          meal: row['meal'] as String,
          grams: (row['grams'] as num).toDouble(),
          product: Product(
            id: row['product_id'] as int,
            name: row['product_name'] as String,
            kcal: (row['kcal'] as num).toDouble(),
            protein: (row['protein'] as num).toDouble(),
            fat: (row['fat'] as num).toDouble(),
            carbs: (row['carbs'] as num).toDouble(),
            barcode: row['barcode'] as String,
          ),
        ),
    ];
  }

  Future<void> addEntry(FoodEntry entry) async {
    await database.insert('food_entries', _entryRow(entry));
  }

  Future<void> deleteMeal(DateTime date, String meal) async {
    await database.delete(
      'food_entries',
      where: 'day = ? AND meal = ?',
      whereArgs: [dayKey(date), meal],
    );
  }

  Future<Map<String, int>> loadWater() async => {
    for (final row in await database.query('water'))
      row['day'] as String: row['volume'] as int,
  };

  Future<int> changeWater(DateTime date, int delta) async {
    final key = dayKey(date);
    return database.transaction((txn) async {
      final rows = await txn.query('water', where: 'day = ?', whereArgs: [key]);
      final current = rows.isEmpty ? 0 : rows.single['volume'] as int;
      final volume = (current + delta).clamp(0, 100000);
      await txn.insert('water', {
        'day': key,
        'volume': volume,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return volume;
    });
  }
}
