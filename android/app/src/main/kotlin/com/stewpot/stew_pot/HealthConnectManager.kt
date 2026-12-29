package com.stewpot.stew_pot

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.MealType
import androidx.health.connect.client.records.NutritionRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Mass
import java.time.Instant
import java.time.ZoneId

/**
 * Full two-way Health Connect Nutrition (Food) integration for Stew Pot.
 *
 * Requests READ_NUTRITION and WRITE_NUTRITION to:
 * - Write complete meal nutrition (calories, macros, fiber, sugar, fats, sodium,
 *   cholesterol, vitamins & minerals) with stable clientRecordId.
 * - Delete a specific logged meal from Health Connect when removed from Stew Pot history.
 * - Read nutrition records from Health Connect to keep food logs in sync.
 */
class HealthConnectManager(private val context: Context) {

    companion object {
        const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"

        val NUTRITION_PERMISSIONS: Set<String> = setOf(
            HealthPermission.getReadPermission(NutritionRecord::class),
            HealthPermission.getWritePermission(NutritionRecord::class),
        )
    }

    fun getSdkStatus(): String {
        return when (HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PACKAGE)) {
            HealthConnectClient.SDK_AVAILABLE -> "available"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update_required"
            else -> "unavailable"
        }
    }

    private fun getClientOrNull(): HealthConnectClient? {
        if (HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PACKAGE) != HealthConnectClient.SDK_AVAILABLE) {
            return null
        }
        return HealthConnectClient.getOrCreate(context)
    }

    suspend fun getPermissionState(): Map<String, Boolean> {
        val client = getClientOrNull()
            ?: return mapOf("read" to false, "write" to false, "all" to false)
        val granted = client.permissionController.getGrantedPermissions()
        val hasRead = granted.contains(HealthPermission.getReadPermission(NutritionRecord::class))
        val hasWrite = granted.contains(HealthPermission.getWritePermission(NutritionRecord::class))
        return mapOf(
            "read" to hasRead,
            "write" to hasWrite,
            "all" to (hasRead && hasWrite),
        )
    }

    suspend fun hasWritePermission(): Boolean {
        val client = getClientOrNull() ?: return false
        val granted = client.permissionController.getGrantedPermissions()
        return granted.contains(HealthPermission.getWritePermission(NutritionRecord::class))
    }

    suspend fun hasReadPermission(): Boolean {
        val client = getClientOrNull() ?: return false
        val granted = client.permissionController.getGrantedPermissions()
        return granted.contains(HealthPermission.getReadPermission(NutritionRecord::class))
    }

    /**
     * Writes a complete [NutritionRecord] to Health Connect.
     * Uses [clientRecordId] so Stew Pot can accurately update or delete this exact meal later.
     */
    suspend fun writeNutritionRecord(args: Map<String, Any?>): Map<String, Any?> {
        val client = getClientOrNull()
            ?: throw IllegalStateException("Health Connect is not available on this device.")

        if (!hasWritePermission()) {
            throw SecurityException("Missing Health Connect WRITE_NUTRITION permission.")
        }

        val mealName = (args["name"] as? String)?.takeIf { it.isNotBlank() } ?: "Stew Pot Meal"
        val clientRecordId = (args["clientRecordId"] as? String)?.takeIf { it.isNotBlank() }
        val startEpochMs = (args["startTimeMillis"] as? Number)?.toLong() ?: System.currentTimeMillis()
        val endEpochMs = (args["endTimeMillis"] as? Number)?.toLong() ?: (startEpochMs + 15 * 60 * 1000L)

        val startInstant = Instant.ofEpochMilli(startEpochMs)
        val endInstant = Instant.ofEpochMilli(maxOf(endEpochMs, startEpochMs + 1000L))
        val zoneOffset = ZoneId.systemDefault().rules.getOffset(startInstant)

        val mealType = mapMealType(args["mealType"] as? String)

        val metadata = if (clientRecordId != null) {
            Metadata.manualEntry(clientRecordId = clientRecordId)
        } else {
            Metadata.manualEntry()
        }

        val record = NutritionRecord(
            startTime = startInstant,
            startZoneOffset = zoneOffset,
            endTime = endInstant,
            endZoneOffset = zoneOffset,
            metadata = metadata,
            name = mealName,
            mealType = mealType,
            energy = doubleArg(args, "calories")?.let { Energy.kilocalories(it) },
            protein = doubleArg(args, "proteinGrams")?.let { Mass.grams(it) },
            totalCarbohydrate = doubleArg(args, "carbsGrams")?.let { Mass.grams(it) },
            totalFat = doubleArg(args, "fatGrams")?.let { Mass.grams(it) },
            saturatedFat = doubleArg(args, "saturatedFatGrams")?.let { Mass.grams(it) },
            transFat = doubleArg(args, "transFatGrams")?.let { Mass.grams(it) },
            unsaturatedFat = doubleArg(args, "unsaturatedFatGrams")?.let { Mass.grams(it) },
            dietaryFiber = doubleArg(args, "fiberGrams")?.let { Mass.grams(it) },
            sugar = doubleArg(args, "sugarGrams")?.let { Mass.grams(it) },
            sodium = doubleArg(args, "sodiumMg")?.let { Mass.milligrams(it) },
            cholesterol = doubleArg(args, "cholesterolMg")?.let { Mass.milligrams(it) },
            potassium = doubleArg(args, "potassiumMg")?.let { Mass.milligrams(it) },
            calcium = doubleArg(args, "calciumMg")?.let { Mass.milligrams(it) },
            iron = doubleArg(args, "ironMg")?.let { Mass.milligrams(it) },
            vitaminA = doubleArg(args, "vitaminAMcg")?.let { Mass.micrograms(it) },
            vitaminC = doubleArg(args, "vitaminCMg")?.let { Mass.milligrams(it) },
            vitaminD = doubleArg(args, "vitaminDMcg")?.let { Mass.micrograms(it) },
        )

        val response = client.insertRecords(listOf(record))
        val recordId = response.recordIdsList.firstOrNull() ?: ""
        return mapOf(
            "success" to true,
            "recordId" to recordId,
            "clientRecordId" to (clientRecordId ?: ""),
            "mealType" to mealType,
        )
    }

    /**
     * Deletes a previously logged Stew Pot meal from Health Connect by its Health Connect
     * [recordId] and/or stable [clientRecordId].
     */
    suspend fun deleteNutritionRecord(
        recordId: String?,
        clientRecordId: String?,
    ): Boolean {
        val client = getClientOrNull() ?: return false
        if (!hasWritePermission()) return false

        val recordIds = listOfNotNull(recordId?.takeIf { it.isNotBlank() })
        val clientIds = listOfNotNull(clientRecordId?.takeIf { it.isNotBlank() })
        if (recordIds.isEmpty() && clientIds.isEmpty()) return false

        client.deleteRecords(
            recordType = NutritionRecord::class,
            recordIdsList = recordIds,
            clientRecordIdsList = clientIds,
        )
        return true
    }

    /**
     * Reads [NutritionRecord] entries from Health Connect in the given time window.
     */
    suspend fun readNutritionRecords(
        startTimeMillis: Long,
        endTimeMillis: Long,
    ): List<Map<String, Any?>> {
        val client = getClientOrNull() ?: return emptyList()
        if (!hasReadPermission()) {
            throw SecurityException("Missing Health Connect READ_NUTRITION permission.")
        }

        val request = ReadRecordsRequest(
            recordType = NutritionRecord::class,
            timeRangeFilter = TimeRangeFilter.between(
                Instant.ofEpochMilli(startTimeMillis),
                Instant.ofEpochMilli(endTimeMillis),
            ),
        )
        val response = client.readRecords(request)
        return response.records.map { r ->
            mapOf(
                "recordId" to r.metadata.id,
                "clientRecordId" to (r.metadata.clientRecordId ?: ""),
                "dataOrigin" to r.metadata.dataOrigin.packageName,
                "name" to (r.name ?: "Health Connect Meal"),
                "mealType" to reverseMealType(r.mealType),
                "startTimeMillis" to r.startTime.toEpochMilli(),
                "endTimeMillis" to r.endTime.toEpochMilli(),
                "calories" to (r.energy?.inKilocalories ?: 0.0),
                "proteinGrams" to (r.protein?.inGrams ?: 0.0),
                "carbsGrams" to (r.totalCarbohydrate?.inGrams ?: 0.0),
                "fatGrams" to (r.totalFat?.inGrams ?: 0.0),
                "saturatedFatGrams" to (r.saturatedFat?.inGrams ?: 0.0),
                "transFatGrams" to (r.transFat?.inGrams ?: 0.0),
                "unsaturatedFatGrams" to (r.unsaturatedFat?.inGrams ?: 0.0),
                "fiberGrams" to (r.dietaryFiber?.inGrams ?: 0.0),
                "sugarGrams" to (r.sugar?.inGrams ?: 0.0),
                "sodiumMg" to (r.sodium?.inMilligrams ?: 0.0),
                "cholesterolMg" to (r.cholesterol?.inMilligrams ?: 0.0),
                "potassiumMg" to (r.potassium?.inMilligrams ?: 0.0),
                "calciumMg" to (r.calcium?.inMilligrams ?: 0.0),
                "ironMg" to (r.iron?.inMilligrams ?: 0.0),
                "vitaminAMcg" to (r.vitaminA?.inMicrograms ?: 0.0),
                "vitaminCMg" to (r.vitaminC?.inMilligrams ?: 0.0),
                "vitaminDMcg" to (r.vitaminD?.inMicrograms ?: 0.0),
            )
        }
    }

    fun openHealthConnectSettings() {
        val status = HealthConnectClient.getSdkStatus(context, HEALTH_CONNECT_PACKAGE)
        val intent = if (status == HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED) {
            Intent(Intent.ACTION_VIEW).apply {
                setPackage("com.android.vending")
                data = Uri.parse(
                    "market://details?id=$HEALTH_CONNECT_PACKAGE&url=healthconnect%3A%2F%2Fonboarding"
                )
                putExtra("overlay", true)
                putExtra("callerId", context.packageName)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        try {
            context.startActivity(intent)
        } catch (_: Exception) {
            val fallback = Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$HEALTH_CONNECT_PACKAGE")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(fallback)
        }
    }

    private fun doubleArg(args: Map<String, Any?>, key: String): Double? {
        val value = (args[key] as? Number)?.toDouble() ?: return null
        return if (value >= 0.0) value else null
    }

    private fun mapMealType(value: String?): Int {
        return when (value?.lowercase()) {
            "breakfast" -> MealType.MEAL_TYPE_BREAKFAST
            "lunch" -> MealType.MEAL_TYPE_LUNCH
            "dinner" -> MealType.MEAL_TYPE_DINNER
            "snack", "snacks" -> MealType.MEAL_TYPE_SNACK
            else -> MealType.MEAL_TYPE_UNKNOWN
        }
    }

    private fun reverseMealType(mealType: Int): String {
        return when (mealType) {
            MealType.MEAL_TYPE_BREAKFAST -> "breakfast"
            MealType.MEAL_TYPE_LUNCH -> "lunch"
            MealType.MEAL_TYPE_DINNER -> "dinner"
            MealType.MEAL_TYPE_SNACK -> "snack"
            else -> "lunch"
        }
    }
}
