package com.stewpot.stew_pot

import android.content.Intent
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
        private const val DEEP_LINKS_CHANNEL = "com.stewpot.stew_pot/deep_links"
    }

    private lateinit var healthConnectManager: HealthConnectManager
    private lateinit var requestPermissionLauncher: ActivityResultLauncher<Set<String>>
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var deepLinkChannel: MethodChannel? = null
    private var initialDeepLink: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        healthConnectManager = HealthConnectManager(applicationContext)
        if (intent?.action == Intent.ACTION_VIEW) {
            initialDeepLink = intent?.dataString
        }

        requestPermissionLauncher = registerForActivityResult(
            PermissionController.createRequestPermissionResultContract()
        ) { granted ->
            val hasFull = granted.containsAll(HealthConnectManager.NUTRITION_PERMISSIONS)
            val hasWrite = granted.contains(
                androidx.health.connect.client.permission.HealthPermission.getWritePermission(
                    androidx.health.connect.client.records.NutritionRecord::class
                )
            )
            pendingPermissionResult?.success(hasFull || hasWrite)
            pendingPermissionResult = null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            val link = intent.dataString
            if (!link.isNullOrBlank()) {
                deepLinkChannel?.invokeMethod("onLink", link)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        deepLinkChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEEP_LINKS_CHANNEL
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        result.success(initialDeepLink)
                        initialDeepLink = null
                    }
                    else -> result.notImplemented()
                }
            }
        }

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
                            "writeOnly" to false,
                            "permissions" to HealthConnectManager.NUTRITION_PERMISSIONS.toList(),
                        )
                    )
                }

                "getPermissionState" -> {
                    lifecycleScope.launch {
                        try {
                            result.success(healthConnectManager.getPermissionState())
                        } catch (e: Exception) {
                            result.error("HEALTH_CONNECT_ERROR", e.message, null)
                        }
                    }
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

                "hasReadPermission" -> {
                    lifecycleScope.launch {
                        try {
                            result.success(healthConnectManager.hasReadPermission())
                        } catch (e: Exception) {
                            result.error("HEALTH_CONNECT_ERROR", e.message, null)
                        }
                    }
                }

                "requestPermissions", "requestWritePermission" -> {
                    if (healthConnectManager.getSdkStatus() != "available") {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    if (pendingPermissionResult != null) {
                        result.error("IN_PROGRESS", "Permission request already in progress.", null)
                        return@setMethodCallHandler
                    }
                    pendingPermissionResult = result
                    requestPermissionLauncher.launch(HealthConnectManager.NUTRITION_PERMISSIONS)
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

                "deleteNutrition" -> {
                    val recordId = call.argument<String>("recordId")
                    val clientRecordId = call.argument<String>("clientRecordId")
                    lifecycleScope.launch {
                        try {
                            val deleted = healthConnectManager.deleteNutritionRecord(
                                recordId = recordId,
                                clientRecordId = clientRecordId,
                            )
                            result.success(deleted)
                        } catch (e: Exception) {
                            result.error("DELETE_FAILED", e.message, null)
                        }
                    }
                }

                "readNutrition" -> {
                    val startMs = (call.argument<Number>("startTimeMillis"))?.toLong()
                        ?: (System.currentTimeMillis() - 14L * 24 * 60 * 60 * 1000)
                    val endMs = (call.argument<Number>("endTimeMillis"))?.toLong()
                        ?: System.currentTimeMillis()
                    lifecycleScope.launch {
                        try {
                            val records = healthConnectManager.readNutritionRecords(startMs, endMs)
                            result.success(records)
                        } catch (e: SecurityException) {
                            result.error("PERMISSION_DENIED", e.message, null)
                        } catch (e: Exception) {
                            result.error("READ_FAILED", e.message, null)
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
