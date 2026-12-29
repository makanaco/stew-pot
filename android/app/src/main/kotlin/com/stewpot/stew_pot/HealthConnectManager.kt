package com.stewpot.stew_pot

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.MealType
import androidx.health.connect.client.records.NutritionRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Energy
import androidx.health.connect.client.units.Mass
import java.time.Instant
import java.time.ZoneId

/**
 * Strictly write-only Health Connect integration for Stew Pot.
 *
 * Stew Pot ONLY requests and uses [HealthPermission.getWritePermission(NutritionRecord::class)].
 * It never declares, requests, or invokes any read permissions or read APIs on Health Connect.
 */
class HealthConnectManager(private val context: Context) {

    companion object {
        const val HEALTH_CONNECT_PACKAGE = "com.google.android.apps.healthdata"

        /**
         * Strictly write-only permission set. Never add any read permission here.
         */
        val WRITE_ONLY_PERMISSIONS: Set<String> = setOf(
            HealthPermission.getWritePermission(NutritionRecord::class)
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

    suspend fun hasWritePermission(): Boolean {
        val client = getClientOrNull() ?: return false
        val granted = client.permissionController.getGrantedPermissions()
        return granted.containsAll(WRITE_ONLY_PERMISSIONS)
    }

    /**
     * Writes a detailed [NutritionRecord] to Health Connect.
     * Returns the assigned Health Connect record ID on success.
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
            "mealType" to mealType,
        )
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
}
