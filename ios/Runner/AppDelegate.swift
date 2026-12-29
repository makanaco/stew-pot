import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let healthKitManager = HealthKitManager()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: HealthKitManager.channelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "DEALLOCATED", message: "AppDelegate released", details: nil))
        return
      }

      switch call.method {
      case "getStatus":
        result(self.healthKitManager.getStatus())
      case "hasWritePermission":
        result(self.healthKitManager.hasWritePermission())
      case "hasReadPermission":
        result(self.healthKitManager.hasReadPermission())
      case "requestPermissions":
        self.healthKitManager.requestPermissions { granted in
          result(granted)
        }
      case "writeNutrition":
        let args = (call.arguments as? [String: Any]) ?? [:]
        self.healthKitManager.writeNutrition(args: args) { response in
          result(response)
        }
      case "deleteNutrition":
        let args = (call.arguments as? [String: Any]) ?? [:]
        self.healthKitManager.deleteNutrition(args: args) { deleted in
          result(deleted)
        }
      case "readNutrition":
        let args = (call.arguments as? [String: Any]) ?? [:]
        self.healthKitManager.readNutrition(args: args) { records in
          result(records)
        }
      case "openHealthConnectSettings":
        self.healthKitManager.openHealthSettings()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
