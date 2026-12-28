import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    private var lockWindow: UIWindow?
    private let lockScreen = LockViewController()
    private let shade = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Keychain survives reinstalls; web data does not. Reset on a fresh install.
        if !UserDefaults.standard.bool(forKey: "installed") {
            Passcode.reset()
            UserDefaults.standard.set(true, forKey: "installed")
        }
        let main = UIWindow(frame: UIScreen.main.bounds)
        main.rootViewController = UINavigationController(rootViewController: BrowserViewController())
        main.makeKeyAndVisible()
        window = main
        lock()
        return true
    }

    func lock() {
        guard lockWindow == nil else { return }
        window?.endEditing(true)
        lockScreen.prepare()
        lockScreen.onUnlock = { [weak self] in
            self?.lockWindow?.isHidden = true
            self?.lockWindow = nil
            self?.window?.makeKeyAndVisible()
        }
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.windowLevel = .alert + 1
        w.rootViewController = lockScreen
        w.makeKeyAndVisible()
        lockWindow = w
    }

    func changeCode() {
        lock()
        lockScreen.startChange()
    }

    func applicationWillResignActive(_ application: UIApplication) {
        guard let window = window else { return }
        shade.frame = window.bounds
        window.addSubview(shade)
    }

    func applicationDidEnterBackground(_ application: UIApplication) { lock() }

    func applicationDidBecomeActive(_ application: UIApplication) {
        shade.removeFromSuperview()
    }
}
