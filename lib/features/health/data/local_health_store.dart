import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:sqflite/sqflite.dart';

import '../domain/models.dart';

class LocalHealthStore {
  LocalHealthStore(this.database);

  final Database database;

  static const defaultWaterGoalMl = 2000;

  static Future<LocalHealthStore> open() async {
    return LocalHealthStore(
      await openDatabase(
        '${await getDatabasesPath()}/anvia_local.db',
        version: 4,
        onUpgrade: (db, from, _) async {
          if (from < 2) {
            await db.execute(
              'ALTER TABLE food_entries ADD COLUMN food_water REAL',
            );
          }
          if (from < 3) {
            await _createTemplates(db);
            if (from == 2) await _migrateTemplates(db);
          }
          if (from < 4) await _createWaterSettings(db);
        },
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
            carbs REAL NOT NULL, barcode TEXT NOT NULL, food_water REAL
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
          await _createTemplates(db);
          await _createWaterSettings(db);
        },
      ),
    );
  }

  static Future<void> _createWaterSettings(Database db) => db.execute(
    'CREATE TABLE water_settings (id INTEGER PRIMARY KEY CHECK (id = 1), '
    'goal_ml INTEGER NOT NULL CHECK (goal_ml BETWEEN 1 AND 100000))',
  );

  Future<int> loadWaterGoal() async {
    final rows = await database.query('water_settings', limit: 1);
    return rows.isEmpty ? defaultWaterGoalMl : rows.single['goal_ml'] as int;
  }

  Future<void> saveWaterGoal(int goalMl) async {
    await database.insert('water_settings', {
      'id': 1,
      'goal_ml': goalMl,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> _createTemplates(Database db) => db.execute(
    'CREATE TABLE weekly_meal_templates (id TEXT PRIMARY KEY, '
    'name TEXT NOT NULL, meals TEXT NOT NULL, days TEXT NOT NULL)',
  );

  static Map<String, Object> _templateRow(MealTemplate template) => {
    'id': template.id,
    'name': template.name,
    'meals': jsonEncode(template.meals),
    'days': jsonEncode(template.days.toList()..sort()),
  };

  static Future<void> _migrateTemplates(Database db) async {
    final rows = await db.query('meal_templates', limit: 1);
    if (rows.isEmpty) return;
    final row = rows.single;
    for (final group in [
      (key: 'weekdays', name: 'Будни', days: {1, 2, 3, 4, 5}),
      (key: 'weekends', name: 'Выходные', days: {6, 7}),
    ]) {
      final meals = List<String>.from(
        jsonDecode(row[group.key] as String) as List,
      );
      if (listEquals(meals, defaultMeals)) continue;
      await db.insert(
        'weekly_meal_templates',
        _templateRow(
          MealTemplate(
            id: group.key,
            name: group.name,
            meals: meals,
            days: group.days,
          ),
        ),
      );
    }
  }

  Future<MealTemplates> loadTemplates() async {
    final rows = await database.query(
      'weekly_meal_templates',
      orderBy: 'rowid',
    );
    return MealTemplates(
      custom: [
        for (final row in rows)
          MealTemplate(
            id: row['id'] as String,
            name: row['name'] as String,
            meals: List<String>.from(
              jsonDecode(row['meals'] as String) as List,
            ),
            days: Set<int>.from(jsonDecode(row['days'] as String) as List),
          ),
      ],
    );
  }

  Future<void> saveTemplates(MealTemplates templates) async {
    await database.transaction((txn) async {
      final batch = txn.batch();
      batch.delete('weekly_meal_templates');
      for (final template in templates.custom) {
        batch.insert('weekly_meal_templates', _templateRow(template));
      }
      await batch.commit(noResult: true);
    });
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

  Future<void> saveProfile(UserProfile profile) async {
    await database.insert('profile', {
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
  }

  Future<void> signOut() async {
    await database.update('profile', {'active': 0});
  }

  static Map<String, Object?> _entryRow(FoodEntry entry) => {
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

  Future<void> addEntries(List<FoodEntry> entries) async {
    final batch = database.batch();
    for (final entry in entries) {
      batch.insert('food_entries', _entryRow(entry));
    }
    await batch.commit(noResult: true);
  }

  Future<void> updatePortion(FoodEntry entry, double grams) async {
    final updated = await database.update(
      'food_entries',
      {'grams': grams},
      where: 'day = ? AND entry_id = ?',
      whereArgs: [dayKey(entry.date), entry.id],
    );
    if (updated != 1) throw StateError('Запись порции не найдена');
  }

  Future<void> deleteEntry(FoodEntry entry) async {
    await database.delete(
      'food_entries',
      where: 'day = ? AND entry_id = ?',
      whereArgs: [dayKey(entry.date), entry.id],
    );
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
