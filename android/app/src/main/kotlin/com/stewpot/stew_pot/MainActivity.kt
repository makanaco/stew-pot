package com.stewpot.stew_pot

import android.os.Bundle
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.PermissionController
import androidx.lifecycle.lifecycleScope
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.launch

class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val HEALTH_CONNECT_CHANNEL = "com.stewpot.stew_pot/health_connect"
        private const val BACKGROUND_SYNC_CHANNEL = "com.stewpot.stew_pot/background_sync"
    }

    private lateinit var healthConnectManager: HealthConnectManager
    private lateinit var requestPermissionLauncher: ActivityResultLauncher<Set<String>>
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        healthConnectManager = HealthConnectManager(applicationContext)

        requestPermissionLauncher = registerForActivityResult(
            PermissionController.createRequestPermissionResultContract()
        ) { granted ->
            val hasWrite = granted.containsAll(HealthConnectManager.WRITE_ONLY_PERMISSIONS)
            pendingPermissionResult?.success(hasWrite)
            pendingPermissionResult = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BACKGROUND_SYNC_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startOrUpdate" -> {
                    val title = call.argument<String>("title") ?: "Syncing Stew Pot Recipes"
                    val text = call.argument<String>("text") ?: "Growing your recipe library..."
                    val progress = call.argument<Int>("progress") ?: 0
                    val max = call.argument<Int>("max") ?: 0
                    RecipeSyncForegroundService.startOrUpdate(
                        applicationContext,
                        title,
                        text,
                        progress,
                        max,
                    )
                    result.success(true)
                }

                "stop" -> {
                    RecipeSyncForegroundService.stop(applicationContext)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HEALTH_CONNECT_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getStatus" -> {
                    val status = healthConnectManager.getSdkStatus()
                    result.success(
                        mapOf(
                            "status" to status,
                            "writeOnly" to true,
                            "permissions" to HealthConnectManager.WRITE_ONLY_PERMISSIONS.toList(),
                        )
                    )
                }

                "hasWritePermission" -> {
                    lifecycleScope.launch {
                        try {
                            result.success(healthConnectManager.hasWritePermission())
                        } catch (e: Exception) {
                            result.error("HEALTH_CONNECT_ERROR", e.message, null)
                        }
                    }
                }

                "requestWritePermission" -> {
                    if (healthConnectManager.getSdkStatus() != "available") {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    if (pendingPermissionResult != null) {
                        result.error("IN_PROGRESS", "Permission request already in progress.", null)
                        return@setMethodCallHandler
                    }
                    pendingPermissionResult = result
                    requestPermissionLauncher.launch(HealthConnectManager.WRITE_ONLY_PERMISSIONS)
                }

                "writeNutrition" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?>
                    if (args == null) {
                        result.error("INVALID_ARGS", "Expected nutrition map payload.", null)
                        return@setMethodCallHandler
                    }
                    lifecycleScope.launch {
                        try {
                            val response = healthConnectManager.writeNutritionRecord(args)
                            result.success(response)
                        } catch (e: SecurityException) {
                            result.error("PERMISSION_DENIED", e.message, null)
                        } catch (e: Exception) {
                            result.error("WRITE_FAILED", e.message, null)
                        }
                    }
                }

                "openHealthConnectSettings" -> {
                    healthConnectManager.openHealthConnectSettings()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }
}
