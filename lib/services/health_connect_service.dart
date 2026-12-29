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

/// Platform-agnostic interface for strictly WRITE-ONLY nutrition syncing.
/// - Android: uses native Jetpack Health Connect SDK (`WRITE_NUTRITION` only).
/// - iOS (future): plugs into Apple HealthKit write-only nutrition samples.
/// - Web (future): graceful unsupported status / export.
abstract class HealthSyncService {
  Future<HealthConnectAvailability> getAvailability();
  Future<bool> hasWritePermission();
  Future<bool> requestWritePermission();
  Future<HealthConnectWriteResult> writeMealNutrition(MealLogEntry entry);
  Future<void> openHealthConnectSettings();
}

class AndroidHealthConnectService implements HealthSyncService {
  static const MethodChannel _channel =
      MethodChannel('com.stewpot.stew_pot/health_connect');

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<HealthConnectAvailability> getAvailability() async {
    if (!_isAndroid) {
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
    if (!_isAndroid) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('hasWritePermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestWritePermission() async {
    if (!_isAndroid) return false;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestWritePermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<HealthConnectWriteResult> writeMealNutrition(
    MealLogEntry entry,
  ) async {
    if (!_isAndroid) {
      return const HealthConnectWriteResult(
        success: false,
        errorMessage:
            'Health Connect write sync is available on Android devices.',
      );
    }

    final n = entry.nutrition;
    final startMs = entry.loggedAt.millisecondsSinceEpoch;
    final endMs =
        entry.loggedAt.add(const Duration(minutes: 15)).millisecondsSinceEpoch;

    try {
      final response =
          await _channel.invokeMapMethod<String, dynamic>('writeNutrition', {
        'clientRecordId': 'stew_pot_meal_${entry.id}',
        'name': entry.recipeTitle,
        'mealType': entry.slot.wireName,
        'startTimeMillis': startMs,
        'endTimeMillis': endMs,
        'calories': n.calories,
        'proteinGrams': n.proteinGrams,
        'carbsGrams': n.carbsGrams,
        'fatGrams': n.fatGrams,
        'saturatedFatGrams': n.saturatedFatGrams,
        'transFatGrams': n.transFatGrams,
        'unsaturatedFatGrams': n.unsaturatedFatGrams,
        'fiberGrams': n.fiberGrams,
        'sugarGrams': n.sugarGrams,
        'sodiumMg': n.sodiumMg,
        'cholesterolMg': n.cholesterolMg,
        'potassiumMg': n.potassiumMg,
        'calciumMg': n.calciumMg,
        'ironMg': n.ironMg,
        'vitaminAMcg': n.vitaminAMcg,
        'vitaminCMg': n.vitaminCMg,
        'vitaminDMcg': n.vitaminDMcg,
      });

      final success = (response?['success'] as bool?) ?? false;
      return HealthConnectWriteResult(
        success: success,
        recordId: response?['recordId'] as String?,
      );
    } on PlatformException catch (e) {
      return HealthConnectWriteResult(
        success: false,
        errorMessage: e.message ?? 'Health Connect write failed (${e.code}).',
      );
    } catch (e) {
      return HealthConnectWriteResult(
        success: false,
        errorMessage: 'Health Connect write failed: $e',
      );
    }
  }

  @override
  Future<void> openHealthConnectSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openHealthConnectSettings');
    } catch (_) {}
  }
}
