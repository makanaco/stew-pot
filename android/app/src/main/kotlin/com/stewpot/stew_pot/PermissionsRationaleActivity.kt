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
                "Stew Pot uses Health Connect exclusively to WRITE detailed nutrition " +
                    "information (calories, macros, fiber, sugar, sodium, and micronutrients) " +
                    "for meals you choose to log.\n\n" +
                    "Write-only guarantee: Stew Pot does NOT request or hold permission to " +
                    "read any data from Health Connect."
            )
            .setPositiveButton("Got it") { dialog, _ ->
                dialog.dismiss()
                finish()
            }
            .setOnCancelListener { finish() }
            .show()
    }
}
