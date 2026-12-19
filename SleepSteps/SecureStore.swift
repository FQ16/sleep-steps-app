import Foundation
import CryptoKit
import Security

/// لقطة الويدجت: تُحفظ مشفرة AES-GCM بمفتاح في Keychain،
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

    private static func key(create: Bool) -> SymmetricKey? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessGroup as String: groupID,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
           let data = item as? Data, data.count == 32 {
            return SymmetricKey(data: data)
        }
        guard create else { return nil }
        let newKey = SymmetricKey(size: .bits256)
        let keyData = newKey.withUnsafeBytes { Data($0) }
        query[kSecValueData as String] = keyData
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        query.removeValue(forKey: kSecReturnData)
        query.removeValue(forKey: kSecMatchLimit)
        guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else { return nil }
        return newKey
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
