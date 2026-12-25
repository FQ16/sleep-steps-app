import SwiftUI
import UIKit

/// Arms automatic mode on every launch — including the background
/// launches iOS makes for significant-change / visit events, which
/// is how sending resumes in the car without opening the app.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        LocationSender.shared.armOnLaunch()
        return true
    }
}

@main
struct PhoneGpsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
