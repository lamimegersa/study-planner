import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../models/cp_models.dart';
import '../models/study_plan.dart';

abstract class KeyValueBox {
  String? get(String key);
  Future<void> put(String key, String value);
  Future<void> delete(String key);
  Future<void> clear();
  Iterable<dynamic> get keys;
  Iterable<String> get values;
}

class HiveKeyValueBox implements KeyValueBox {
  final Box<String> _box;
  HiveKeyValueBox(this._box);

  @override
  String? get(String key) => _box.get(key);

  @override
  Future<void> put(String key, String value) => _box.put(key, value);

  @override
  Future<void> delete(String key) => _box.delete(key);

  @override
  Future<void> clear() => _box.clear();

  @override
  Iterable<dynamic> get keys => _box.keys;

  @override
  Iterable<String> get values => _box.values;
}

class InMemoryKeyValueBox implements KeyValueBox {
  final Map<String, String> _map = {};

  @override
  String? get(String key) => _map[key];

  @override
  Future<void> put(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);

  @override
  Future<void> clear() async => _map.clear();

  @override
  Iterable<dynamic> get keys => _map.keys.toList();

  @override
  Iterable<String> get values => _map.values.toList();
}

class StorageRepository {
  final KeyValueBox settingsBox;
  final KeyValueBox plansBox;
  final KeyValueBox cpPlansBox;
  final KeyValueBox activityBox;

  StorageRepository({
    required this.settingsBox,
    required this.plansBox,
    required this.cpPlansBox,
    required this.activityBox,
  });

  factory StorageRepository.inMemory() => StorageRepository(
        settingsBox: InMemoryKeyValueBox(),
        plansBox: InMemoryKeyValueBox(),
        cpPlansBox: InMemoryKeyValueBox(),
        activityBox: InMemoryKeyValueBox(),
      );

  static Future<StorageRepository> initHive() async {
    await Hive.initFlutter();
    final settings = await Hive.openBox<String>(AppConstants.settingsBox);
    final plans = await Hive.openBox<String>(AppConstants.plansBox);
    final cpPlans = await Hive.openBox<String>(AppConstants.cpPlansBox);
    final activity = await Hive.openBox<String>(AppConstants.activityBox);
    return StorageRepository(
      settingsBox: HiveKeyValueBox(settings),
      plansBox: HiveKeyValueBox(plans),
      cpPlansBox: HiveKeyValueBox(cpPlans),
      activityBox: HiveKeyValueBox(activity),
    );
  }

  // ---------- Settings ----------
  bool get isDarkMode => settingsBox.get('dark_mode') == 'true';
  Future<void> setDarkMode(bool value) => settingsBox.put('dark_mode', value.toString());

  String get userName => settingsBox.get('user_name') ?? '';
  Future<void> setUserName(String name) => settingsBox.put('user_name', name.trim());

  bool get onboardingDone => settingsBox.get('onboarding_done') == 'true';
  Future<void> setOnboardingDone(bool value) => settingsBox.put('onboarding_done', value.toString());

  String? get activePlanId => settingsBox.get('active_plan_id');
  Future<void> setActivePlanId(String? id) =>
      id == null ? settingsBox.delete('active_plan_id') : settingsBox.put('active_plan_id', id);

  String get aiBackendUrl => settingsBox.get('ai_backend_url') ?? AppConstants.defaultAiBackendUrl;
  Future<void> setAiBackendUrl(String url) => settingsBox.put('ai_backend_url', url.trim());

  bool get useRemoteAi => settingsBox.get('use_remote_ai') == 'true';
  Future<void> setUseRemoteAi(bool value) => settingsBox.put('use_remote_ai', value.toString());

  // ---------- Study Plans ----------
  List<StudyPlan> loadPlans() {
    final result = <StudyPlan>[];
    for (final raw in plansBox.values) {
      try {
        result.add(StudyPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // Ignore corrupted entries gracefully rather than crashing app startup.
      }
    }
    return result;
  }

  Future<void> savePlan(StudyPlan plan) => plansBox.put(plan.id, jsonEncode(plan.toJson()));

  Future<void> deletePlan(String planId) => plansBox.delete(planId);

  Future<void> clearAllPlans() => plansBox.clear();

  // ---------- CP Plans (Independent Track) ----------
  List<CpPlan> loadCpPlans() {
    final result = <CpPlan>[];
    for (final raw in cpPlansBox.values) {
      try {
        result.add(CpPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    return result;
  }

  Future<void> saveCpPlan(CpPlan plan) => cpPlansBox.put(plan.id, jsonEncode(plan.toJson()));

  Future<void> deleteCpPlan(String id) => cpPlansBox.delete(id);

  Future<void> clearCpPlans() => cpPlansBox.clear();

  // ---------- Activity Log (isoDay -> completed count) ----------
  Map<String, int> loadActivityCounts() {
    final out = <String, int>{};
    for (final key in activityBox.keys) {
      final val = int.tryParse(activityBox.get(key.toString()) ?? '');
      if (val != null && val > 0) out[key.toString()] = val;
    }
    return out;
  }

  Future<void> recordActivity(String isoDay, {int delta = 1}) async {
    final current = int.tryParse(activityBox.get(isoDay) ?? '0') ?? 0;
    final next = (current + delta).clamp(0, 999);
    if (next == 0) {
      await activityBox.delete(isoDay);
    } else {
      await activityBox.put(isoDay, next.toString());
    }
  }

  Future<void> resetAll() async {
    await plansBox.clear();
    await cpPlansBox.clear();
    await activityBox.clear();
  }
}
