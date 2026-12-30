import SwiftUI
import LocalAuthentication

@main
struct FileWorkshopApp: App {
    @StateObject private var store = Store()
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
            .preferredColorScheme(colorScheme)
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
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.82))
                        .cornerRadius(24)
                        .padding(.bottom, 84)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.25), value: store.toast)
        }
    }

    private var colorScheme: ColorScheme? {
        switch store.settings.appearance {
        case "فاتح": return .light
        case "داكن": return .dark
        default: return nil
        }
    }

    private func handle(_ url: URL) {
        if url.scheme == "http" || url.scheme == "https" {
            store.pendingDownloadURL = url.absoluteString
            store.showToast("فتحنا الرابط في قسم تحميل المقاطع")
            return
        }
        do {
            let imported = try Files.copyIntoLibrary(url)
            store.pendingImport = imported
            store.refreshLibrary()
            store.showToast("استوردنا الملف إلى مكتبتك")
        } catch {
            store.showToast("تعذر استيراد الملف")
        }
    }

    private func authenticate() {
        let context = LAContext()
        var error: NSError?
        let policy: LAPolicy = .deviceOwnerAuthentication
        if context.canEvaluatePolicy(policy, error: &error) {
            context.evaluatePolicy(policy, localizedReason: "افتح ENERGY للوصول إلى ملفاتك") { success, _ in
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
    let unlock: () -> Void
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 64))
            Text("ENERGY")
                .font(.title2.bold())
            Text("استخدم بصمتك أو رمز جهازك للفتح")
                .foregroundColor(.secondary)
            Button("افتح الآن") { unlock() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding()
        .onAppear { unlock() }
    }
}
