import WidgetKit
import SwiftUI
import CryptoKit
import Security

struct QamarEntry: TimelineEntry {
    let date: Date
    let sleepScore: Int
    let steps: Double
    let stepGoal: Int
    let heartRate: Double
    let zone: Int
    let arabic: Bool
}

struct QamarProvider: TimelineProvider {
    func placeholder(in context: Context) -> QamarEntry {
        QamarEntry(date: Date(), sleepScore: 82, steps: 6400, stepGoal: 10000,
                   heartRate: 72, zone: 0, arabic: true)
    }
    func getSnapshot(in context: Context, completion: @escaping (QamarEntry) -> Void) {
        completion(readEntry())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<QamarEntry>) -> Void) {
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [readEntry()], policy: .after(next)))
    }
    private func readEntry() -> QamarEntry {
        let snap = SecureWidgetSnapshot.load()
        let lang = UserDefaults(suiteName: "group.com.ayoub.sleepsteps")?
            .string(forKey: "appLanguage") ?? "system"
        let arabic = lang == "ar" || (lang == "system" &&
            Locale.current.language.languageCode?.identifier == "ar")
        return QamarEntry(
            date: Date(),
            sleepScore: snap?.sleepScore ?? -1,
            steps: snap?.stepsToday ?? 0,
            stepGoal: max(1, snap?.stepGoal ?? 8000),
            heartRate: snap?.latestHeartRate ?? -1,
            zone: snap?.heartZone ?? -1,
            arabic: arabic)
    }
}

struct QamarWidgetView: View {
    var entry: QamarEntry
    @Environment(\.widgetFamily) private var family
    private let zoneColors: [Color] = [.blue, .green, .yellow, .orange, .red]
    private func t(_ ar: String, _ en: String) -> String { entry.arabic ? ar : en }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "moon.stars.fill").foregroundStyle(.yellow)
                Text(t("قمر", "Qamar")).font(.headline.bold()).foregroundStyle(.white)
                Spacer()
                if entry.sleepScore >= 0 {
                    Text("\(entry.sleepScore)")
                        .font(.title2.bold()).foregroundStyle(.cyan)
                    Text(t("نوم", "sleep")).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
            }
            HStack(spacing: 5) {
                Image(systemName: "shoeprints.fill").foregroundStyle(.green)
                Text("\(Int(entry.steps)) / \(entry.stepGoal)")
                    .font(.subheadline.bold()).foregroundStyle(.white)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.22))
                    Capsule().fill(LinearGradient(colors: [.green, .cyan],
                                                  startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width *
                               min(1, entry.steps / Double(entry.stepGoal)))
                }
            }
            .frame(height: 7)
            if family == .systemMedium {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill").foregroundStyle(.red)
                    if entry.heartRate > 0 {
                        Text("\(Int(entry.heartRate.rounded())) \(t("ن/د", "bpm"))")
                            .font(.subheadline.bold()).foregroundStyle(.white)
                        if entry.zone >= 0 && entry.zone < 5 {
                            Text(t("المنطقة \(entry.zone + 1)", "Zone \(entry.zone + 1)"))
                                .font(.caption.bold()).foregroundStyle(zoneColors[entry.zone])
                        }
                    } else {
                        Text(t("لا قراءة نبض بعد", "No heart-rate reading yet"))
                            .font(.caption).foregroundStyle(.white.opacity(0.75))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .environment(\.layoutDirection, entry.arabic ? .rightToLeft : .leftToRight)
        .containerBackground(for: .widget) {
            ZStack {
                LinearGradient(colors: [Color(red: 0.02, green: 0.04, blue: 0.16),
                                        Color(red: 0.18, green: 0.09, blue: 0.45),
                                        Color(red: 0.02, green: 0.22, blue: 0.34)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(RadialGradient(colors: [.cyan.opacity(0.40), .cyan.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 110))
                    .frame(width: 220, height: 220).offset(x: 90, y: 60)
                Circle()
                    .fill(RadialGradient(colors: [.purple.opacity(0.42), .purple.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 90))
                    .frame(width: 180, height: 180).offset(x: -80, y: -50)
            }
        }
    }
}

struct QamarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "QamarWidget", provider: QamarProvider()) { entry in
            QamarWidgetView(entry: entry)
        }
        .configurationDisplayName("Qamar | قمر")
        .description("Sleep score, steps and heart-rate zone. درجة النوم والخطوات ومنطقة النبض.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct QamarWidgetBundle: WidgetBundle {
    var body: some Widget { QamarWidget() }
}

// MARK: - قراءة لقطة الويدجت المشفرة (AES-GCM، مفتاح Keychain مشترك)
struct SecureWidgetSnapshot: Codable {
    var sleepScore: Int
    var stepsToday: Double
    var stepGoal: Int
    var latestHeartRate: Double
    var heartZone: Int
    var appLanguage: String
    var updatedAt: Double

    static func load() -> SecureWidgetSnapshot? {
        let group = "group.com.ayoub.sleepsteps"
        if let blob = UserDefaults(suiteName: group)?.data(forKey: "secureSnapshotV1") {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "com.ayoub.sleepsteps.secure",
                kSecAttrAccount as String: "widget-snapshot-key",
                kSecAttrAccessGroup as String: group,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne
            ]
            var item: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
               let keyData = item as? Data, keyData.count == 32,
               let box = try? AES.GCM.SealedBox(combined: blob),
               let json = try? AES.GCM.open(box, using: SymmetricKey(data: keyData)) {
                return try? JSONDecoder().decode(SecureWidgetSnapshot.self, from: json)
            }
        }
        if let file = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("widget-snapshot.json"),
           let json = try? Data(contentsOf: file) {
            return try? JSONDecoder().decode(SecureWidgetSnapshot.self, from: json)
        }
        return nil
    }
}
