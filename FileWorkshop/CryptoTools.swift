import Foundation
import CryptoKit

// صيغة الملف المشفر: ستة أحرف تعريف، ثم ستة عشر بايت ملحًا،
// ثم بيانات التشفير المدمجة التي تحمل رقمًا فريدًا وبصمة تحقق.
// المفتاح يشتق من كلمة المرور والملح بتكرار التجزئة عشرين ألف مرة.

enum CryptoTools {
    static let magic = Data("FWENC1".utf8)
    static let iterations = 20000

    static func deriveKey(password: String, salt: Data) -> SymmetricKey {
        var material = salt + Data(password.utf8)
        for _ in 0..<iterations {
            material = Data(SHA256.hash(data: material))
        }
        return SymmetricKey(data: material)
    }

    static func encrypt(data: Data, password: String) throws -> Data {
        if password.count < 4 { throw FWError.msg("كلمة المرور قصيرة، اختر أربع خانات على الأقل") }
        var salt = Data(count: 16)
        let status = salt.withUnsafeMutableBytes { ptr in
            SecRandomCopyBytes(kSecRandomDefault, 16, ptr.baseAddress!)
        }
        guard status == errSecSuccess else { throw FWError.msg("تعذر توليد ملح التشفير") }
        let key = deriveKey(password: password, salt: salt)
        let sealed = try AES.GCM.seal(data, using: key)
        guard let combined = sealed.combined else { throw FWError.msg("فشل التشفير") }
        return magic + salt + combined
    }

    static func decrypt(data: Data, password: String) throws -> Data {
        guard data.count > magic.count + 16 + 28, data.prefix(magic.count) == magic else {
            throw FWError.msg("هذا الملف ليس مشفرًا بصيغة هذا التطبيق")
        }
        let salt = data.subdata(in: magic.count..<(magic.count + 16))
        let combined = data.subdata(in: (magic.count + 16)..<data.count)
        let key = deriveKey(password: password, salt: salt)
        do {
            let box = try AES.GCM.SealedBox(combined: combined)
            return try AES.GCM.open(box, using: key)
        } catch {
            throw FWError.msg("كلمة المرور غير صحيحة أو الملف تالف")
        }
    }

    static func encryptFile(_ url: URL, password: String) throws -> URL {
        let data = try Data(contentsOf: url)
        let encrypted = try encrypt(data: data, password: password)
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "مشفر", ext: "fwenc")
        try Files.write(encrypted, to: dest)
        return dest
    }

    static func decryptFile(_ url: URL, password: String) throws -> URL {
        let data = try Data(contentsOf: url)
        let plain = try decrypt(data: data, password: password)
        var base = url.deletingPathExtension().lastPathComponent
        base = base.replacingOccurrences(of: "-مشفر", with: "")
        let ext = (base as NSString).pathExtension
        let name = ext.isEmpty ? base + "-مفكوك" : base
        let dest = Files.uniqueURL(in: Files.library, name: name)
        try Files.write(plain, to: dest)
        return dest
    }
}
