import Foundation
import HealthKit
import UIKit

/// Native iOS Apple HealthKit Nutrition Manager (Food-Only Scope)
/// --------------------------------------------------------------
/// Mirrors Android's HealthConnectManager.kt over the shared Flutter MethodChannel
/// `com.stewpot.stew_pot/health_connect`:
/// - Requests read & write authorization strictly for dietary nutrition types
///   (38 HKQuantityTypeIdentifier.dietary* nutrients).
/// - Writes each logged meal as an atomic HKCorrelation(.food) stamped with
///   HKMetadataKeySyncIdentifier & HKMetadataKeySyncVersion so edits/deletes
///   cleanly update or remove that specific meal.
/// - Reads food correlations in any date range back into Stew Pot's nutrition schema.
final class HealthKitManager {
  static let channelName = "com.stewpot.stew_pot/health_connect"
  private static let mealTypeMetaKey = "StewPotMealType"

  private let healthStore = HKHealthStore()
  private var hasRequestedAuthThisSession = false

  private struct NutrientMapping {
    let jsonKey: String
    let identifier: HKQuantityTypeIdentifier
    let unit: HKUnit
  }

  private static let nutrientMappings: [NutrientMapping] = [
    NutrientMapping(jsonKey: "calories", identifier: .dietaryEnergyConsumed, unit: .kilocalorie()),
    NutrientMapping(jsonKey: "proteinGrams", identifier: .dietaryProtein, unit: .gram()),
    NutrientMapping(jsonKey: "carbsGrams", identifier: .dietaryCarbohydrates, unit: .gram()),
    NutrientMapping(jsonKey: "fatGrams", identifier: .dietaryFatTotal, unit: .gram()),
    NutrientMapping(jsonKey: "saturatedFatGrams", identifier: .dietaryFatSaturated, unit: .gram()),
    NutrientMapping(jsonKey: "monounsaturatedFatGrams", identifier: .dietaryFatMonounsaturated, unit: .gram()),
    NutrientMapping(jsonKey: "polyunsaturatedFatGrams", identifier: .dietaryFatPolyunsaturated, unit: .gram()),
    NutrientMapping(jsonKey: "fiberGrams", identifier: .dietaryFiber, unit: .gram()),
    NutrientMapping(jsonKey: "sugarGrams", identifier: .dietarySugar, unit: .gram()),
    NutrientMapping(jsonKey: "sodiumMg", identifier: .dietarySodium, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "cholesterolMg", identifier: .dietaryCholesterol, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "potassiumMg", identifier: .dietaryPotassium, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "calciumMg", identifier: .dietaryCalcium, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "ironMg", identifier: .dietaryIron, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "vitaminAMcg", identifier: .dietaryVitaminA, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "vitaminB6Mg", identifier: .dietaryVitaminB6, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "vitaminB12Mcg", identifier: .dietaryVitaminB12, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "vitaminCMg", identifier: .dietaryVitaminC, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "vitaminDMcg", identifier: .dietaryVitaminD, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "vitaminEMg", identifier: .dietaryVitaminE, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "vitaminKMcg", identifier: .dietaryVitaminK, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "thiaminMg", identifier: .dietaryThiamin, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "riboflavinMg", identifier: .dietaryRiboflavin, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "niacinMg", identifier: .dietaryNiacin, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "folateMcg", identifier: .dietaryFolate, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "biotinMcg", identifier: .dietaryBiotin, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "pantothenicAcidMg", identifier: .dietaryPantothenicAcid, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "magnesiumMg", identifier: .dietaryMagnesium, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "phosphorusMg", identifier: .dietaryPhosphorus, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "zincMg", identifier: .dietaryZinc, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "seleniumMcg", identifier: .dietarySelenium, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "copperMg", identifier: .dietaryCopper, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "manganeseMg", identifier: .dietaryManganese, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "chlorideMg", identifier: .dietaryChloride, unit: .gramUnit(with: .milli)),
    NutrientMapping(jsonKey: "iodineMcg", identifier: .dietaryIodine, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "chromiumMcg", identifier: .dietaryChromium, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "molybdenumMcg", identifier: .dietaryMolybdenum, unit: .gramUnit(with: .micro)),
    NutrientMapping(jsonKey: "caffeineMg", identifier: .dietaryCaffeine, unit: .gramUnit(with: .milli)),
  ]

  private var shareTypes: Set<HKSampleType> {
    Set(Self.nutrientMappings.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) })
  }

  private var readTypes: Set<HKObjectType> {
    var types: Set<HKObjectType> = Set(
      Self.nutrientMappings.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) }
    )
    if let foodType = HKObjectType.correlationType(forIdentifier: .food) {
      types.insert(foodType)
    }
    return types
  }

  func getStatus() -> [String: Any] {
    return [
      "status": HKHealthStore.isHealthDataAvailable() ? "available" : "unavailable"
    ]
  }

  func hasWritePermission() -> Bool {
    guard HKHealthStore.isHealthDataAvailable(),
          let energyType = HKObjectType.quantityType(forIdentifier: .dietaryEnergyConsumed) else {
      return false
    }
    return healthStore.authorizationStatus(for: energyType) == .sharingAuthorized
  }

  func hasReadPermission() -> Bool {
    // Apple HealthKit intentionally hides read-permission denial for user privacy.
    // Report read availability once HealthKit is available and authorized for sharing
    // or authorization has been requested.
    guard HKHealthStore.isHealthDataAvailable() else { return false }
    return hasWritePermission() || hasRequestedAuthThisSession
  }

  func requestPermissions(completion: @escaping (Bool) -> Void) {
    guard HKHealthStore.isHealthDataAvailable() else {
      completion(false)
      return
    }
    healthStore.requestAuthorization(toShare: shareTypes, read: readTypes) { [weak self] success, _ in
      self?.hasRequestedAuthThisSession = true
      DispatchQueue.main.async {
        completion(success && (self?.hasWritePermission() ?? false))
      }
    }
  }

  func writeNutrition(args: [String: Any], completion: @escaping ([String: Any]) -> Void) {
    guard HKHealthStore.isHealthDataAvailable(),
          let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else {
      completion(["success": false, "error": "Apple Health is unavailable on this device."])
      return
    }

    let clientRecordId = (args["clientRecordId"] as? String) ?? UUID().uuidString
    let name = (args["name"] as? String) ?? "Stew Pot Meal"
    let mealType = (args["mealType"] as? String) ?? "lunch"
    let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
    let startMs = (args["startTimeMillis"] as? NSNumber)?.int64Value ?? nowMs
    let endMs = (args["endTimeMillis"] as? NSNumber)?.int64Value ?? (startMs + 15 * 60 * 1000)

    let startDate = Date(timeIntervalSince1970: TimeInterval(startMs) / 1000.0)
    let endDate = Date(timeIntervalSince1970: TimeInterval(max(endMs, startMs + 1000)) / 1000.0)

    let sharedMeta: [String: Any] = [
      HKMetadataKeyFoodType: name,
      HKMetadataKeySyncIdentifier: clientRecordId,
      HKMetadataKeySyncVersion: NSNumber(value: nowMs),
      Self.mealTypeMetaKey: mealType,
    ]

    var samples = Set<HKSample>()
    for mapping in Self.nutrientMappings {
      guard let rawVal = (args[mapping.jsonKey] as? NSNumber)?.doubleValue,
            rawVal > 0,
            let qType = HKObjectType.quantityType(forIdentifier: mapping.identifier) else {
        continue
      }
      let quantity = HKQuantity(unit: mapping.unit, doubleValue: rawVal)
      let sample = HKQuantitySample(
        type: qType,
        quantity: quantity,
        start: startDate,
        end: endDate,
        metadata: sharedMeta
      )
      samples.insert(sample)
    }

    guard !samples.isEmpty else {
      completion(["success": false, "error": "No non-zero nutrition fields to record."])
      return
    }

    let correlation = HKCorrelation(
      type: foodType,
      start: startDate,
      end: endDate,
      objects: samples,
      metadata: sharedMeta
    )

    healthStore.save(correlation) { success, error in
      DispatchQueue.main.async {
        if success {
          completion([
            "success": true,
            "recordId": correlation.uuid.uuidString,
          ])
        } else {
          completion([
            "success": false,
            "error": error?.localizedDescription ?? "Could not write to Apple Health.",
          ])
        }
      }
    }
  }

  func deleteNutrition(args: [String: Any], completion: @escaping (Bool) -> Void) {
    guard HKHealthStore.isHealthDataAvailable(),
          let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else {
      completion(false)
      return
    }

    let recordId = args["recordId"] as? String
    let clientRecordId = args["clientRecordId"] as? String

    var subpredicates: [NSPredicate] = []
    if let recordId = recordId, let uuid = UUID(uuidString: recordId) {
      subpredicates.append(HKQuery.predicateForObject(with: uuid))
    }
    if let clientRecordId = clientRecordId, !clientRecordId.isEmpty {
      subpredicates.append(
        HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [clientRecordId])
      )
    }
    guard !subpredicates.isEmpty else {
      completion(false)
      return
    }

    let predicate = NSCompoundPredicate(orPredicateWithSubpredicates: subpredicates)
    let query = HKCorrelationQuery(type: foodType, predicate: predicate, samplePredicates: nil) {
      [weak self] _, correlations, _ in
      guard let self = self, let matches = correlations, !matches.isEmpty else {
        DispatchQueue.main.async { completion(false) }
        return
      }

      var objectsToDelete: [HKObject] = []
      for corr in matches {
        objectsToDelete.append(corr)
        objectsToDelete.append(contentsOf: corr.objects)
      }

      self.healthStore.delete(objectsToDelete) { success, _ in
        DispatchQueue.main.async {
          completion(success)
        }
      }
    }
    healthStore.execute(query)
  }

  func readNutrition(args: [String: Any], completion: @escaping ([[String: Any]]) -> Void) {
    guard HKHealthStore.isHealthDataAvailable(),
          let foodType = HKCorrelationType.correlationType(forIdentifier: .food) else {
      completion([])
      return
    }

    let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
    let defaultStartMs = nowMs - Int64(14 * 24 * 60 * 60 * 1000)
    let startMs = (args["startTimeMillis"] as? NSNumber)?.int64Value ?? defaultStartMs
    let endMs = (args["endTimeMillis"] as? NSNumber)?.int64Value ?? nowMs

    let startDate = Date(timeIntervalSince1970: TimeInterval(startMs) / 1000.0)
    let endDate = Date(timeIntervalSince1970: TimeInterval(endMs) / 1000.0)
    let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)

    let query = HKCorrelationQuery(type: foodType, predicate: predicate, samplePredicates: nil) {
      _, correlations, _ in
      var out: [[String: Any]] = []
      for corr in (correlations ?? []) {
        var row: [String: Any] = [
          "recordId": corr.uuid.uuidString,
          "name": (corr.metadata?[HKMetadataKeyFoodType] as? String) ?? "Apple Health Meal",
          "mealType": (corr.metadata?[Self.mealTypeMetaKey] as? String) ?? "lunch",
          "startTimeMillis": Int64(corr.startDate.timeIntervalSince1970 * 1000),
          "endTimeMillis": Int64(corr.endDate.timeIntervalSince1970 * 1000),
        ]

        for sample in corr.objects {
          guard let qSample = sample as? HKQuantitySample else { continue }
          for mapping in Self.nutrientMappings {
            if qSample.quantityType.identifier == mapping.identifier.rawValue {
              let existing = (row[mapping.jsonKey] as? Double) ?? 0.0
              row[mapping.jsonKey] = existing + qSample.quantity.doubleValue(for: mapping.unit)
              break
            }
          }
        }
        out.append(row)
      }
      DispatchQueue.main.async {
        completion(out)
      }
    }
    healthStore.execute(query)
  }

  func openHealthSettings() {
    DispatchQueue.main.async {
      if let healthUrl = URL(string: "x-apple-health://"), UIApplication.shared.canOpenURL(healthUrl) {
        UIApplication.shared.open(healthUrl, options: [:], completionHandler: nil)
      } else if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(settingsUrl, options: [:], completionHandler: nil)
      }
    }
  }
}
