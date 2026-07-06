import Flutter
import UIKit

@objc(DocumentScannerPlugin)
public class DocumentScannerPlugin: NSObject, FlutterPlugin, UIApplicationDelegate {

    /// Bundle that holds the plugin's resources (e.g. the gallery icon).
    /// Swift Package Manager exposes them through `Bundle.module`, while
    /// CocoaPods copies them next to the class, reachable via `Bundle(for:)`.
    static var resourceBundle: Bundle {
        #if SWIFT_PACKAGE
        return Bundle.module
        #else
        return Bundle(for: DocumentScannerPlugin.self)
        #endif
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "document_scanner", binaryMessenger: registrar.messenger())
        let instance = DocumentScannerPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.addApplicationDelegate(instance)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "getPictures" {
            let args = call.arguments as? Dictionary<String, Any> ?? [:]
            let scannerOptions = ScannerOptions.fromArguments(args: call.arguments)

            // Get save directory path
            let tempDirPath = getDocumentsDirectory()
            let currentDateTime = Date()
            let df = DateFormatter()
            df.dateFormat = "yyyyMMdd-HHmmss"
            let formattedDate = df.string(from: currentDateTime)
            let saveTo = tempDirPath.appendingPathComponent(formattedDate + ".\(scannerOptions.imageFormat.rawValue)").path

            let canUseGallery = args["can_use_gallery"] as? Bool ?? false

            guard let viewController = Self.resolveFlutterViewController() else {
                result(FlutterError(code: "no_view_controller",
                                    message: "Unable to resolve a FlutterViewController to present the scanner.",
                                    details: nil))
                return
            }
            let destinationViewController = HomeViewController()
            destinationViewController.setParams(saveTo: saveTo, canUseGallery: canUseGallery)
            destinationViewController._result = result
            destinationViewController.scannerOptions = scannerOptions
            viewController.present(destinationViewController, animated: true, completion: nil)
        } else if call.method == "getPicturesFromGallery" {
            let args = call.arguments as? Dictionary<String, Any> ?? [:]
            let scannerOptions = ScannerOptions.fromArguments(args: call.arguments)

            // Get save directory path
            let tempDirPath = getDocumentsDirectory()
            let currentDateTime = Date()
            let df = DateFormatter()
            df.dateFormat = "yyyyMMdd-HHmmss"
            let formattedDate = df.string(from: currentDateTime)
            let saveTo = tempDirPath.appendingPathComponent(formattedDate + ".\(scannerOptions.imageFormat.rawValue)").path

            guard Self.resolveFlutterViewController() != nil else {
                result(FlutterError(code: "no_view_controller",
                                    message: "Unable to resolve a FlutterViewController to present the gallery picker.",
                                    details: nil))
                return
            }
            let destinationViewController = HomeViewController()
            destinationViewController.setParams(saveTo: saveTo, canUseGallery: false)
            destinationViewController._result = result
            destinationViewController.scannerOptions = scannerOptions
            destinationViewController.selectPhoto()
        } else {
            result(FlutterMethodNotImplemented)
            return
        }
    }

    func getDocumentsDirectory() -> URL {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        let documentsDirectory = paths[0]
        return documentsDirectory
    }

    /// Resolves the `FlutterViewController` that should present the scanner.
    ///
    /// The legacy path (`UIApplication.shared.delegate?.window?.rootViewController`)
    /// only works under the pre-scene app lifecycle. When the host app adopts the
    /// scene-based lifecycle (`UISceneDelegateClassName`, e.g. `FlutterSceneDelegate`),
    /// the window belongs to the scene and `delegate.window` is `nil`, so we must fall
    /// back to walking the connected scenes.
    static func resolveFlutterViewController() -> FlutterViewController? {
        let app = UIApplication.shared

        // Works under the pre-scene app lifecycle.
        if let del = app.delegate as? FlutterAppDelegate,
           let window = del.window,
           let f = flutterViewController(from: window.rootViewController) {
            return f
        }

        // Scene-based lifecycle: `delegate.window` is nil, the window lives on the scene.
        if #available(iOS 13.0, *) {
            for scene in app.connectedScenes {
                guard let windowScene = scene as? UIWindowScene else { continue }
                for window in windowScene.windows {
                    if let f = flutterViewController(from: window.rootViewController) {
                        return f
                    }
                }
            }
        }

        return nil
    }

    /// Recursively unwraps navigation/tab/child/presented containers to find the
    /// embedded `FlutterViewController`.
    private static func flutterViewController(from root: UIViewController?) -> FlutterViewController? {
        guard let root = root else { return nil }
        if let f = root as? FlutterViewController { return f }
        if let nav = root as? UINavigationController {
            return flutterViewController(from: nav.visibleViewController)
        }
        if let tab = root as? UITabBarController {
            return flutterViewController(from: tab.selectedViewController)
        }
        for child in root.children {
            if let f = flutterViewController(from: child) { return f }
        }
        if let presented = root.presentedViewController {
            return flutterViewController(from: presented)
        }
        return nil
    }

    /// Scene-aware replacement for the deprecated `UIApplication.shared.keyWindow`,
    /// which is unreliable (often `nil`) under the scene-based lifecycle.
    static func keyWindow() -> UIWindow? {
        let app = UIApplication.shared
        if #available(iOS 13.0, *) {
            let windows = app.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap { $0.windows }
            if let key = windows.first(where: { $0.isKeyWindow }) {
                return key
            }
            if let visible = windows.first(where: { !$0.isHidden }) {
                return visible
            }
            return windows.first
        }
        return app.keyWindow
    }
}
