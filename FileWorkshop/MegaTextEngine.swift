import Foundation
import CryptoKit
import NaturalLanguage

/// تنفيذ عمليات النصوص والترميز والبصمات والفاحصات والمولدات
enum MegaTextEngine {

    static func save(_ text: String, suffix: String, message: String) throws -> ToolResult {
        let dest = Files.outputURL(base: "نص", suffix: suffix, ext: "txt")
        try Files.write(Data(text.utf8), to: dest)
        return ToolResult(files: [dest], message: message, text: text)
    }

    static func lines(_ text: String) -> [String] { text.components(separatedBy: "\n") }
    static func words(_ text: String) -> [String] {
        text.split { $0.isWhitespace || $0.isNewline }.map(String.init)
    }
    static func sentences(_ text: String) -> [String] {
        var out: [String] = []
        var current = ""
        for ch in text {
            current.append(ch)
            if ".؟!…".contains(ch) {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { out.append(trimmed) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rest.isEmpty { out.append(rest) }
        return out
    }

    static let stopAr: Set<String> = ["في", "من", "إلى", "على", "أن", "إن", "ما", "لا", "هو", "هي",
                                      "كان", "مع", "عن", "بعد", "قبل", "عند", "لدى", "بين", "غير",
                                      "كل", "أي", "هذا", "هذه", "ذلك", "التي", "الذي", "لم", "لن", "قد"]
    static let stopEn: Set<String> = ["the", "a", "an", "and", "or", "of", "to", "in", "is", "are",
                                      "was", "were", "for", "on", "with", "as", "by", "at", "from",
                                      "that", "this", "it", "be", "not", "have", "has"]

    static func keywordScores(_ text: String) -> [(String, Int)] {
        var counts: [String: Int] = [:]
        for word in words(text.lowercased()) {
            let clean = word.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            if clean.count < 3 || stopAr.contains(clean) || stopEn.contains(clean) { continue }
            counts[clean, default: 0] += 1
        }
        return counts.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    // MARK: عمليات النص

    static func runTextOp(preset: [String: String], text: String) throws -> ToolResult {
        let mode = preset["mode"] ?? ""
        let n = MegaEngine.presetInt(preset, "n")
        if text.isEmpty && !mode.hasPrefix("count") {
            throw FWError.msg("الصق أو اكتب النص أولًا")
        }
        switch mode {
        case "countWords": return ToolResult(message: "هذا العد.", text: "الكلمات: \(words(text).count)")
        case "countChars": return ToolResult(message: "هذا العد.", text: "الحروف مع المسافات: \(text.count)")
        case "countCharsNoSpace":
            return ToolResult(message: "هذا العد.", text: "الحروف دون مسافات: \(text.filter { !$0.isWhitespace }.count)")
        case "countLines": return ToolResult(message: "هذا العد.", text: "الأسطر: \(text.isEmpty ? 0 : lines(text).count)")
        case "countSentences": return ToolResult(message: "هذا العد.", text: "الجمل: \(sentences(text).count)")
        case "countParagraphs":
            let paras = text.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            return ToolResult(message: "هذا العد.", text: "الفقرات: \(paras.count)")
        case "readingTime":
            let minutes = Double(words(text).count) / 180
            return ToolResult(message: "هذا وقت القراءة.", text: "وقت القراءة التقريبي: \(Fmt.num(minutes)) دقيقة")
        case "speakingTime":
            let minutes = Double(words(text).count) / 130
            return ToolResult(message: "هذا وقت الإلقاء.", text: "وقت الإلقاء التقريبي: \(Fmt.num(minutes)) دقيقة")
        case "avgWordLen":
            let ws = words(text)
            let avg = ws.isEmpty ? 0 : Double(ws.reduce(0) { $0 + $1.count }) / Double(ws.count)
            return ToolResult(message: "هذا المتوسط.", text: "متوسط طول الكلمة: \(Fmt.num(avg)) حرف")
        case "longestWord":
            return ToolResult(message: "هذه أطول كلمة.", text: words(text).max { $0.count < $1.count } ?? "")
        case "shortestWord":
            return ToolResult(message: "هذه أقصر كلمة.", text: words(text).min { $0.count < $1.count } ?? "")
        case "wordFreq", "wordRank":
            let top = keywordScores(text).prefix(50).map { "\($0.0): \($0.1)" }
            return ToolResult(message: "هذا تكرار الكلمات.", text: top.joined(separator: "\n"))
        case "uniqueWords":
            let unique = Set(words(text.lowercased()))
            return try save(unique.sorted().joined(separator: "\n"), suffix: "كلمات-فريدة",
                            message: "الكلمات الفريدة: \(unique.count)")
        case "cleanSpaces":
            return try save(TextTools.clean(text, spaces: true, blank: false, punct: false),
                            suffix: "منظف", message: "نظّفنا المسافات.")
        case "removeBlank":
            return try save(lines(text).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                .joined(separator: "\n"), suffix: "بدون-فراغات", message: "حذفنا الأسطر الفارغة.")
        case "normalizePunct":
            return try save(TextTools.clean(text, spaces: false, blank: false, punct: true),
                            suffix: "منظف", message: "وحّدنا علامات الترقيم المكررة.")
        case "removePunct":
            return try save(String(text.filter { !$0.isPunctuation }), suffix: "بدون-ترقيم",
                            message: "حذفنا علامات الترقيم.")
        case "removeDigits":
            return try save(String(text.filter { !$0.isNumber }), suffix: "بدون-أرقام",
                            message: "حذفنا الأرقام.")
        case "removeLetters":
            return try save(String(text.filter { !$0.isLetter }), suffix: "بدون-حروف",
                            message: "حذفنا الحروف.")
        case "removeEmoji":
            let cleaned = String(text.unicodeScalars.filter {
                !($0.properties.isEmoji && $0.value > 0x238C)
            }.map { Character($0) })
            return try save(cleaned, suffix: "بدون-رموز", message: "حذفنا الرموز التعبيرية.")
        case "removeLinks":
            var cleaned = text
            for link in regexMatches(#"https?://[^\s<>"']+"#, in: text) {
                cleaned = cleaned.replacingOccurrences(of: link, with: "")
            }
            return try save(cleaned, suffix: "بدون-روابط", message: "حذفنا الروابط.")
        case "removeDiacritics":
            let marks = CharacterSet(charactersIn: "\u{064B}\u{064C}\u{064D}\u{064E}\u{064F}\u{0650}\u{0651}\u{0652}\u{0670}")
            let cleaned = String(text.unicodeScalars.filter { !marks.contains($0) }.map { Character($0) })
            return try save(cleaned, suffix: "بدون-تشكيل", message: "حذفنا التشكيل.")
        case "normalizeHamza":
            var cleaned = text
            for pair in [("إ", "ا"), ("أ", "ا"), ("آ", "ا"), ("ؤ", "و"), ("ئ", "ي")] {
                cleaned = cleaned.replacingOccurrences(of: pair.0, with: pair.1)
            }
            return try save(cleaned, suffix: "همزات-موحدة", message: "وحّدنا الهمزات.")
        case "normalizeTa":
            return try save(text.replacingOccurrences(of: "ة", with: "ه"),
                            suffix: "موحد", message: "وحّدنا التاء المربوطة.")
        case "normalizeAlef":
            return try save(text.replacingOccurrences(of: "ى", with: "ي"),
                            suffix: "موحد", message: "وحّدنا الألف المقصورة.")
        case "digitsToWestern":
            var out = text
            for (i, ar) in "٠١٢٣٤٥٦٧٨٩".enumerated() {
                out = out.replacingOccurrences(of: String(ar), with: String(i))
            }
            return try save(out, suffix: "أرقام-غربية", message: "حوّلنا الأرقام.")
        case "digitsToArabic":
            var out = text
            let arabic = Array("٠١٢٣٤٥٦٧٨٩")
            for i in 0...9 {
                out = out.replacingOccurrences(of: String(i), with: String(arabic[i]))
            }
            return try save(out, suffix: "أرقام-عربية", message: "حوّلنا الأرقام.")
        case "upper": return try save(text.uppercased(), suffix: "كبير", message: "كبّرنا الحروف.")
        case "lower": return try save(text.lowercased(), suffix: "صغير", message: "صغّرنا الحروف.")
        case "titleCase": return try save(text.capitalized, suffix: "عنواني", message: "غيّرنا حالة الحروف.")
        case "sentenceCase":
            let out = sentences(text).map { sentence -> String in
                guard let first = sentence.first else { return sentence }
                return first.uppercased() + sentence.dropFirst()
            }.joined(separator: " ")
            return try save(out, suffix: "جمل", message: "غيّرنا حالة الحروف.")
        case "swapCase":
            let out = String(text.map { ch -> Character in
                ch.isUppercase ? Character(ch.lowercased()) : Character(ch.uppercased())
            })
            return try save(out, suffix: "مقلوب-الحالة", message: "قلبنا حالة الحروف.")
        case "altCase":
            var index = 0
            let out = String(text.map { ch -> Character in
                defer { index += 1 }
                return index % 2 == 0 ? Character(ch.lowercased()) : Character(ch.uppercased())
            })
            return try save(out, suffix: "متناوب", message: "ناوبنا حالة الحروف.")
        case "reverseChars":
            return try save(String(text.reversed()), suffix: "معكوس", message: "عكسنا الحروف.")
        case "reverseWords":
            return try save(words(text).reversed().joined(separator: " "),
                            suffix: "معكوس", message: "عكسنا الكلمات.")
        case "reverseLines":
            return try save(lines(text).reversed().joined(separator: "\n"),
                            suffix: "معكوس", message: "عكسنا الأسطر.")
        case "reverseEachWord":
            return try save(words(text).map { String($0.reversed()) }.joined(separator: " "),
                            suffix: "معكوس", message: "عكسنا كل كلمة.")
        case "sortAsc", "sortDesc", "sortShort", "sortLong", "sortNumeric":
            var ls = lines(text)
            switch mode {
            case "sortDesc": ls.sort(by: >)
            case "sortShort": ls.sort { $0.count < $1.count }
            case "sortLong": ls.sort { $0.count > $1.count }
            case "sortNumeric": ls.sort { (Double($0) ?? 0) < (Double($1) ?? 0) }
            default: ls.sort()
            }
            return try save(ls.joined(separator: "\n"), suffix: "مفرز", message: "فرزنا الأسطر.")
        case "dedupLines":
            return try save(TextTools.dedup(text, sorted: false), suffix: "بدون-تكرار",
                            message: "حذفنا الأسطر المكررة.")
        case "dedupWords":
            var seen = Set<String>()
            let out = words(text).filter { seen.insert($0.lowercased()).inserted }
            return try save(out.joined(separator: " "), suffix: "بدون-تكرار",
                            message: "حذفنا الكلمات المكررة.")
        case "dupLinesOnly":
            var counts: [String: Int] = [:]
            for line in lines(text) { counts[line, default: 0] += 1 }
            let dups = counts.filter { $0.value > 1 }.sorted { $0.value > $1.value }
                .map { "\($0.key) — \($0.value) مرات" }
            return ToolResult(message: "هذه الأسطر المكررة.",
                              text: dups.isEmpty ? "لا تكرار." : dups.joined(separator: "\n"))
        case "shuffleLines":
            return try save(lines(text).shuffled().joined(separator: "\n"),
                            suffix: "مخلوط", message: "خلطنا الأسطر.")
        case "shuffleWords":
            return try save(words(text).shuffled().joined(separator: " "),
                            suffix: "مخلوط", message: "خلطنا الكلمات.")
        case "numberLines", "numDot":
            return try save(lines(text).enumerated().map { "\($0.offset + 1). \($0.element)" }
                .joined(separator: "\n"), suffix: "مرقم", message: "رقّمنا الأسطر.")
        case "numBracket":
            return try save(lines(text).enumerated().map { "\($0.offset + 1)) \($0.element)" }
                .joined(separator: "\n"), suffix: "مرقم", message: "رقّمنا الأسطر.")
        case "numDash":
            return try save(lines(text).enumerated().map { "\($0.offset + 1) - \($0.element)" }
                .joined(separator: "\n"), suffix: "مرقم", message: "رقّمنا الأسطر.")
        case "numArabic":
            let digits = Array("٠١٢٣٤٥٦٧٨٩")
            func arabicNumber(_ value: Int) -> String {
                String(String(value).map { digits[Int(String($0)) ?? 0] })
            }
            return try save(lines(text).enumerated().map { "\(arabicNumber($0.offset + 1)). \($0.element)" }
                .joined(separator: "\n"), suffix: "مرقم", message: "رقّمنا الأسطر.")
        case "bulletLines", "bulletRound":
            return try save(lines(text).map { "• \($0)" }.joined(separator: "\n"),
                            suffix: "نقاط", message: "أضفنا النقاط.")
        case "bulletSquare":
            return try save(lines(text).map { "▪ \($0)" }.joined(separator: "\n"),
                            suffix: "نقاط", message: "أضفنا النقاط.")
        case "bulletStar":
            return try save(lines(text).map { "★ \($0)" }.joined(separator: "\n"),
                            suffix: "نقاط", message: "أضفنا النجوم.")
        case "bulletCheck":
            return try save(lines(text).map { "✓ \($0)" }.joined(separator: "\n"),
                            suffix: "نقاط", message: "أضفنا علامات الصح.")
        case "bulletArrow":
            return try save(lines(text).map { "← \($0)" }.joined(separator: "\n"),
                            suffix: "نقاط", message: "أضفنا الأسهم.")
        case "quoteLines":
            return try save(lines(text).map { "> \($0)" }.joined(separator: "\n"),
                            suffix: "اقتباس", message: "اقتبسنا الأسطر.")
        case "quoteDouble":
            return try save(lines(text).map { "\"\($0)\"" }.joined(separator: "\n"),
                            suffix: "اقتباس", message: "اقتبسنا الأسطر.")
        case "quoteSingle":
            return try save(lines(text).map { "'\($0)'" }.joined(separator: "\n"),
                            suffix: "اقتباس", message: "اقتبسنا الأسطر.")
        case "bracketCurly":
            return try save(lines(text).map { "{\($0)}" }.joined(separator: "\n"),
                            suffix: "أقواس", message: "أحطنا الأسطر بأقواس.")
        case "bracketSquare":
            return try save(lines(text).map { "[\($0)]" }.joined(separator: "\n"),
                            suffix: "أقواس", message: "أحطنا الأسطر بأقواس.")
        case "indent2", "indent4", "indent8", "indentTab":
            let pad = mode == "indentTab" ? "\t" : String(repeating: " ", count: mode == "indent2" ? 2 : mode == "indent4" ? 4 : 8)
            return try save(lines(text).map { pad + $0 }.joined(separator: "\n"),
                            suffix: "مبادئ", message: "أضفنا المسافة البادئة.")
        case "joinSpace":
            return try save(lines(text).joined(separator: " "), suffix: "مدمج", message: "دمجنا الأسطر.")
        case "joinComma":
            return try save(lines(text).joined(separator: "، "), suffix: "مدمج", message: "دمجنا الأسطر.")
        case "splitSentences":
            return try save(sentences(text).joined(separator: "\n"), suffix: "جمل", message: "قسّمنا الجمل.")
        case "splitWords":
            return try save(words(text).joined(separator: "\n"), suffix: "كلمات", message: "قسّمنا الكلمات.")
        case "firstLine":
            return ToolResult(message: "هذا أول سطر.", text: lines(text).first ?? "")
        case "lastLine":
            return ToolResult(message: "هذا آخر سطر.", text: lines(text).last ?? "")
        case "firstSentence":
            return ToolResult(message: "هذه أول جملة.", text: sentences(text).first ?? "")
        case "lastSentence":
            return ToolResult(message: "هذه آخر جملة.", text: sentences(text).last ?? "")
        case "extractLinks":
            let found = regexMatches(#"https?://[^\s<>"']+"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) رابطًا.", text: found.joined(separator: "\n"))
        case "extractEmails":
            let found = regexMatches(#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) بريدًا.", text: found.joined(separator: "\n"))
        case "extractPhones":
            let found = regexMatches(#"(?:\+?966|0)?5\d{8}"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) رقمًا.", text: found.joined(separator: "\n"))
        case "extractNumbers":
            let found = regexMatches(#"-?\d+(?:\.\d+)?"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) رقمًا.", text: found.joined(separator: "\n"))
        case "extractHashtags":
            let found = regexMatches(#"#[\p{L}\p{N}_]+"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) وسمًا.", text: found.joined(separator: "\n"))
        case "extractMentions":
            let found = regexMatches(#"@[\p{L}\p{N}_.]+"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) إشارة.", text: found.joined(separator: "\n"))
        case "extractDates":
            let found = regexMatches(#"\d{4}[-/]\d{1,2}[-/]\d{1,2}|\d{1,2}[-/]\d{1,2}[-/]\d{4}"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) تاريخًا.", text: found.joined(separator: "\n"))
        case "extractIPs":
            let found = regexMatches(#"\b\d{1,3}(?:\.\d{1,3}){3}\b"#, in: text)
            return ToolResult(message: "وجدنا \(found.count) عنوانًا.", text: found.joined(separator: "\n"))
        case "extractArabic":
            let found = words(text).filter { $0.unicodeScalars.contains { (0x0600...0x06FF).contains(Int($0.value)) } }
            return try save(found.joined(separator: " "), suffix: "عربي", message: "استخرجنا الكلمات العربية.")
        case "extractEnglish":
            let found = words(text).filter { $0.unicodeScalars.allSatisfy { $0.value < 128 } && $0.contains { $0.isLetter } }
            return try save(found.joined(separator: " "), suffix: "إنجليزي", message: "استخرجنا الكلمات الإنجليزية.")
        case "sumNumbers", "avgNumbers", "maxNumber", "minNumber":
            let nums = regexMatches(#"-?\d+(?:\.\d+)?"#, in: text).compactMap { Double($0) }
            if nums.isEmpty { throw FWError.msg("لا توجد أرقام في النص") }
            let value: Double
            switch mode {
            case "sumNumbers": value = nums.reduce(0, +)
            case "avgNumbers": value = nums.reduce(0, +) / Double(nums.count)
            case "maxNumber": value = nums.max() ?? 0
            default: value = nums.min() ?? 0
            }
            return ToolResult(message: "هذه النتيجة من \(nums.count) رقمًا.", text: Fmt.num(value))
        case "palindrome":
            let cleaned = text.lowercased().filter { $0.isLetter || $0.isNumber }
            let yes = cleaned == String(cleaned.reversed()) && !cleaned.isEmpty
            return ToolResult(message: yes ? "النص متناظر." : "النص غير متناظر.",
                              text: yes ? "يقرأ من الجهتين بالطريقة نفسها." : "لا يقرأ من الجهتين بالطريقة نفسها.")
        case "jsonPretty", "jsonMinify", "jsonValidate":
            guard let data = text.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) else {
                throw FWError.msg("البيانات غير صالحة، تحقق من الأقواس والفواصل")
            }
            if mode == "jsonValidate" {
                return ToolResult(message: "البيانات صالحة.", text: "البنية سليمة.")
            }
            let options: JSONSerialization.WritingOptions = mode == "jsonMinify"
                ? [] : [.prettyPrinted, .sortedKeys]
            let out = try JSONSerialization.data(withJSONObject: object, options: options)
            return try save(String(data: out, encoding: .utf8) ?? "", suffix: "منسق",
                            message: "نسّقنا البيانات.")
        case "csvToJson":
            let rows = lines(text).filter { !$0.isEmpty }
                .map { $0.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            guard let headers = rows.first else { throw FWError.msg("الصق جدولًا أولًا") }
            var objects: [[String: String]] = []
            for row in rows.dropFirst() {
                var object: [String: String] = [:]
                for (col, header) in headers.enumerated() where col < row.count { object[header] = row[col] }
                objects.append(object)
            }
            let data = try JSONSerialization.data(withJSONObject: objects, options: [.prettyPrinted, .sortedKeys])
            return try save(String(data: data, encoding: .utf8) ?? "", suffix: "بيانات",
                            message: "حوّلنا الجدول إلى بيانات منظمة.")
        case "jsonToCsv":
            guard let data = text.data(using: .utf8),
                  let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
                  let first = array.first else {
                throw FWError.msg("الصق قائمة كائنات بيانات منظمة")
            }
            let headers = first.keys.sorted()
            var rows = [headers.joined(separator: ",")]
            for object in array {
                rows.append(headers.map { "\(object[$0] ?? "")" }.joined(separator: ","))
            }
            return try save(rows.joined(separator: "\n"), suffix: "جدول", message: "حوّلنا البيانات إلى جدول.")
        case "csvAlign":
            let rows = lines(text).filter { !$0.isEmpty }
                .map { $0.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            if rows.isEmpty { throw FWError.msg("الصق جدولًا أولًا") }
            let widths = (0..<(rows.map { $0.count }.max() ?? 0)).map { col in
                rows.map { col < $0.count ? $0[col].count : 0 }.max() ?? 0
            }
            let rendered = rows.map { row in
                row.enumerated().map { col, cell in
                    cell.padding(toLength: max(widths[col], cell.count), withPad: " ", startingAt: 0)
                }.joined(separator: " | ")
            }.joined(separator: "\n")
            return ToolResult(message: "هذا جدولك مرتبًا.", text: rendered)
        case "textToHtml":
            let paragraphs = text.components(separatedBy: "\n\n")
                .map { "<p>\(xmlEscape($0).replacingOccurrences(of: "\n", with: "<br>"))</p>" }
                .joined(separator: "\n")
            return try save("<!DOCTYPE html>\n<html lang=\"ar\" dir=\"rtl\">\n<body>\n\(paragraphs)\n</body>\n</html>",
                            suffix: "صفحة", message: "حوّلنا النص إلى صفحة ويب.")
        case "htmlToText":
            var cleaned = text
            cleaned = cleaned.replacingOccurrences(of: "<br>", with: "\n")
            cleaned = cleaned.replacingOccurrences(of: "</p>", with: "\n\n")
            cleaned = regexReplace(#"<[^>]+>"#, in: cleaned, with: "")
            cleaned = stripTags(cleaned)
            return try save(cleaned, suffix: "نص", message: "استخرجنا نص الصفحة.")
        case "mdToHtml":
            var htmlLines: [String] = []
            for line in lines(text) {
                if line.hasPrefix("### ") { htmlLines.append("<h3>\(xmlEscape(String(line.dropFirst(4))))</h3>") }
                else if line.hasPrefix("## ") { htmlLines.append("<h2>\(xmlEscape(String(line.dropFirst(3))))</h2>") }
                else if line.hasPrefix("# ") { htmlLines.append("<h1>\(xmlEscape(String(line.dropFirst(2))))</h1>") }
                else if line.hasPrefix("- ") { htmlLines.append("<li>\(xmlEscape(String(line.dropFirst(2))))</li>") }
                else if line.isEmpty { htmlLines.append("") }
                else { htmlLines.append("<p>\(xmlEscape(line))</p>") }
            }
            return try save(htmlLines.joined(separator: "\n"), suffix: "صفحة",
                            message: "حوّلنا النص المزخرف إلى صفحة ويب.")
        case "htmlToMd":
            var cleaned = text
            cleaned = regexReplace(#"<h1[^>]*>(.*?)</h1>"#, in: cleaned, with: "# $1")
            cleaned = regexReplace(#"<h2[^>]*>(.*?)</h2>"#, in: cleaned, with: "## $1")
            cleaned = regexReplace(#"<h3[^>]*>(.*?)</h3>"#, in: cleaned, with: "### $1")
            cleaned = regexReplace(#"<li[^>]*>(.*?)</li>"#, in: cleaned, with: "- $1")
            cleaned = regexReplace(#"<[^>]+>"#, in: cleaned, with: "")
            return try save(stripTags(cleaned), suffix: "مزخرف", message: "حوّلنا الصفحة إلى نص مزخرف.")
        case "xmlToJson":
            let pairs = regexGroups(#"<(\w+)>([^<]+)</\1>"#, in: text, group: 1)
            let values = regexGroups(#"<(\w+)>([^<]+)</\1>"#, in: text, group: 2)
            var object: [String: String] = [:]
            for (key, value) in zip(pairs, values) { object[key] = value }
            if object.isEmpty { throw FWError.msg("لم نجد عناصر بسيطة في البيانات الوصفية") }
            let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
            return try save(String(data: data, encoding: .utf8) ?? "", suffix: "بيانات",
                            message: "حوّلنا العناصر البسيطة إلى بيانات منظمة.")
        case "jsonToXml":
            guard let data = text.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw FWError.msg("الصق كائن بيانات منظمة")
            }
            let body = object.keys.sorted().map { key in
                "  <\(key)>\(xmlEscape("\(object[key] ?? "")"))</\(key)>"
            }.joined(separator: "\n")
            return try save("<root>\n\(body)\n</root>", suffix: "وصفي",
                            message: "حوّلنا البيانات إلى صيغة وصفية.")
        case "slug":
            let slug = words(text.lowercased()).map {
                $0.filter { $0.isLetter || $0.isNumber }
            }.filter { !$0.isEmpty }.joined(separator: "-")
            return ToolResult(message: "هذا الرابط الصديق للبحث.", text: slug)
        case "removeStopAr":
            return try save(words(text).filter { !stopAr.contains($0) }.joined(separator: " "),
                            suffix: "مصفى", message: "حذفنا كلمات الوقف العربية.")
        case "removeStopEn":
            return try save(words(text).filter { !stopEn.contains($0.lowercased()) }.joined(separator: " "),
                            suffix: "مصفى", message: "حذفنا كلمات الوقف الإنجليزية.")
        case "keywords":
            let top = keywordScores(text).prefix(20).map { "\($0.0) (\($0.1))" }
            return ToolResult(message: "هذه الكلمات المفتاحية.", text: top.joined(separator: "\n"))
        case "detectLang":
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(text)
            let lang = recognizer.dominantLanguage?.rawValue ?? "غير معروفة"
            return ToolResult(message: "هذه لغة النص الغالبة.", text: "رمز اللغة: \(lang)")
        case "langRatio":
            let arabic = text.unicodeScalars.filter { (0x0600...0x06FF).contains(Int($0.value)) }.count
            let latin = text.unicodeScalars.filter { $0.value < 128 && CharacterSet.letters.contains($0) }.count
            let total = max(1, arabic + latin)
            return ToolResult(message: "هذه نسبة اللغتين.",
                              text: "العربية: \(arabic * 100 / total) بالمئة\nالإنجليزية: \(latin * 100 / total) بالمئة")
        case "sentiment":
            let result = AIEngine.sentiment(text)
            return ToolResult(message: "هذا تحليل المشاعر المعجمي.", text: result)
        case "readability":
            let ws = words(text).count
            let ss = max(1, sentences(text).count)
            let avgSentence = Double(ws) / Double(ss)
            let level = avgSentence < 12 ? "سهل" : avgSentence < 20 ? "متوسط" : "صعب يحتاج تبسيطًا"
            return ToolResult(message: "هذا مستوى القراءة.",
                              text: "متوسط كلمات الجملة: \(Fmt.num(avgSentence))\nالمستوى: \(level)")
        case "punctSpacing":
            let issues = regexMatches(#"\s+[،.؟!؛:]"#, in: text).count
            var fixed = text
            for mark in ["،", ".", "؟", "!", "؛", ":"] {
                fixed = fixed.replacingOccurrences(of: " \(mark)", with: mark)
            }
            return try save(fixed, suffix: "مصحح",
                            message: "وجدنا \(issues) مسافة زائدة قبل علامة ترقيم وأصلحناها.")
        case "letterFreq":
            var counts: [Character: Int] = [:]
            for ch in text.lowercased() where ch.isLetter { counts[ch, default: 0] += 1 }
            let top = counts.sorted { $0.value > $1.value }.prefix(30)
                .map { "\($0.key): \($0.value)" }
            return ToolResult(message: "هذا تكرار الحروف.", text: top.joined(separator: "\n"))
        case "wrap":
            var outLines: [String] = []
            for paragraph in lines(text) {
                var current = ""
                for word in words(paragraph) {
                    if current.count + word.count + 1 > n && !current.isEmpty {
                        outLines.append(current)
                        current = word
                    } else {
                        current = current.isEmpty ? word : current + " " + word
                    }
                }
                outLines.append(current)
            }
            return try save(outLines.joined(separator: "\n"), suffix: "ملفوف",
                            message: "لففنا النص عند \(n) حرفًا.")
        case "truncate":
            let out = text.count <= n ? text : String(text.prefix(n)) + "…"
            return ToolResult(message: "هذا النص المختصر.", text: out)
        case "firstWords":
            return ToolResult(message: "هذه أول الكلمات.", text: words(text).prefix(n).joined(separator: " "))
        case "lastWords":
            return ToolResult(message: "هذه آخر الكلمات.", text: words(text).suffix(n).joined(separator: " "))
        case "repeatLines":
            let out = lines(text).flatMap { Array(repeating: $0, count: max(1, n)) }
            return try save(out.joined(separator: "\n"), suffix: "مكرر", message: "كررنا الأسطر.")
        case "wordChunks":
            let ws = words(text)
            var chunks: [String] = []
            var index = 0
            while index < ws.count {
                chunks.append(ws[index..<min(index + max(1, n), ws.count)].joined(separator: " "))
                index += max(1, n)
            }
            return try save(chunks.joined(separator: "\n"), suffix: "مجموعات", message: "قسّمنا النص مجموعات.")
        default:
            throw FWError.msg("عملية نصية غير معروفة")
        }
    }

    static func regexReplace(_ pattern: String, in text: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern,
                                                options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return text
        }
        return re.stringByReplacingMatches(in: text,
                                           range: NSRange(text.startIndex..., in: text),
                                           withTemplate: template)
    }

    // MARK: أنماط التسمية

    static func splitIdentifier(_ text: String, from: String) -> [String] {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch from {
        case "snake", "constant":
            return value.split(separator: "_").map { $0.lowercased() }
        case "kebab":
            return value.split(separator: "-").map { $0.lowercased() }
        case "dot":
            return value.split(separator: ".").map { $0.lowercased() }
        case "camel", "pascal":
            var parts: [String] = []
            var current = ""
            for ch in value {
                if ch.isUppercase && !current.isEmpty {
                    parts.append(current.lowercased())
                    current = String(ch)
                } else if ch.isLetter || ch.isNumber {
                    current.append(ch)
                } else if !current.isEmpty {
                    parts.append(current.lowercased())
                    current = ""
                }
            }
            if !current.isEmpty { parts.append(current.lowercased()) }
            return parts
        default:
            return words(value).map { $0.lowercased().filter { $0.isLetter || $0.isNumber } }
                .filter { !$0.isEmpty }
        }
    }

    static func runNaming(preset: [String: String], text: String) throws -> ToolResult {
        let parts = splitIdentifier(text, from: preset["from"] ?? "title")
        if parts.isEmpty { throw FWError.msg("اكتب معرفًا أو عبارة أولًا") }
        let to = preset["to"] ?? "camel"
        let result: String
        switch to {
        case "camel":
            result = parts.enumerated().map { $0.offset == 0 ? $0.element : $0.element.capitalized }.joined()
        case "pascal":
            result = parts.map { $0.capitalized }.joined()
        case "snake":
            result = parts.joined(separator: "_")
        case "kebab":
            result = parts.joined(separator: "-")
        case "constant":
            result = parts.map { $0.uppercased() }.joined(separator: "_")
        case "title":
            result = parts.map { $0.capitalized }.joined(separator: " ")
        case "dot":
            result = parts.joined(separator: ".")
        default:
            result = parts.joined()
        }
        return ToolResult(message: "هذا الاسم بالنمط الجديد.", text: result)
    }

    // MARK: الترميز

    static func runEncode(preset: [String: String], text: String) throws -> ToolResult {
        let mode = preset["mode"] ?? ""
        if text.isEmpty { throw FWError.msg("اكتب النص أولًا") }
        let bytes = [UInt8](text.utf8)
        switch mode {
        case "b64e":
            return try save(Data(bytes).base64EncodedString(), suffix: "مرمز", message: "رمّزنا النص.")
        case "b64d":
            let cleaned = text.filter { !$0.isWhitespace }
            guard let data = Data(base64Encoded: cleaned),
                  let decoded = String(data: data, encoding: .utf8) else {
                throw FWError.msg("النص ليس ترميزًا صالحًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "فككنا الترميز.")
        case "b64ue":
            let encoded = Data(bytes).base64EncodedString()
                .replacingOccurrences(of: "+", with: "-")
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
            return try save(encoded, suffix: "مرمز", message: "رمّزنا النص للروابط.")
        case "b64ud":
            var cleaned = text.filter { !$0.isWhitespace }
                .replacingOccurrences(of: "-", with: "+")
                .replacingOccurrences(of: "_", with: "/")
            while cleaned.count % 4 != 0 { cleaned += "=" }
            guard let data = Data(base64Encoded: cleaned),
                  let decoded = String(data: data, encoding: .utf8) else {
                throw FWError.msg("النص ليس ترميزًا صالحًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "فككنا الترميز.")
        case "hexe":
            return try save(bytes.map { String(format: "%02x", $0) }.joined(separator: " "),
                            suffix: "ست-عشري", message: "حوّلنا النص إلى ست عشري.")
        case "hexd":
            let cleaned = text.filter { !$0.isWhitespace }
            guard cleaned.count % 2 == 0 else { throw FWError.msg("النص الست عشري ناقص خانة") }
            var out: [UInt8] = []
            var index = cleaned.startIndex
            while index < cleaned.endIndex {
                let next = cleaned.index(index, offsetBy: 2)
                guard let byte = UInt8(cleaned[index..<next], radix: 16) else {
                    throw FWError.msg("في النص رموز ليست ست عشرية")
                }
                out.append(byte)
                index = next
            }
            guard let decoded = String(data: Data(out), encoding: .utf8) else {
                throw FWError.msg("الناتج ليس نصًا مقروءًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "حوّلنا من ست عشري إلى نص.")
        case "bine":
            return try save(bytes.map { let bits = String($0, radix: 2); return String(repeating: "0", count: max(0, 8 - bits.count)) + bits }
                .joined(separator: " "), suffix: "ثنائي", message: "حوّلنا النص إلى ثنائي.")
        case "bind":
            let parts = text.split { $0.isWhitespace }
            var out: [UInt8] = []
            for part in parts {
                guard let byte = UInt8(part, radix: 2) else { throw FWError.msg("جزء ثنائي غير صالح") }
                out.append(byte)
            }
            guard let decoded = String(data: Data(out), encoding: .utf8) else {
                throw FWError.msg("الناتج ليس نصًا مقروءًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "حوّلنا من ثنائي إلى نص.")
        case "octe":
            return try save(bytes.map { String($0, radix: 8) }.joined(separator: " "),
                            suffix: "ثماني", message: "حوّلنا النص إلى ثماني.")
        case "octd":
            var out: [UInt8] = []
            for part in text.split { $0.isWhitespace } {
                guard let byte = UInt8(part, radix: 8) else { throw FWError.msg("جزء ثماني غير صالح") }
                out.append(byte)
            }
            guard let decoded = String(data: Data(out), encoding: .utf8) else {
                throw FWError.msg("الناتج ليس نصًا مقروءًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "حوّلنا من ثماني إلى نص.")
        case "dece":
            return try save(bytes.map { String($0) }.joined(separator: " "),
                            suffix: "عشري", message: "حوّلنا النص إلى بايتات عشرية.")
        case "decd":
            var out: [UInt8] = []
            for part in text.split { $0.isWhitespace || $0 == "," } {
                guard let byte = UInt8(part) else { throw FWError.msg("رقم بايت غير صالح") }
                out.append(byte)
            }
            guard let decoded = String(data: Data(out), encoding: .utf8) else {
                throw FWError.msg("الناتج ليس نصًا مقروءًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "حوّلنا من بايتات عشرية إلى نص.")
        case "urle":
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
            return ToolResult(message: "رمّزنا الرابط.",
                              text: text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text)
        case "urld":
            guard let decoded = text.removingPercentEncoding else {
                throw FWError.msg("الرابط المرمّز غير صالح")
            }
            return ToolResult(message: "فككنا ترميز الرابط.", text: decoded)
        case "htmle":
            return try save(xmlEscape(text), suffix: "مرمز", message: "رمّزنا كيانات الويب.")
        case "htmld":
            return try save(stripTags(text), suffix: "مفكوك", message: "فككنا كيانات الويب.")
        case "jsone":
            let data = try JSONSerialization.data(withJSONObject: [text])
            let wrapped = String(data: data, encoding: .utf8) ?? ""
            return ToolResult(message: "رمّزنا النص للبيانات المنظمة.",
                              text: String(wrapped.dropFirst().dropLast()))
        case "jsond":
            let wrapped = "[\(text)]"
            guard let data = wrapped.data(using: .utf8),
                  let array = try? JSONSerialization.jsonObject(with: data) as? [String],
                  let first = array.first else {
                throw FWError.msg("النص المرمّز غير صالح")
            }
            return ToolResult(message: "فككنا الترميز.", text: first)
        case "morsee":
            return try save(morseEncode(text), suffix: "مورس", message: "حوّلنا النص إلى مورس.")
        case "morsed":
            return try save(try morseDecode(text), suffix: "مفكوك", message: "فككنا مورس.")
        case "atbash":
            let out = String(text.map { ch -> Character in
                guard let scalar = ch.unicodeScalars.first, ch.isLetter, scalar.value < 128 else { return ch }
                let base: UInt32 = ch.isUppercase ? 65 : 97
                let mapped = base + 25 - (scalar.value - base)
                return Character(UnicodeScalar(mapped)!)
            })
            return try save(out, suffix: "معكوس-الأبجدية", message: "عكسنا الأبجدية اللاتينية.")
        case "rot13", "caesar":
            let shift = mode == "rot13" ? 13 : MegaEngine.presetInt(preset, "shift")
            let out = String(text.map { ch -> Character in
                guard let scalar = ch.unicodeScalars.first, ch.isLetter, scalar.value < 128 else { return ch }
                let base: Int = ch.isUppercase ? 65 : 97
                let mapped = base + ((Int(scalar.value) - base + shift) % 26 + 26) % 26
                return Character(UnicodeScalar(UInt32(mapped))!)
            })
            return try save(out, suffix: "قيصر", message: "طبّقنا إزاحة قيصر.")
        case "codepoints":
            let out = text.unicodeScalars.map { "U+\(String($0.value, radix: 16, uppercase: true))" }
                .joined(separator: " ")
            return ToolResult(message: "هذه نقاط الترميز.", text: out)
        case "utf8bytes":
            return ToolResult(message: "هذه بايتات النص.",
                              text: bytes.map { String($0) }.joined(separator: " "))
        case "qpe":
            var out = ""
            for byte in bytes {
                if (33...126).contains(byte) && byte != 61 {
                    out.append(Character(UnicodeScalar(byte)))
                } else {
                    out += String(format: "=%02X", byte)
                }
            }
            return try save(out, suffix: "مرمز", message: "رمّزنا للبريد.")
        case "qpd":
            var out: [UInt8] = []
            var index = text.startIndex
            while index < text.endIndex {
                if text[index] == "=" {
                    let start = text.index(after: index)
                    guard let end = text.index(start, offsetBy: 2, limitedBy: text.endIndex),
                          let byte = UInt8(text[start..<end], radix: 16) else {
                        throw FWError.msg("ترميز بريد غير صالح")
                    }
                    out.append(byte)
                    index = end
                } else {
                    out.append(contentsOf: [UInt8](String(text[index]).utf8))
                    index = text.index(after: index)
                }
            }
            guard let decoded = String(data: Data(out), encoding: .utf8) else {
                throw FWError.msg("الناتج ليس نصًا مقروءًا")
            }
            return try save(decoded, suffix: "مفكوك", message: "فككنا ترميز البريد.")
        case "csve":
            let escaped = text.replacingOccurrences(of: "\"", with: "\"\"")
            return ToolResult(message: "رمّزنا لجدول بفواصل.", text: "\"\(escaped)\"")
        case "csvd":
            var value = text.trimmingCharacters(in: .whitespaces)
            if value.hasPrefix("\"") && value.hasSuffix("\"") && value.count >= 2 {
                value = String(value.dropFirst().dropLast())
            }
            return ToolResult(message: "فككنا ترميز الجدول.",
                              text: value.replacingOccurrences(of: "\"\"", with: "\""))
        default:
            throw FWError.msg("ترميز غير معروف")
        }
    }

    static let morseMap: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.", "G": "--.",
        "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..", "M": "--", "N": "-.",
        "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.", "S": "...", "T": "-", "U": "..-",
        "V": "...-", "W": ".--", "X": "-..-", "Y": "-.--", "Z": "--..",
        "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....",
        "6": "-....", "7": "--...", "8": "---..", "9": "----.",
    ]

    static func morseEncode(_ text: String) -> String {
        words(text.uppercased()).map { word in
            word.compactMap { morseMap[$0] }.joined(separator: " ")
        }.joined(separator: " / ")
    }

    static func morseDecode(_ text: String) throws -> String {
        let reverse = Dictionary(uniqueKeysWithValues: morseMap.map { ($0.value, $0.key) })
        var outWords: [String] = []
        for word in text.components(separatedBy: "/") {
            var decoded = ""
            for code in word.split(separator: " ") {
                guard let ch = reverse[String(code)] else {
                    throw FWError.msg("رمز مورس غير معروف: \(code)")
                }
                decoded.append(ch)
            }
            if !decoded.isEmpty { outWords.append(decoded) }
        }
        return outWords.joined(separator: " ")
    }

    // MARK: البصمات

    static func hashData(_ data: Data, algo: String) -> Data {
        switch algo {
        case "md5": return Data(Insecure.MD5.hash(data: data))
        case "sha1": return Data(Insecure.SHA1.hash(data: data))
        case "sha384": return Data(SHA384.hash(data: data))
        case "sha512": return Data(SHA512.hash(data: data))
        case "crc32":
            var value = CRC32.compute(data).bigEndian
            return Data(bytes: &value, count: 4)
        case "adler32":
            var a: UInt32 = 1, b: UInt32 = 0
            for byte in data {
                a = (a + UInt32(byte)) % 65521
                b = (b + a) % 65521
            }
            var value = ((b << 16) | a).bigEndian
            return Data(bytes: &value, count: 4)
        case "fnv32":
            var hash: UInt32 = 2166136261
            for byte in data { hash = (hash ^ UInt32(byte)) &* 16777619 }
            var value = hash.bigEndian
            return Data(bytes: &value, count: 4)
        case "fnv64":
            var hash: UInt64 = 14695981039346656037
            for byte in data { hash = (hash ^ UInt64(byte)) &* 1099511628211 }
            var value = hash.bigEndian
            return Data(bytes: &value, count: 8)
        case "djb2":
            var hash: UInt64 = 5381
            for byte in data { hash = hash &* 33 &+ UInt64(byte) }
            var value = hash.bigEndian
            return Data(bytes: &value, count: 8)
        default:
            return Data(SHA256.hash(data: data))
        }
    }

    static func formatHash(_ data: Data, format: String) -> String {
        switch format {
        case "HEX":
            return data.map { String(format: "%02X", $0) }.joined()
        case "b64":
            return data.base64EncodedString()
        case "grouped":
            let hex = data.map { String(format: "%02x", $0) }.joined()
            var groups: [String] = []
            var index = hex.startIndex
            while index < hex.endIndex {
                let end = hex.index(index, offsetBy: 8, limitedBy: hex.endIndex) ?? hex.endIndex
                groups.append(String(hex[index..<end]))
                index = end
            }
            return groups.joined(separator: "-")
        default:
            return data.map { String(format: "%02x", $0) }.joined()
        }
    }

    static func runHash(preset: [String: String], params: [String: String], text: String) throws -> ToolResult {
        let algo = preset["algo"] ?? "sha256"
        let format = preset["format"] ?? "hex"
        let digest: Data
        if preset["hmac"] == "1" {
            let key = MegaEngine.str(params, "key")
            if key.isEmpty { throw FWError.msg("أدخل مفتاح التوقيع أولًا") }
            let symmetric = SymmetricKey(data: Data(key.utf8))
            switch algo {
            case "md5":
                digest = Data(HMAC<Insecure.MD5>.authenticationCode(for: Data(text.utf8), using: symmetric))
            case "sha1":
                digest = Data(HMAC<Insecure.SHA1>.authenticationCode(for: Data(text.utf8), using: symmetric))
            case "sha384":
                digest = Data(HMAC<SHA384>.authenticationCode(for: Data(text.utf8), using: symmetric))
            case "sha512":
                digest = Data(HMAC<SHA512>.authenticationCode(for: Data(text.utf8), using: symmetric))
            default:
                digest = Data(HMAC<SHA256>.authenticationCode(for: Data(text.utf8), using: symmetric))
            }
        } else {
            digest = hashData(Data(text.utf8), algo: algo)
        }
        return ToolResult(message: "هذه بصمة نصك.", text: formatHash(digest, format: format))
    }

    // MARK: الفاحصات

    static func runValidate(preset: [String: String], text: String) throws -> ToolResult {
        let mode = preset["mode"] ?? ""
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { throw FWError.msg("اكتب القيمة المراد فحصها أولًا") }
        let (valid, detail) = validate(mode: mode, value: value)
        return ToolResult(message: valid ? "القيمة صالحة." : "القيمة غير صالحة.",
                          text: detail)
    }

    static func validate(mode: String, value: String) -> (Bool, String) {
        switch mode {
        case "email":
            let ok = value.range(of: #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#,
                                 options: .regularExpression) != nil
            return (ok, ok ? "بريد إلكتروني بصيغة صحيحة." : "تحقق من وجود علامة البريد ونطاق صحيح.")
        case "url":
            let ok = URL(string: value)?.scheme?.hasPrefix("http") == true
            return (ok, ok ? "رابط بصيغة صحيحة." : "اكتب رابطًا يبدأ ببروتوكول الويب.")
        case "ipv4":
            let parts = value.split(separator: ".")
            let ok = parts.count == 4 && parts.allSatisfy { Int($0).map { (0...255).contains($0) } == true }
            return (ok, ok ? "عنوان شبكة رابع صحيح." : "يلزم أربع خانات بين صفر ومئتين وخمسة وخمسين.")
        case "ipv6":
            let ok = value.contains(":") && value.split(separator: ":").allSatisfy {
                $0.isEmpty || UInt16($0, radix: 16) != nil
            }
            return (ok, ok ? "عنوان شبكة سادس بصيغة مقبولة." : "تحقق من خانات العنوان الست عشرية.")
        case "iban":
            let cleaned = value.replacingOccurrences(of: " ", with: "").uppercased()
            guard cleaned.count >= 15, cleaned.count <= 34 else {
                return (false, "طول رقم الحساب الدولي غير صحيح.")
            }
            let rearranged = String(cleaned.dropFirst(4)) + String(cleaned.prefix(4))
            var remainder = 0
            for ch in rearranged {
                if ch.isNumber {
                    remainder = (remainder * 10 + Int(String(ch))!) % 97
                } else if let scalar = ch.unicodeScalars.first {
                    let number = Int(scalar.value) - 55
                    remainder = (remainder * 10 + number / 10) % 97
                    remainder = (remainder * 10 + number % 10) % 97
                }
            }
            let ok = remainder == 1
            return (ok, ok ? "رقم حساب دولي صحيح بفحص الباقي." : "فحص الباقي فشل، تحقق من الرقم.")
        case "luhn", "ean":
            let digits = value.filter { $0.isNumber }.compactMap { Int(String($0)) }
            guard digits.count >= 8 else { return (false, "الرقم قصير جدًا.") }
            var sum = 0
            for (index, digit) in digits.reversed().enumerated() {
                var d = digit
                if index % 2 == 1 {
                    d *= 2
                    if d > 9 { d -= 9 }
                }
                sum += d
            }
            let ok = sum % 10 == 0
            return (ok, ok ? "الرقم يجتاز فحص لون." : "الرقم لا يجتاز فحص لون.")
        case "isbn":
            let cleaned = value.filter { $0.isNumber || $0 == "X" || $0 == "x" }
            if cleaned.count == 13 {
                var sum = 0
                for (index, ch) in cleaned.enumerated() {
                    sum += (Int(String(ch)) ?? 0) * (index % 2 == 0 ? 1 : 3)
                }
                return (sum % 10 == 0, sum % 10 == 0 ? "رقم كتاب دولي صحيح." : "رقم التحقق غير صحيح.")
            }
            if cleaned.count == 10 {
                var sum = 0
                for (index, ch) in cleaned.enumerated() {
                    let digit = ch == "X" || ch == "x" ? 10 : Int(String(ch)) ?? 0
                    sum += digit * (10 - index)
                }
                return (sum % 11 == 0, sum % 11 == 0 ? "رقم كتاب دولي صحيح." : "رقم التحقق غير صحيح.")
            }
            return (false, "يلزم عشر خانات أو ثلاث عشرة خانة.")
        case "issn":
            let cleaned = value.filter { $0.isNumber || $0 == "X" || $0 == "x" }
            guard cleaned.count == 8 else { return (false, "يلزم ثماني خانات.") }
            var sum = 0
            for (index, ch) in cleaned.enumerated() {
                let digit = ch == "X" || ch == "x" ? 10 : Int(String(ch)) ?? 0
                sum += digit * (8 - index)
            }
            return (sum % 11 == 0, sum % 11 == 0 ? "رقم دورية دولي صحيح." : "رقم التحقق غير صحيح.")
        case "saudiMobile":
            let cleaned = value.filter { $0.isNumber || $0 == "+" }
            let ok = cleaned.range(of: #"^(\+966|966|0)?5\d{8}$"#, options: .regularExpression) != nil
            return (ok, ok ? "رقم جوال سعودي بصيغة صحيحة." : "يلزم رقم يبدأ بخمسة بعد رمز الدولة أو الصفر.")
        case "hexcolor":
            let ok = GenTools.parseHexColor(value) != nil
            return (ok, ok ? "رمز لون صحيح." : "اكتب رمزًا مثل #0E7A6E")
        case "uuid":
            let ok = UUID(uuidString: value) != nil
            return (ok, ok ? "معرف فريد بصيغة صحيحة." : "تحقق من شرطات المعرف وخاناته.")
        case "date":
            let ok = GenTools.parseDate(value) != nil
            return (ok, ok ? "تاريخ صحيح." : "اكتب التاريخ بالصيغة: سنة-شهر-يوم")
        case "coords":
            let parts = value.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            let ok = parts.count == 2 && abs(parts[0]) <= 90 && abs(parts[1]) <= 180
            return (ok, ok ? "إحداثيات ضمن النطاق الصحيح." : "اكتب خط العرض ثم خط الطول مفصولين بفاصلة.")
        case "mac":
            let ok = value.range(of: #"^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$"#,
                                 options: .regularExpression) != nil
            return (ok, ok ? "عنوان جهاز شبكي صحيح." : "يلزم ست خانات ست عشرية مفصولة بنقطتين.")
        case "semver":
            let ok = value.range(of: #"^\d+\.\d+\.\d+([-.+][0-9A-Za-z.-]+)?$"#,
                                 options: .regularExpression) != nil
            return (ok, ok ? "إصدار برمجي بصيغة صحيحة." : "اكتب الإصدار بثلاثة أرقام مفصولة بنقاط.")
        case "passwordStrength":
            var score = 0
            if value.count >= 8 { score += 1 }
            if value.count >= 14 { score += 1 }
            if value.contains(where: { $0.isUppercase }) { score += 1 }
            if value.contains(where: { $0.isLowercase }) { score += 1 }
            if value.contains(where: { $0.isNumber }) { score += 1 }
            if value.contains(where: { !$0.isLetter && !$0.isNumber }) { score += 1 }
            let label = score <= 2 ? "ضعيفة" : score <= 4 ? "متوسطة" : "قوية"
            return (score >= 4, "القوة: \(label) بنتيجة \(score) من ستة.\nالطول: \(value.count) خانة")
        case "json":
            let ok = (try? JSONSerialization.jsonObject(with: Data(value.utf8))) != nil
            return (ok, ok ? "بيانات منظمة صالحة." : "تحقق من الأقواس والفواصل وعلامات الاقتباس.")
        case "xml":
            let parser = XMLParser(data: Data(value.utf8))
            let ok = parser.parse()
            return (ok, ok ? "بيانات وصفية صالحة البنية." : "البنية غير سليمة، تحقق من إغلاق العناصر.")
        case "csv":
            let rows = lines(value).filter { !$0.isEmpty }
            let counts = Set(rows.map { $0.components(separatedBy: ",").count })
            let ok = !rows.isEmpty && counts.count == 1
            return (ok, ok ? "جدول منتظم الأعمدة." : "عدد الأعمدة يختلف بين الأسطر.")
        case "phone":
            let cleaned = value.filter { $0.isNumber || $0 == "+" }
            let ok = cleaned.range(of: #"^\+?\d{7,15}$"#, options: .regularExpression) != nil
            return (ok, ok ? "رقم هاتف دولي بصيغة مقبولة." : "يلزم من سبع إلى خمس عشرة خانة.")
        case "saudiPostal":
            let ok = value.range(of: #"^\d{5}$"#, options: .regularExpression) != nil
            return (ok, ok ? "رمز بريدي سعودي بصيغة صحيحة." : "يلزم خمس خانات رقمية.")
        case "saudiCR", "saudiID", "saudiIqama":
            let digits = value.filter { $0.isNumber }
            guard digits.count == 10 else { return (false, "يلزم عشر خانات رقمية.") }
            let first = digits.first
            let ok: Bool
            switch mode {
            case "saudiID": ok = first == "1"
            case "saudiIqama": ok = first == "2"
            default: ok = first == "7" || first == "1"
            }
            return (ok, ok ? "الصيغة مطابقة للبداية المتوقعة." : "الخانة الأولى غير مطابقة للصيغة المتوقعة.")
        case "domain":
            let ok = value.range(of: #"^(?=.{1,253}$)([A-Za-z0-9-]+\.)+[A-Za-z]{2,}$"#,
                                 options: .regularExpression) != nil
            return (ok, ok ? "اسم نطاق بصيغة صحيحة." : "تحقق من أجزاء النطاق وامتداده.")
        case "time":
            let ok = value.range(of: #"^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$"#,
                                 options: .regularExpression) != nil
            return (ok, ok ? "وقت صحيح." : "اكتب الوقت بالصيغة: ساعة:دقيقة")
        case "percent":
            let number = Double(value.replacingOccurrences(of: "%", with: ""))
            let ok = number.map { (0...100).contains($0) } ?? false
            return (ok, ok ? "نسبة ضمن النطاق." : "اكتب نسبة بين صفر ومئة.")
        default:
            return (false, "فاحص غير معروف.")
        }
    }

    // MARK: المولدات

    static func runGenerate(preset: [String: String]) throws -> ToolResult {
        let mode = preset["mode"] ?? ""
        switch mode {
        case "password":
            let length = MegaEngine.presetInt(preset, "length", 16)
            let charset = preset["charset"] ?? "all"
            var pool = ""
            switch charset {
            case "alnum": pool = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789"
            case "letters": pool = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ"
            case "lowerDigits": pool = "abcdefghjkmnpqrstuvwxyz23456789"
            case "digits": pool = "0123456789"
            case "upperDigits": pool = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
            default: pool = "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789!@#$%^&*()-_=+"
            }
            let chars = Array(pool)
            var rng = SystemRandomNumberGenerator()
            let list = (0..<5).map { _ in
                String((0..<length).map { _ in chars[Int(rng.next() % UInt64(chars.count))] })
            }
            return ToolResult(message: "هذه كلمات مرور قوية، انسخ ما يعجبك.",
                              text: list.joined(separator: "\n"))
        case "pin":
            let length = MegaEngine.presetInt(preset, "length", 6)
            var rng = SystemRandomNumberGenerator()
            let list = (0..<10).map { _ in
                String((0..<length).map { _ in Character(String(rng.next() % 10)) })
            }
            return ToolResult(message: "هذه أرقام سرية عشوائية.", text: list.joined(separator: "\n"))
        case "passphrase":
            let count = MegaEngine.presetInt(preset, "length", 5)
            let arabic = ["نهر", "جبل", "قمر", "شمس", "بحر", "رمل", "نخلة", "سحاب", "برق", "ورد",
                          "ليل", "فجر", "ريح", "مطر", "نجم", "صقر", "غيم", "ظل", "نور", "باب"]
            let english = ["river", "mountain", "moon", "sun", "sea", "sand", "palm", "cloud",
                           "lightning", "rose", "night", "dawn", "wind", "rain", "star", "falcon"]
            var rng = SystemRandomNumberGenerator()
            let list = (0..<5).map { _ -> String in
                let useArabic = rng.next() % 2 == 0
                let pool = useArabic ? arabic : english
                let words = (0..<count).map { _ in pool[Int(rng.next() % UInt64(pool.count))] }
                return words.joined(separator: "-") + "-\(rng.next() % 100)"
            }
            return ToolResult(message: "هذه عبارات مرور سهلة الحفظ.", text: list.joined(separator: "\n"))
        case "uuid":
            let count = MegaEngine.presetInt(preset, "count", 5)
            let format = preset["format"] ?? "std"
            let list = (0..<count).map { _ -> String in
                let uuid = UUID().uuidString
                switch format {
                case "upper": return uuid.uppercased()
                case "nodash": return uuid.replacingOccurrences(of: "-", with: "").lowercased()
                case "braces": return "{\(uuid.lowercased())}"
                default: return uuid.lowercased()
                }
            }
            return ToolResult(message: "هذه معرفات فريدة جديدة.", text: list.joined(separator: "\n"))
        case "dice":
            let sides = MegaEngine.presetInt(preset, "sides", 6)
            let count = MegaEngine.presetInt(preset, "count", 1)
            var rng = SystemRandomNumberGenerator()
            let rolls = (0..<count).map { _ in Int(rng.next() % UInt64(sides)) + 1 }
            return ToolResult(message: "هذه نتيجة الرمي.",
                              text: "النرد: \(rolls.map(String.init).joined(separator: "، "))\nالمجموع: \(rolls.reduce(0, +))")
        case "coin":
            let count = MegaEngine.presetInt(preset, "count", 1)
            var rng = SystemRandomNumberGenerator()
            let flips = (0..<count).map { _ in rng.next() % 2 == 0 }
            let heads = flips.filter { $0 }.count
            let sequence = flips.map { $0 ? "وجه" : "ظهر" }.joined(separator: "، ")
            return ToolResult(message: "هذه نتيجة الرمي.",
                              text: "\(sequence)\nالوجه: \(heads)\nالظهر: \(count - heads)")
        case "random":
            let minValue = MegaEngine.presetInt(preset, "min")
            let maxValue = MegaEngine.presetInt(preset, "max", 100)
            let count = MegaEngine.presetInt(preset, "count", 5)
            var rng = SystemRandomNumberGenerator()
            let span = UInt64(max(1, maxValue - minValue + 1))
            let list = (0..<count).map { _ in minValue + Int(rng.next() % span) }
            return ToolResult(message: "هذه أرقام عشوائية.",
                              text: list.map(String.init).joined(separator: "\n"))
        case "loremAr", "loremEn":
            let count = MegaEngine.presetInt(preset, "count", 1)
            let sentencesAr = ["هذا نص تجريبي لعرض شكل المحتوى قبل كتابة النص النهائي.",
                               "يساعد النص التجريبي على رؤية توزيع الأسطر والفقرات بوضوح.",
                               "يمكن استبدال هذا النص لاحقًا بالمحتوى الحقيقي دون تغيير التصميم.",
                               "الهدف من النص التجريبي هو اختبار القراءة والتنسيق فقط."]
            let sentencesEn = ["This is placeholder text to preview the layout before final copy.",
                               "Placeholder text helps reveal line spacing and paragraph rhythm.",
                               "Replace this text later with real content without changing the design.",
                               "The purpose of placeholder text is testing readability and formatting."]
            let pool = mode == "loremAr" ? sentencesAr : sentencesEn
            let paragraphs = (0..<count).map { index in
                (0..<4).map { pool[(index + $0) % pool.count] }.joined(separator: " ")
            }
            return try save(paragraphs.joined(separator: "\n\n"), suffix: "تجريبي",
                            message: "ولّدنا نصًا تجريبيًا.")
        default:
            throw FWError.msg("مولد غير معروف")
        }
    }
}
