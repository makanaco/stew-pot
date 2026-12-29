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
            Metadata.manualEntry(
                clientRecordId = clientRecordId,
                clientRecordVersion = System.currentTimeMillis(),
            )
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
            energy = positiveDoubleArg(args, "calories")?.let { Energy.kilocalories(it) },
            energyFromFat = positiveDoubleArg(args, "energyFromFatKcal")?.let { Energy.kilocalories(it) },
            protein = positiveDoubleArg(args, "proteinGrams")?.let { Mass.grams(it) },
            totalCarbohydrate = positiveDoubleArg(args, "carbsGrams")?.let { Mass.grams(it) },
            totalFat = positiveDoubleArg(args, "fatGrams")?.let { Mass.grams(it) },
            saturatedFat = positiveDoubleArg(args, "saturatedFatGrams")?.let { Mass.grams(it) },
            transFat = positiveDoubleArg(args, "transFatGrams")?.let { Mass.grams(it) },
            unsaturatedFat = positiveDoubleArg(args, "unsaturatedFatGrams")?.let { Mass.grams(it) },
            monounsaturatedFat = positiveDoubleArg(args, "monounsaturatedFatGrams")?.let { Mass.grams(it) },
            polyunsaturatedFat = positiveDoubleArg(args, "polyunsaturatedFatGrams")?.let { Mass.grams(it) },
            dietaryFiber = positiveDoubleArg(args, "fiberGrams")?.let { Mass.grams(it) },
            sugar = positiveDoubleArg(args, "sugarGrams")?.let { Mass.grams(it) },
            cholesterol = positiveDoubleArg(args, "cholesterolMg")?.let { Mass.milligrams(it) },
            sodium = positiveDoubleArg(args, "sodiumMg")?.let { Mass.milligrams(it) },
            potassium = positiveDoubleArg(args, "potassiumMg")?.let { Mass.milligrams(it) },
            calcium = positiveDoubleArg(args, "calciumMg")?.let { Mass.milligrams(it) },
            iron = positiveDoubleArg(args, "ironMg")?.let { Mass.milligrams(it) },
            magnesium = positiveDoubleArg(args, "magnesiumMg")?.let { Mass.milligrams(it) },
            phosphorus = positiveDoubleArg(args, "phosphorusMg")?.let { Mass.milligrams(it) },
            zinc = positiveDoubleArg(args, "zincMg")?.let { Mass.milligrams(it) },
            selenium = positiveDoubleArg(args, "seleniumMcg")?.let { Mass.micrograms(it) },
            copper = positiveDoubleArg(args, "copperMg")?.let { Mass.milligrams(it) },
            manganese = positiveDoubleArg(args, "manganeseMg")?.let { Mass.milligrams(it) },
            chloride = positiveDoubleArg(args, "chlorideMg")?.let { Mass.milligrams(it) },
            chromium = positiveDoubleArg(args, "chromiumMcg")?.let { Mass.micrograms(it) },
            iodine = positiveDoubleArg(args, "iodineMcg")?.let { Mass.micrograms(it) },
            molybdenum = positiveDoubleArg(args, "molybdenumMcg")?.let { Mass.micrograms(it) },
            vitaminA = positiveDoubleArg(args, "vitaminAMcg")?.let { Mass.micrograms(it) },
            thiamin = positiveDoubleArg(args, "thiaminMg")?.let { Mass.milligrams(it) },
            riboflavin = positiveDoubleArg(args, "riboflavinMg")?.let { Mass.milligrams(it) },
            niacin = positiveDoubleArg(args, "niacinMg")?.let { Mass.milligrams(it) },
            pantothenicAcid = positiveDoubleArg(args, "pantothenicAcidMg")?.let { Mass.milligrams(it) },
            vitaminB6 = positiveDoubleArg(args, "vitaminB6Mg")?.let { Mass.milligrams(it) },
            biotin = positiveDoubleArg(args, "biotinMcg")?.let { Mass.micrograms(it) },
            folate = positiveDoubleArg(args, "folateMcg")?.let { Mass.micrograms(it) },
            folicAcid = positiveDoubleArg(args, "folicAcidMcg")?.let { Mass.micrograms(it) },
            vitaminB12 = positiveDoubleArg(args, "vitaminB12Mcg")?.let { Mass.micrograms(it) },
            vitaminC = positiveDoubleArg(args, "vitaminCMg")?.let { Mass.milligrams(it) },
            vitaminD = positiveDoubleArg(args, "vitaminDMcg")?.let { Mass.micrograms(it) },
            vitaminE = positiveDoubleArg(args, "vitaminEMg")?.let { Mass.milligrams(it) },
            vitaminK = positiveDoubleArg(args, "vitaminKMcg")?.let { Mass.micrograms(it) },
            caffeine = positiveDoubleArg(args, "caffeineMg")?.let { Mass.milligrams(it) },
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
                "energyFromFatKcal" to (r.energyFromFat?.inKilocalories ?: 0.0),
                "proteinGrams" to (r.protein?.inGrams ?: 0.0),
                "carbsGrams" to (r.totalCarbohydrate?.inGrams ?: 0.0),
                "fatGrams" to (r.totalFat?.inGrams ?: 0.0),
                "saturatedFatGrams" to (r.saturatedFat?.inGrams ?: 0.0),
                "transFatGrams" to (r.transFat?.inGrams ?: 0.0),
                "unsaturatedFatGrams" to (r.unsaturatedFat?.inGrams ?: 0.0),
                "monounsaturatedFatGrams" to (r.monounsaturatedFat?.inGrams ?: 0.0),
                "polyunsaturatedFatGrams" to (r.polyunsaturatedFat?.inGrams ?: 0.0),
                "fiberGrams" to (r.dietaryFiber?.inGrams ?: 0.0),
                "sugarGrams" to (r.sugar?.inGrams ?: 0.0),
                "cholesterolMg" to (r.cholesterol?.inMilligrams ?: 0.0),
                "sodiumMg" to (r.sodium?.inMilligrams ?: 0.0),
                "potassiumMg" to (r.potassium?.inMilligrams ?: 0.0),
                "calciumMg" to (r.calcium?.inMilligrams ?: 0.0),
                "ironMg" to (r.iron?.inMilligrams ?: 0.0),
                "magnesiumMg" to (r.magnesium?.inMilligrams ?: 0.0),
                "phosphorusMg" to (r.phosphorus?.inMilligrams ?: 0.0),
                "zincMg" to (r.zinc?.inMilligrams ?: 0.0),
                "seleniumMcg" to (r.selenium?.inMicrograms ?: 0.0),
                "copperMg" to (r.copper?.inMilligrams ?: 0.0),
                "manganeseMg" to (r.manganese?.inMilligrams ?: 0.0),
                "chlorideMg" to (r.chloride?.inMilligrams ?: 0.0),
                "chromiumMcg" to (r.chromium?.inMicrograms ?: 0.0),
                "iodineMcg" to (r.iodine?.inMicrograms ?: 0.0),
                "molybdenumMcg" to (r.molybdenum?.inMicrograms ?: 0.0),
                "vitaminAMcg" to (r.vitaminA?.inMicrograms ?: 0.0),
                "thiaminMg" to (r.thiamin?.inMilligrams ?: 0.0),
                "riboflavinMg" to (r.riboflavin?.inMilligrams ?: 0.0),
                "niacinMg" to (r.niacin?.inMilligrams ?: 0.0),
                "pantothenicAcidMg" to (r.pantothenicAcid?.inMilligrams ?: 0.0),
                "vitaminB6Mg" to (r.vitaminB6?.inMilligrams ?: 0.0),
                "biotinMcg" to (r.biotin?.inMicrograms ?: 0.0),
                "folateMcg" to (r.folate?.inMicrograms ?: 0.0),
                "folicAcidMcg" to (r.folicAcid?.inMicrograms ?: 0.0),
                "vitaminB12Mcg" to (r.vitaminB12?.inMicrograms ?: 0.0),
                "vitaminCMg" to (r.vitaminC?.inMilligrams ?: 0.0),
                "vitaminDMcg" to (r.vitaminD?.inMicrograms ?: 0.0),
                "vitaminEMg" to (r.vitaminE?.inMilligrams ?: 0.0),
                "vitaminKMcg" to (r.vitaminK?.inMicrograms ?: 0.0),
                "caffeineMg" to (r.caffeine?.inMilligrams ?: 0.0),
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

    private fun positiveDoubleArg(args: Map<String, Any?>, key: String): Double? {
        val value = (args[key] as? Number)?.toDouble() ?: return null
        return if (value > 0.0) value else null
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
