package com.stewpot.stew_pot

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle

/**
 * Displays Stew Pot's Health Connect privacy rationale when invoked from
 * Android's Health Connect permissions management screen.
 */
class PermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        AlertDialog.Builder(this)
            .setTitle("Stew Pot & Health Connect")
            .setMessage(
                "Stew Pot connects with Health Connect for Nutrition (food) records only:\n\n" +
                    "• Write & Delete: Sends full meal nutrition (calories, macros, fiber, sugar, fats, " +
                    "sodium, cholesterol, vitamins & minerals) when you log a meal, and removes that exact " +
                    "record from Health Connect if you delete it from your meal history.\n" +
                    "• Read: Reads your Nutrition records so meals logged in Health Connect stay synced " +
                    "with your Stew Pot daily macro dashboard."
            )
            .setPositiveButton("Got it") { dialog, _ ->
                dialog.dismiss()
                finish()
            }
            .setOnCancelListener { finish() }
            .show()
    }
}
