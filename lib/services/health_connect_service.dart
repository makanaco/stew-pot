import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';

enum HealthConnectAvailability {
  available,
  updateRequired,
  unavailable,
  unsupportedPlatform,
}

class HealthConnectWriteResult {
  const HealthConnectWriteResult({
    required this.success,
    this.recordId,
    this.errorMessage,
  });

  final bool success;
  final String? recordId;
  final String? errorMessage;
}

/// Platform-agnostic interface for full two-way Health Connect Nutrition (food) sync:
/// - Writes complete meal nutrition (calories, macros, fiber, sugar, fats, sodium,
///   cholesterol, vitamins & minerals) with a stable `clientRecordId`.
/// - Deletes specific meal records from Health Connect when removed from history.
/// - Reads nutrition records from Health Connect so external food logs stay in sync.
abstract class HealthSyncService {
  Future<HealthConnectAvailability> getAvailability();
  Future<bool> hasWritePermission();
  Future<bool> hasReadPermission();
  Future<bool> requestWritePermission();
  Future<HealthConnectWriteResult> writeMealNutrition(MealLogEntry entry);
  Future<bool> deleteMealNutrition(MealLogEntry entry);
  Future<List<MealLogEntry>> readMealNutrition({
    required DateTime start,
    required DateTime end,
  });
  Future<void> openHealthConnectSettings();
}

class AndroidHealthConnectService implements HealthSyncService {
  static const MethodChannel _channel =
      MethodChannel('com.stewpot.stew_pot/health_connect');

  static String clientRecordIdFor(String mealLogId) =>
      'stew_pot_meal_$mealLogId';

  bool get _isSupportedMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String get _platformHealthLabel =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? 'Apple Health'
          : 'Health Connect';

  @override
  Future<HealthConnectAvailability> getAvailability() async {
    if (!_isSupportedMobile) {
      return HealthConnectAvailability.unsupportedPlatform;
    }
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getStatus');
      final status = result?['status'] as String?;
      return switch (status) {
        'available' => HealthConnectAvailability.available,
        'update_required' => HealthConnectAvailability.updateRequired,
        _ => HealthConnectAvailability.unavailable,
      };
    } catch (_) {
      return HealthConnectAvailability.unavailable;
    }
  }

  @override
  Future<bool> hasWritePermission() async {
    if (!_isSupportedMobile) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('hasWritePermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> hasReadPermission() async {
    if (!_isSupportedMobile) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('hasReadPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestWritePermission() async {
    if (!_isSupportedMobile) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestPermissions');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<HealthConnectWriteResult> writeMealNutrition(
    MealLogEntry entry,
  ) async {
    if (!_isSupportedMobile) {
      return const HealthConnectWriteResult(
        success: false,
        errorMessage: 'Nutrition sync is available on Android and iOS devices.',
      );
    }

    final n = entry.nutrition;
    final startMs = entry.loggedAt.millisecondsSinceEpoch;
    final endMs =
        entry.loggedAt.add(const Duration(minutes: 15)).millisecondsSinceEpoch;
    final mealLabel = entry.appliedSubstitutions.isEmpty
        ? entry.recipeTitle
        : '${entry.recipeTitle} (with substitutions)';

    try {
      final response =
          await _channel.invokeMapMethod<String, dynamic>('writeNutrition', {
        'clientRecordId': clientRecordIdFor(entry.id),
        'name': mealLabel,
        'mealType': entry.slot.wireName,
        'startTimeMillis': startMs,
        'endTimeMillis': endMs,
        ...n.toJson(),
        'energyFromFatKcal': n.effectiveEnergyFromFatKcal,
      });

      final success = (response?['success'] as bool?) ?? false;
      return HealthConnectWriteResult(
        success: success,
        recordId: response?['recordId'] as String?,
      );
    } on PlatformException catch (e) {
      return HealthConnectWriteResult(
        success: false,
        errorMessage: e.message ?? '$_platformHealthLabel write failed (${e.code}).',
      );
    } catch (e) {
      return HealthConnectWriteResult(
        success: false,
        errorMessage: '$_platformHealthLabel write failed: $e',
      );
    }
  }

  @override
  Future<bool> deleteMealNutrition(MealLogEntry entry) async {
    if (!_isSupportedMobile) return false;
    try {
      final deleted = await _channel.invokeMethod<bool>('deleteNutrition', {
        'recordId': entry.healthConnectRecordId,
        'clientRecordId': clientRecordIdFor(entry.id),
      });
      return deleted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<MealLogEntry>> readMealNutrition({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!_isSupportedMobile) return const [];
    try {
      final rawList = await _channel.invokeListMethod<dynamic>('readNutrition', {
        'startTimeMillis': start.millisecondsSinceEpoch,
        'endTimeMillis': end.millisecondsSinceEpoch,
      });
      if (rawList == null) return const [];
      final entries = <MealLogEntry>[];
      for (final raw in rawList) {
        if (raw is! Map) continue;
        final m = Map<String, dynamic>.from(raw);
        final recordId = (m['recordId'] as String?) ?? '';
        final startMs = (m['startTimeMillis'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch;
        final slotWire = (m['mealType'] as String?) ?? 'lunch';
        final slot = MealSlot.values.firstWhere(
          (s) => s.wireName == slotWire,
          orElse: () => MealSlot.lunch,
        );
        entries.add(
          MealLogEntry(
            id: 'hc_import_${recordId.isNotEmpty ? recordId : startMs}',
            recipeId: 'hc_external',
            recipeTitle: (m['name'] as String?)?.trim().isNotEmpty == true
                ? (m['name'] as String).trim()
                : '$_platformHealthLabel Meal',
            slot: slot,
            servings: 1.0,
            loggedAt: DateTime.fromMillisecondsSinceEpoch(startMs),
            nutrition: NutritionInfo.fromJson(m),
            healthConnectSynced: true,
            healthConnectRecordId: recordId.isNotEmpty ? recordId : null,
          ),
        );
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> openHealthConnectSettings() async {
    if (!_isSupportedMobile) return;
    try {
      await _channel.invokeMethod<void>('openHealthConnectSettings');
    } catch (_) {}
  }
}
