import Foundation
import Compression

// تنفيذ أصلي لصيغة الأرشيف المضغوط: كتابة وقراءة بطريقتي التخزين والضغط،
// مع التحقق من البصمات ومنع الخروج من مجلد الاستخراج.

enum CRC32 {
    private static let table: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
            return c
        }
    }()
    static func compute(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFFFFFF
    }
}

enum Deflate {
    static func compress(_ data: Data) -> Data? {
        if data.isEmpty { return Data() }
        let capacity = data.count + 1024
        var dst = [UInt8](repeating: 0, count: capacity)
        let written = data.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> Int in
            guard let base = src.baseAddress else { return 0 }
            return compression_encode_buffer(&dst, capacity,
                                             base.assumingMemoryBound(to: UInt8.self), data.count,
                                             nil, COMPRESSION_ZLIB)
        }
        if written == 0 { return nil }
        return Data(dst.prefix(written))
    }
    static func decompress(_ data: Data, expectedSize: Int) -> Data? {
        if expectedSize == 0 { return Data() }
        var capacity = max(expectedSize, 1024)
        for _ in 0..<4 {
            var dst = [UInt8](repeating: 0, count: capacity)
            let written = data.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> Int in
                guard let base = src.baseAddress else { return 0 }
                return compression_decode_buffer(&dst, capacity,
                                                 base.assumingMemoryBound(to: UInt8.self), data.count,
                                                 nil, COMPRESSION_ZLIB)
            }
            if written == expectedSize { return Data(dst.prefix(written)) }
            if written > 0 && written < capacity { return Data(dst.prefix(written)) }
            capacity *= 2
        }
        return nil
    }
}

private extension Data {
    mutating func appendLE16(_ v: UInt16) {
        append(UInt8(v & 0xFF)); append(UInt8((v >> 8) & 0xFF))
    }
    mutating func appendLE32(_ v: UInt32) {
        append(UInt8(v & 0xFF)); append(UInt8((v >> 8) & 0xFF))
        append(UInt8((v >> 16) & 0xFF)); append(UInt8((v >> 24) & 0xFF))
    }
    func le16(at offset: Int) -> Int {
        Int(self[offset]) | (Int(self[offset + 1]) << 8)
    }
    func le32(at offset: Int) -> UInt32 {
        UInt32(self[offset]) | (UInt32(self[offset + 1]) << 8) |
        (UInt32(self[offset + 2]) << 16) | (UInt32(self[offset + 3]) << 24)
    }
}

struct ZipEntryInfo {
    let name: String
    let compressedSize: Int
    let size: Int
    let method: Int
    let crc: UInt32
    let localOffset: Int
    var isDirectory: Bool { name.hasSuffix("/") }
}

enum ZipTools {
    /// كتابة أرشيف من ملفات، level: صفر تخزين، واحد سريع، اثنان متوسط، ثلاثة أقوى
    static func create(files: [URL], level: Int) throws -> Data {
        var out = Data()
        var central = Data()
        var count = 0
        for file in files {
            let data = try Data(contentsOf: file)
            let name = file.lastPathComponent
            let nameData = Data(name.utf8)
            var method: UInt16 = 0
            var payload = data
            if level > 0, data.count > 64, let deflated = Deflate.compress(data), deflated.count < data.count {
                method = 8
                payload = deflated
            }
            let crc = CRC32.compute(data)
            let offset = out.count
            out.appendLE32(0x04034b50)
            out.appendLE16(20)
            out.appendLE16(0x0800) // أسماء بترميز عالمي
            out.appendLE16(method)
            out.appendLE16(0)
            out.appendLE16(0x21) // تاريخ ثابت بسيط
            out.appendLE32(crc)
            out.appendLE32(UInt32(payload.count))
            out.appendLE32(UInt32(data.count))
            out.appendLE16(UInt16(nameData.count))
            out.appendLE16(0)
            out.append(nameData)
            out.append(payload)

            central.appendLE32(0x02014b50)
            central.appendLE16(20)
            central.appendLE16(20)
            central.appendLE16(0x0800)
            central.appendLE16(method)
            central.appendLE16(0)
            central.appendLE16(0x21)
            central.appendLE32(crc)
            central.appendLE32(UInt32(payload.count))
            central.appendLE32(UInt32(data.count))
            central.appendLE16(UInt16(nameData.count))
            central.appendLE16(0) // إضافي
            central.appendLE16(0) // تعليق
            central.appendLE16(0) // قرص
            central.appendLE16(0) // سمات داخلية
            central.appendLE32(0) // سمات خارجية
            central.appendLE32(UInt32(offset))
            central.append(nameData)
            count += 1
        }
        let centralOffset = out.count
        out.append(central)
        out.appendLE32(0x06054b50)
        out.appendLE16(0)
        out.appendLE16(0)
        out.appendLE16(UInt16(count))
        out.appendLE16(UInt16(count))
        out.appendLE32(UInt32(central.count))
        out.appendLE32(UInt32(centralOffset))
        out.appendLE16(0)
        return out
    }

    static func entries(of data: Data) throws -> [ZipEntryInfo] {
        guard data.count >= 22 else { throw FWError.msg("هذا الملف ليس أرشيفًا مضغوطًا صالحًا") }
        // البحث عن سجل نهاية الدليل المركزي من آخر الملف
        var eocd = -1
        let start = max(0, data.count - 22 - 65536)
        var i = data.count - 22
        while i >= start {
            if data.le32(at: i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw FWError.msg("لم نجد دليل الأرشيف، قد يكون الملف تالفًا أو محميًا") }
        let total = data.le16(at: eocd + 10)
        var pos = Int(data.le32(at: eocd + 16))
        var result: [ZipEntryInfo] = []
        for _ in 0..<total {
            guard pos + 46 <= data.count, data.le32(at: pos) == 0x02014b50 else {
                throw FWError.msg("دليل الأرشيف تالف")
            }
            let method = data.le16(at: pos + 10)
            let crc = data.le32(at: pos + 16)
            let comp = Int(data.le32(at: pos + 20))
            let size = Int(data.le32(at: pos + 24))
            let nameLen = data.le16(at: pos + 28)
            let extraLen = data.le16(at: pos + 30)
            let commentLen = data.le16(at: pos + 32)
            let localOffset = Int(data.le32(at: pos + 42))
            let nameStart = pos + 46
            guard nameStart + nameLen <= data.count else { throw FWError.msg("اسم ملف تالف في الأرشيف") }
            let nameData = data.subdata(in: nameStart..<(nameStart + nameLen))
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            result.append(ZipEntryInfo(name: name, compressedSize: comp, size: size,
                                       method: method, crc: crc, localOffset: localOffset))
            pos = nameStart + nameLen + extraLen + commentLen
        }
        return result
    }

    static func extractData(entry: ZipEntryInfo, from data: Data) throws -> Data {
        let pos = entry.localOffset
        guard pos + 30 <= data.count, data.le32(at: pos) == 0x04034b50 else {
            throw FWError.msg("موضع ملف داخل الأرشيف تالف: \(entry.name)")
        }
        let nameLen = data.le16(at: pos + 26)
        let extraLen = data.le16(at: pos + 28)
        let dataStart = pos + 30 + nameLen + extraLen
        let dataEnd = dataStart + entry.compressedSize
        guard dataEnd <= data.count else { throw FWError.msg("بيانات ناقصة في الأرشيف: \(entry.name)") }
        let payload = data.subdata(in: dataStart..<dataEnd)
        let result: Data
        switch entry.method {
        case 0:
            result = payload
        case 8:
            guard let inflated = Deflate.decompress(payload, expectedSize: entry.size) else {
                throw FWError.msg("تعذر فك ضغط: \(entry.name)")
            }
            result = inflated
        default:
            throw FWError.msg("طريقة ضغط غير مدعومة في هذا الأرشيف (رقم \(entry.method))، وقد يكون محميًا بكلمة مرور")
        }
        return result
    }

    /// مسار آمن داخل مجلد الاستخراج، يرفض الخروج منه
    static func safeDestination(entryName: String, in dir: URL) -> URL? {
        var parts: [String] = []
        for part in entryName.split(separator: "/") {
            let p = String(part)
            if p == ".." || p == "." || p.isEmpty { return nil }
            parts.append(Files.sanitize(p))
        }
        if parts.isEmpty { return nil }
        var dest = dir
        for p in parts { dest = dest.appendingPathComponent(p) }
        let dirPath = dir.standardizedFileURL.path
        if !dest.standardizedFileURL.path.hasPrefix(dirPath + "/") { return nil }
        return dest
    }

    static func extract(archive: URL, to dir: URL, match: String = "") throws -> [URL] {
        let data = try Data(contentsOf: archive)
        let list = try entries(of: data)
        Files.ensure(dir)
        var written: [URL] = []
        for entry in list where !entry.isDirectory {
            if !match.isEmpty && !entry.name.localizedCaseInsensitiveContains(match) { continue }
            guard let dest = safeDestination(entryName: entry.name, in: dir) else {
                throw FWError.msg("رفضنا مسارًا خطيرًا داخل الأرشيف: \(entry.name)")
            }
            let content = try extractData(entry: entry, from: data)
            let finalDest = FileManager.default.fileExists(atPath: dest.path)
                ? Files.uniqueURL(in: dest.deletingLastPathComponent(), name: dest.lastPathComponent)
                : dest
            try Files.write(content, to: finalDest)
            written.append(finalDest)
        }
        if written.isEmpty {
            throw FWError.msg(match.isEmpty ? "الأرشيف فارغ" : "لا يوجد ملف يطابق كلمة البحث داخل الأرشيف")
        }
        return written
    }

    static func test(archive: URL) throws -> String {
        let data = try Data(contentsOf: archive)
        let list = try entries(of: data)
        var ok = 0
        var bad: [String] = []
        for entry in list where !entry.isDirectory {
            do {
                let content = try extractData(entry: entry, from: data)
                if CRC32.compute(content) == entry.crc && content.count == entry.size { ok += 1 }
                else { bad.append(entry.name) }
            } catch {
                bad.append(entry.name)
            }
        }
        if bad.isEmpty { return "الأرشيف سليم: \(ok) ملف اجتاز اختبار البصمة." }
        return "ملفات سليمة: \(ok)\nملفات تالفة أو غير مدعومة (\(bad.count)):\n" + bad.joined(separator: "\n")
    }

    static func preview(archive: URL) throws -> String {
        let data = try Data(contentsOf: archive)
        let list = try entries(of: data)
        var total: Int64 = 0
        var lines: [String] = []
        for entry in list {
            total += Int64(entry.size)
            if entry.isDirectory {
                lines.append("مجلد: \(entry.name)")
            } else {
                lines.append("\(entry.name) — \(Fmt.size(Int64(entry.size)))")
            }
        }
        return "عدد العناصر: \(list.count)\nالحجم بعد الفك: \(Fmt.size(total))\nحجم الأرشيف: \(Fmt.size(Int64(data.count)))\n\n" + lines.joined(separator: "\n")
    }

    /// قراءة أرشيف تار البسيط وفكه
    static func extractTar(archive: URL, to dir: URL) throws -> [URL] {
        let data = try Data(contentsOf: archive)
        guard data.count >= 512 else { throw FWError.msg("هذا الملف ليس أرشيف تار صالحًا") }
        Files.ensure(dir)
        var written: [URL] = []
        var offset = 0
        func field(_ start: Int, _ length: Int) -> String {
            let slice = data.subdata(in: (offset + start)..<min(data.count, offset + start + length))
            let bytes = slice.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespaces)
        }
        while offset + 512 <= data.count {
            let name = field(0, 100)
            if name.isEmpty { break }
            let sizeText = field(124, 12)
            let size = Int(sizeText, radix: 8) ?? 0
            let typeFlag = data[offset + 156]
            let prefix = field(345, 155)
            let fullName = prefix.isEmpty ? name : prefix + "/" + name
            let contentStart = offset + 512
            let blocks = (size + 511) / 512
            if typeFlag == 0 || typeFlag == 48 { // ملف عادي
                if let dest = safeDestination(entryName: fullName, in: dir),
                   contentStart + size <= data.count {
                    let content = data.subdata(in: contentStart..<(contentStart + size))
                    let finalDest = FileManager.default.fileExists(atPath: dest.path)
                        ? Files.uniqueURL(in: dest.deletingLastPathComponent(), name: dest.lastPathComponent)
                        : dest
                    try Files.write(content, to: finalDest)
                    written.append(finalDest)
                }
            }
            offset = contentStart + blocks * 512
        }
        if written.isEmpty { throw FWError.msg("لم نجد ملفات داخل أرشيف التار") }
        return written
    }

    /// تقسيم ملف إلى أجزاء مرقمة بثلاث خانات
    static func split(file: URL, partBytes: Int, to dir: URL) throws -> [URL] {
        let data = try Data(contentsOf: file)
        if data.isEmpty { throw FWError.msg("الملف فارغ") }
        let chunk = max(1024, partBytes)
        var parts: [URL] = []
        var index = 1
        var pos = 0
        while pos < data.count {
            let end = min(data.count, pos + chunk)
            let name = "\(file.lastPathComponent).\(String(format: "%03d", index))"
            let dest = Files.uniqueURL(in: dir, name: name)
            try Files.write(data.subdata(in: pos..<end), to: dest)
            parts.append(dest)
            pos = end
            index += 1
        }
        return parts
    }

    static func join(parts: [URL], name: String, to dir: URL) throws -> URL {
        if parts.isEmpty { throw FWError.msg("اختر أجزاء الملف أولًا") }
        let sorted = parts.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var data = Data()
        for part in sorted { data.append(try Data(contentsOf: part)) }
        let dest = Files.uniqueURL(in: dir, name: Files.sanitize(name))
        try Files.write(data, to: dest)
        return dest
    }
}
