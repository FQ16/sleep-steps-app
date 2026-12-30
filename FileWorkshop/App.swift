import SwiftUI
import UIKit
import LocalAuthentication

@main
struct FileWorkshopApp: App {
    @StateObject private var store = Store()

    init() {
        // أشرطة تنقل وتبويبات زجاجية داكنة موحدة مع الهوية
        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.backgroundColor = UIColor(red: 0.016, green: 0.024, blue: 0.039, alpha: 0.72)
        nav.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        nav.titleTextAttributes = [.foregroundColor: UIColor.white]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = .white
        let tab = UITabBarAppearance()
        tab.configureWithTransparentBackground()
        tab.backgroundColor = UIColor(red: 0.016, green: 0.024, blue: 0.039, alpha: 0.78)
        tab.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        tab.stackedLayoutAppearance.selected.iconColor = .white
        tab.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor.white]
        tab.stackedLayoutAppearance.normal.iconColor = UIColor(white: 0.62, alpha: 1)
        tab.stackedLayoutAppearance.normal.titleTextAttributes =
            [.foregroundColor: UIColor(white: 0.62, alpha: 1)]
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UISearchBar.appearance().tintColor = .white
        UISegmentedControl.appearance().selectedSegmentTintColor =
            UIColor(white: 1, alpha: 0.92)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.foregroundColor: UIColor.black], for: .selected)
        UISegmentedControl.appearance().setTitleTextAttributes(
            [.foregroundColor: UIColor.white], for: .normal)
    }
    @State private var unlocked = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if !store.settings.onboardingDone {
                    OnboardingView()
                } else if store.settings.biometricLock && !unlocked {
                    LockView {
                        authenticate()
                    }
                } else {
                    RootView()
                }
            }
            .environmentObject(store)
            .environment(\.layoutDirection, store.settings.language == "ar" ? .rightToLeft : .leftToRight)
            .environment(\.locale, Locale(identifier: store.settings.language))
            .tint(Themes.accent(settings: store.settings))
            .preferredColorScheme(.dark)
            .onOpenURL { url in
                handle(url)
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background && store.settings.biometricLock {
                    unlocked = false
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = store.toast {
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 13)
                        .energyGlass(corner: 24, strong: true)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 84)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: store.toast)
        }
    }


    private func handle(_ url: URL) {
        if url.scheme == "http" || url.scheme == "https" {
            store.pendingDownloadURL = url.absoluteString
            store.showToast(store.settings.language == "en" ? "We opened the link in Video Downloads." : "فتحنا الرابط في قسم تحميل المقاطع.")
            return
        }
        do {
            let imported = try Files.copyIntoLibrary(url)
            store.pendingImport = imported
            store.refreshLibrary()
            store.showToast(store.settings.language == "en" ? "We imported the file into your library." : "استوردنا الملف إلى مكتبتك.")
        } catch {
            store.showToast(store.settings.language == "en" ? "The file could not be imported." : "تعذر استيراد الملف.")
        }
    }

    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication
        if context.canEvaluatePolicy(policy, error: &error) {
            context.evaluatePolicy(policy, localizedReason: store.settings.language == "en" ? "Unlock the app to access your files." : "افتح التطبيق للوصول إلى ملفاتك.") { success, _ in
                Task { @MainActor in
                    if success { unlocked = true }
                }
            }
        } else {
            unlocked = true
        }
    }
}

struct LockView: View {
    @EnvironmentObject var store: Store
    let unlock: () -> Void
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                BrandLogoView(height: 210)
                VStack(spacing: 10) {
                    Text("ENERGY")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.4), radius: 16)
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(EnergyPalette.ice)
                        .energyGlassCircle(size: 62)
                        .accessibilityHidden(true)
                    Text(store.settings.language == "en"
                         ? "Use your face, fingerprint, or device passcode to unlock."
                         : "استخدم بصمتك أو رمز جهازك للفتح.")
                        .font(.body)
                        .foregroundStyle(EnergyPalette.muted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button { unlock() } label: {
                    Text(store.settings.language == "en" ? "Unlock now" : "افتح الآن")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.energyPrimary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 36)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .onAppear { unlock() }
    }
}
