import Foundation
import CryptoKit

/// لقطة الويدجت: تُحفظ مشفرة AES-GCM بمفتاح محمي بحماية ملفات iOS الكاملة،
/// وإن تعذّر Keychain المشترك تُحفظ بملف محمي بحماية ملفات iOS الكاملة.
/// لا قيم صحية نصية مكشوفة في التفضيلات المشتركة.
struct WidgetSnapshot: Codable {
    var sleepScore: Int
    var stepsToday: Double
    var stepGoal: Int
    var latestHeartRate: Double
    var heartZone: Int
    var appLanguage: String
    var updatedAt: Double
}

enum SecureSnapshotStore {
    static let groupID = "group.com.ayoub.sleepsteps"
    private static let service = "com.ayoub.sleepsteps.secure"
    private static let account = "widget-snapshot-key"
    private static let blobKey = "secureSnapshotV1"

    // تشفير/فك نقيان قابلان للاختبار
    static func encrypt(_ data: Data, key: SymmetricKey) throws -> Data {
        try AES.GCM.seal(data, using: key).combined ?? Data()
    }
    static func decrypt(_ data: Data, key: SymmetricKey) throws -> Data {
        try AES.GCM.open(try AES.GCM.SealedBox(combined: data), using: key)
    }

    private static var keyFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent("widget-snapshot.key")
    }

    /// مفتاح AES عشوائي بملف محمي بحماية ملفات iOS الكاملة داخل مجموعة التطبيق،
    /// حتى يقرأه الويدجت دون صلاحيات Keychain مشتركة قد تكسر التوقيع.
    private static func key(create: Bool) -> SymmetricKey? {
        guard let file = keyFile else { return nil }
        if let data = try? Data(contentsOf: file), data.count == 32 {
            return SymmetricKey(data: data)
        }
        guard create else { return nil }
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }
        do {
            try keyData.write(to: file, options: [.atomic, .completeFileProtection])
            return newKey
        } catch { return nil }
    }

    private static var fallbackFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent("widget-snapshot.json")
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: groupID),
              let json = try? JSONEncoder().encode(snapshot) else { return }
        // إزالة أي قيم نصية قديمة مكشوفة
        for k in ["sleepScore", "stepsToday", "stepGoal", "latestHeartRate", "heartZone"] {
            defaults.removeObject(forKey: k)
        }
        if let key = key(create: true),
           let blob = try? encrypt(json, key: key), !blob.isEmpty {
            defaults.set(blob, forKey: blobKey)
            if let file = fallbackFile { try? FileManager.default.removeItem(at: file) }
        } else if let file = fallbackFile {
            // حماية ملفات iOS الكاملة: مشفر عند السكون حتى فتح الجهاز
            try? json.write(to: file, options: [.atomic, .completeFileProtection])
            defaults.removeObject(forKey: blobKey)
        }
        defaults.set(snapshot.appLanguage, forKey: "appLanguage")
        defaults.set(snapshot.updatedAt, forKey: "updatedAt")
    }

    static func load() -> WidgetSnapshot? {
        if let defaults = UserDefaults(suiteName: groupID),
           let blob = defaults.data(forKey: blobKey),
           let key = key(create: false),
           let json = try? decrypt(blob, key: key) {
            return try? JSONDecoder().decode(WidgetSnapshot.self, from: json)
        }
        if let file = fallbackFile, let json = try? Data(contentsOf: file) {
            return try? JSONDecoder().decode(WidgetSnapshot.self, from: json)
        }
        return nil
    }
}
