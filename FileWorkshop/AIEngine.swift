import Foundation
import UIKit
import Vision
import Speech
import NaturalLanguage

/// ذكاء ENE: استخلاصي محلي على الجهاز، واختياري عبر نموذج كمبيوتر المستخدم
enum AIEngine {

    // MARK: أساسيات لغوية محلية

    static func sentences(_ text: String) -> [String] { MegaTextEngine.sentences(text) }
    static func words(_ text: String) -> [String] { MegaTextEngine.words(text) }

    static func keywordWeights(_ text: String) -> [String: Double] {
        var counts: [String: Double] = [:]
        for (word, count) in MegaTextEngine.keywordScores(text) {
            counts[word] = Double(count)
        }
        let maxCount = counts.values.max() ?? 1
        return counts.mapValues { $0 / maxCount }
    }

    /// ترتيب الجمل بالأهمية: كلمات مفتاحية وموضع وطول معتدل
    static func rankedSentences(_ text: String) -> [(index: Int, sentence: String, score: Double)] {
        let all = sentences(text)
        let weights = keywordWeights(text)
        return all.enumerated().map { index, sentence in
            let ws = words(sentence.lowercased())
            let keywordScore = ws.reduce(0.0) { sum, word in
                sum + (weights[word.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)] ?? 0)
            } / Double(max(1, ws.count))
            let positionScore = index < 3 ? 0.25 : index < 8 ? 0.1 : 0
            let lengthScore = (8...35).contains(ws.count) ? 0.15 : 0
            return (index, sentence, keywordScore + positionScore + lengthScore)
        }.sorted { $0.score > $1.score }
    }

    static func summarize(_ text: String, ratio: Int, style: String) -> String {
        let all = sentences(text)
        if all.isEmpty { return "لا يوجد نص كافٍ للتلخيص." }
        let wanted = max(1, Int((Double(all.count) * Double(ratio) / 100).rounded()))
        let chosen = rankedSentences(text).prefix(wanted).sorted { $0.index < $1.index }
        switch style {
        case "points":
            return chosen.map { "• \($0.sentence)" }.joined(separator: "\n")
        case "outline":
            let keywords = MegaTextEngine.keywordScores(text).prefix(5).map { $0.0 }
            var out = "الموضوعات: \(keywords.joined(separator: "، "))\n\n"
            out += chosen.map { "- \($0.sentence)" }.joined(separator: "\n")
            return out
        case "qa":
            return chosen.enumerated().map { pair in
                "سؤال \(pair.offset + 1): ما أهم ما ورد في هذا الجزء؟\nالجواب: \(pair.element.sentence)"
            }.joined(separator: "\n\n")
        default:
            return chosen.map { $0.sentence }.joined(separator: " ")
        }
    }

    static func keyPoints(_ text: String, count: Int) -> String {
        rankedSentences(text).prefix(count)
            .map { "• \($0.sentence)" }.joined(separator: "\n")
    }

    static func definitions(_ text: String) -> [(term: String, definition: String)] {
        var out: [(String, String)] = []
        let patterns = [
            #"^(.{2,40}?)\s+(?:هو|هي|يعني|يُعرّف بأنه|تعرف بأنها)\s+(.+)$"#,
            #"^(.{2,40}?)\s*[:：]\s*(.+)$"#,
            #"^(.{2,40}?)\s+(?:is|means|refers to)\s+(.+)$"#,
        ]
        for sentence in sentences(text) {
            for pattern in patterns {
                guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                      let match = re.firstMatch(in: sentence,
                                                range: NSRange(sentence.startIndex..., in: sentence)),
                      match.numberOfRanges >= 3,
                      let termRange = Range(match.range(at: 1), in: sentence),
                      let defRange = Range(match.range(at: 2), in: sentence) else { continue }
                let term = String(sentence[termRange]).trimmingCharacters(in: .whitespaces)
                let definition = String(sentence[defRange]).trimmingCharacters(in: .whitespaces)
                if term.split(separator: " ").count <= 5 && definition.count >= 8 {
                    out.append((term, definition))
                }
                break
            }
        }
        var seen = Set<String>()
        return out.filter { seen.insert($0.0.lowercased()).inserted }
    }

    static func questions(_ text: String, type: String, count: Int) -> String {
        let defs = definitions(text)
        let points = rankedSentences(text).prefix(max(count, 1)).map { $0.sentence }
        var out: [String] = []
        var answers: [String] = []
        let keywords = MegaTextEngine.keywordScores(text).map { $0.0 }
        for index in 0..<count {
            let kind = type == "mixed"
                ? ["mcq", "truefalse", "fill", "short"][index % 4] : type
            let sentence = points.isEmpty ? "" : points[index % points.count]
            switch kind {
            case "mcq":
                if index < defs.count {
                    let def = defs[index]
                    var options = [def.term]
                    for keyword in keywords where keyword.lowercased() != def.term.lowercased()
                        && options.count < 4 {
                        options.append(keyword)
                    }
                    while options.count < 4 { options.append("خيار آخر \(options.count)") }
                    let shuffled = options.shuffled()
                    let letter = ["أ", "ب", "ج", "د"][shuffled.firstIndex(of: def.term) ?? 0]
                    out.append("سؤال \(index + 1): ما المصطلح الذي يعني: \(def.definition)؟\n"
                               + shuffled.enumerated().map {
                                   "\(["أ", "ب", "ج", "د"][$0.offset]) \($0.element)"
                               }.joined(separator: "\n"))
                    answers.append("سؤال \(index + 1): \(letter) \(def.term)")
                } else {
                    out.append("سؤال \(index + 1): أي عبارة مما يلي وردت في النص؟\nأ) \(sentence)\nب) عبارة غير واردة\nج) عبارة مخالفة\nد) لا شيء مما سبق")
                    answers.append("سؤال \(index + 1): أ")
                }
            case "truefalse":
                let makeFalse = index % 3 == 2
                var statement = sentence
                if makeFalse, let keyword = keywords.first {
                    statement = sentence.replacingOccurrences(of: keyword, with: "عكس ذلك")
                }
                out.append("سؤال \(index + 1): صح أم خطأ: \(statement)")
                answers.append("سؤال \(index + 1): \(makeFalse ? "خطأ" : "صح")")
            case "fill":
                let target = keywords.indices.contains(index) ? keywords[index] : ""
                let blanked = target.isEmpty ? sentence
                    : sentence.replacingOccurrences(of: target, with: "______",
                                                    options: [.caseInsensitive])
                out.append("سؤال \(index + 1): أكمل الفراغ: \(blanked)")
                answers.append("سؤال \(index + 1): \(target.isEmpty ? sentence : target)")
            default:
                if index < defs.count {
                    out.append("سؤال \(index + 1): عرّف \(defs[index].term).")
                    answers.append("سؤال \(index + 1): \(defs[index].definition)")
                } else {
                    out.append("سؤال \(index + 1): اشرح الفكرة التالية باختصار: \(sentence)")
                    answers.append("سؤال \(index + 1): الإجابة من النص نفسه.")
                }
            }
        }
        return out.joined(separator: "\n\n") + "\n\nالإجابات:\n" + answers.joined(separator: "\n")
    }

    static func flashcards(_ text: String, count: Int) -> String {
        let defs = definitions(text)
        var cards: [String] = []
        for (index, def) in defs.prefix(count).enumerated() {
            cards.append("بطاقة \(index + 1)\nالوجه: ما تعريف \(def.term)؟\nالظهر: \(def.definition)")
        }
        if cards.count < count {
            for sentence in rankedSentences(text).prefix(count - cards.count) {
                cards.append("بطاقة \(cards.count + 1)\nالوجه: ما أهم نقطة هنا؟\nالظهر: \(sentence.sentence)")
            }
        }
        return cards.isEmpty ? "لم نجد تعاريف أو نقاطًا كافية لبطاقات." : cards.joined(separator: "\n\n")
    }

    static func simplify(_ text: String, level: Int) -> String {
        var out: [String] = []
        for sentence in sentences(text) {
            let ws = words(sentence)
            if ws.count > 22 {
                let mid = ws.count / 2
                out.append(ws.prefix(mid).joined(separator: " ") + ".")
                out.append(ws.suffix(ws.count - mid).joined(separator: " ") + ".")
            } else {
                out.append(sentence)
            }
        }
        var result = out.joined(separator: "\n")
        if level >= 2 {
            let defs = definitions(text)
            if !defs.isEmpty {
                result += "\n\nشرح المصطلحات:\n"
                    + defs.map { "• \($0.term): \($0.definition)" }.joined(separator: "\n")
            }
        }
        if level >= 3 {
            result += "\n\nالخلاصة بجملة واحدة:\n" + summarize(text, ratio: 15, style: "paragraph")
        }
        if level >= 4 {
            result += "\n\nاختبر نفسك:\n" + questions(text, type: "short", count: 3)
        }
        return result
    }

    static let topicLexicon: [(topic: String, words: [String])] = [
        ("تقنية وبرمجة", ["برمجة", "حاسوب", "تطبيق", "بيانات", "شبكة", "خوارزمية", "code", "software", "data"]),
        ("طب وصحة", ["مرض", "علاج", "طبيب", "صحة", "دواء", "مريض", "health", "doctor"]),
        ("تعليم وجامعة", ["محاضرة", "اختبار", "مقرر", "جامعة", "طالب", "دراسة", "exam", "lecture"]),
        ("أعمال ومال", ["سوق", "شركة", "ربح", "استثمار", "عميل", "مبيعات", "business", "market"]),
        ("قانون", ["عقد", "محكمة", "قانون", "مادة", "نظام", "حكم", "law", "court"]),
        ("هندسة", ["تصميم", "بناء", "هيكل", "قياس", "طاقة", "engineer", "design"]),
        ("دين وثقافة", ["صلاة", "قرآن", "حديث", "تاريخ", "حضارة", "ثقافة"]),
        ("رياضة", ["مباراة", "لاعب", "هدف", "بطولة", "تدريب", "match", "player"]),
        ("طعام وطبخ", ["وصفة", "طبخ", "مكونات", "فرن", "ملح", "recipe", "cook"]),
        ("سفر وسياحة", ["رحلة", "فندق", "طيران", "مدينة", "سفر", "travel", "hotel"]),
    ]

    static func classify(_ text: String) -> String {
        let lower = text.lowercased()
        var scores: [(String, Int)] = []
        for entry in topicLexicon {
            let score = entry.words.reduce(0) { $0 + lower.components(separatedBy: $1).count - 1 }
            if score > 0 { scores.append((entry.topic, score)) }
        }
        scores.sort { $0.1 > $1.1 }
        if scores.isEmpty { return "الموضوع: عام، لم تظهر كلمات تصنيف قوية." }
        return scores.prefix(3).map { "• \($0.0): قوة \($0.1)" }.joined(separator: "\n")
    }

    static func sentiment(_ text: String) -> String {
        let positive = ["ممتاز", "رائع", "جميل", "سعيد", "نجاح", "أفضل", "حب", "شكرًا",
                        "great", "excellent", "happy", "love", "best", "good"]
        let negative = ["سيئ", "فشل", "حزين", "مشكلة", "خطأ", "ضعيف", "كره", "صعب",
                        "bad", "fail", "sad", "problem", "error", "worst", "hate"]
        let lower = text.lowercased()
        let pos = positive.reduce(0) { $0 + lower.components(separatedBy: $1).count - 1 }
        let neg = negative.reduce(0) { $0 + lower.components(separatedBy: $1).count - 1 }
        let label = pos > neg ? "إيجابي" : neg > pos ? "سلبي" : "محايد"
        return "المشاعر الغالبة: \(label)\nكلمات إيجابية: \(pos)\nكلمات سلبية: \(neg)"
    }

    static func chatAnswer(question: String, document: String, pageTexts: [String] = []) -> String {
        let qWords = Set(words(question.lowercased())
            .map { $0.trimmingCharacters(in: CharacterSet.alphanumerics.inverted) }
            .filter { $0.count >= 3 && !MegaTextEngine.stopAr.contains($0) && !MegaTextEngine.stopEn.contains($0) })
        if qWords.isEmpty { return "اكتب سؤالًا أوضح عن المستند." }
        var scored: [(score: Double, sentence: String, page: Int)] = []
        let sources = pageTexts.isEmpty ? [document] : pageTexts
        for (pageIndex, page) in sources.enumerated() {
            for sentence in sentences(page) {
                let sWords = Set(words(sentence.lowercased())
                    .map { $0.trimmingCharacters(in: CharacterSet.alphanumerics.inverted) })
                let overlap = qWords.intersection(sWords).count
                if overlap > 0 {
                    scored.append((Double(overlap) / Double(qWords.count), sentence, pageIndex + 1))
                }
            }
        }
        scored.sort { $0.score > $1.score }
        if scored.isEmpty {
            return "لم أجد في المستند ما يجيب عن سؤالك مباشرة. جرّب كلمات من داخل المستند، أو اربط نموذج كمبيوترك لإجابة أوسع."
        }
        let best = scored.prefix(3)
        var out = "من داخل المستند:\n"
        for item in best {
            out += "\n• \(item.sentence)"
            if !pageTexts.isEmpty { out += " (صفحة \(item.page))" }
        }
        return out
    }

    static func glossaryTranslate(_ text: String, direction: String) -> String {
        let dictionary: [String: String] = [
            "ملف": "file", "مستند": "document", "صورة": "image", "مقطع": "video",
            "صوت": "audio", "نص": "text", "محاضرة": "lecture", "اختبار": "exam",
            "جامعة": "university", "طالب": "student", "كتاب": "book", "صفحة": "page",
            "بحث": "search", "تلخيص": "summary", "ترجمة": "translation", "حذف": "delete",
            "حفظ": "save", "فتح": "open", "إغلاق": "close", "جديد": "new",
            "قديم": "old", "كبير": "large", "صغير": "small", "سريع": "fast",
            "بطيء": "slow", "يوم": "day", "أسبوع": "week", "شهر": "month",
            "سنة": "year", "وقت": "time", "مكان": "place", "اسم": "name",
            "رقم": "number", "سعر": "price", "مال": "money", "عمل": "work",
            "بيت": "home", "سيارة": "car", "هاتف": "phone", "حاسوب": "computer",
        ]
        let reverse = Dictionary(uniqueKeysWithValues: dictionary.map { ($0.value, $0.key) })
        let map = direction == "ar-en" ? dictionary : reverse
        var unknown: [String] = []
        let translated = words(text).map { word -> String in
            let clean = word.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            if let hit = map[clean] ?? map[clean.lowercased()] { return hit }
            if clean.count >= 3 { unknown.append(clean) }
            return word
        }.joined(separator: " ")
        var out = translated
        if !unknown.isEmpty {
            out += "\n\nكلمات خارج القاموس المدمج: \(Array(Set(unknown)).prefix(20).joined(separator: "، "))"
            out += "\nللترجمة الكاملة اربط نموذج كمبيوترك من الإعدادات."
        }
        return out
    }

    static func rewriteLocal(_ text: String, style: String) -> String {
        var cleaned = TextTools.clean(text, spaces: true, blank: true, punct: true)
        switch style {
        case "formal":
            for pair in [("أبغى", "أرغب في"), ("ابغى", "أرغب في"), ("عشان", "لأجل"),
                         ("كذا", "هكذا"), ("الحين", "الآن"), ("مره", "جدًا")] {
                cleaned = cleaned.replacingOccurrences(of: pair.0, with: pair.1)
            }
            return cleaned
        case "concise":
            return summarize(cleaned, ratio: 50, style: "paragraph")
        case "bullets":
            return sentences(cleaned).map { "• \($0)" }.joined(separator: "\n")
        case "paragraphs":
            return sentences(cleaned).chunked(into: 3)
                .map { $0.joined(separator: " ") }.joined(separator: "\n\n")
        case "polite":
            return "السلام عليكم ورحمة الله وبركاته،\n\n" + cleaned + "\n\nشاكرًا لكم حسن تعاونكم."
        case "academic":
            return "يتناول هذا النص ما يلي:\n\n" + cleaned
                + "\n\nالكلمات المفتاحية: "
                + MegaTextEngine.keywordScores(cleaned).prefix(6).map { $0.0 }.joined(separator: "، ")
        default:
            return cleaned
        }
    }

    static func proofread(_ text: String, check: String) -> String {
        var notes: [String] = []
        var fixed = text
        if check == "spacing" || check == "full" {
            let issues = regexMatches(#"\s+[،.؟!؛:]"#, in: fixed).count
            if issues > 0 { notes.append("مسافات زائدة قبل الترقيم: \(issues)") }
            for mark in ["،", ".", "؟", "!", "؛", ":"] {
                fixed = fixed.replacingOccurrences(of: " \(mark)", with: mark)
            }
            let doubles = regexMatches(#"\s{2,}"#, in: fixed).count
            if doubles > 0 { notes.append("مسافات مزدوجة: \(doubles)") }
            fixed = TextTools.clean(fixed, spaces: true, blank: false, punct: true)
        }
        if check == "arabic" || check == "full" {
            let taCount = fixed.filter { $0 == "ه" }.count
            notes.append("راجع التاء المربوطة والهاء في \(taCount) موضعًا محتملًا.")
            if fixed.contains("إنشاء الله") {
                notes.append("الصواب: إن شاء الله.")
                fixed = fixed.replacingOccurrences(of: "إنشاء الله", with: "إن شاء الله")
            }
        }
        if check == "repeated" || check == "full" {
            let ws = words(fixed)
            var repeated: [String] = []
            for index in 1..<max(1, ws.count) where ws[index] == ws[index - 1] {
                repeated.append(ws[index])
            }
            if !repeated.isEmpty {
                notes.append("كلمات مكررة متتالية: \(repeated.joined(separator: "، "))")
            }
        }
        if check == "longSentences" || check == "full" {
            let long = sentences(fixed).filter { words($0).count > 30 }
            if !long.isEmpty { notes.append("جمل طويلة جدًا: \(long.count)، قسّمها.") }
        }
        if notes.isEmpty { notes.append("لم نجد ملاحظات واضحة في هذا الفحص.") }
        return "الملاحظات:\n" + notes.map { "• \($0)" }.joined(separator: "\n")
            + "\n\nالنسخة المصححة:\n" + fixed
    }

    // MARK: تنفيذ أدوات الذكاء

    static func run(tool: ToolDef, inputs: [URL], params: [String: String],
                    text: String, settings: AppSettings) async throws -> ToolResult {
        let preset = tool.preset
        switch preset["kind"] ?? "" {
        case "aiText":
            return try runText(preset: preset, params: params, text: text)
        case "aiFile":
            return try await runFile(preset: preset, inputs: inputs, params: params)
        case "aiLibrary":
            return try runLibrary(preset: preset, params: params)
        case "aiPC":
            return try await runPC(preset: preset, inputs: inputs, params: params,
                                   text: text, settings: settings)
        default:
            throw FWError.msg("أداة ذكاء غير معروفة")
        }
    }

    private static func saveText(_ text: String, suffix: String, message: String) throws -> ToolResult {
        let dest = Files.outputURL(base: "ذكاء-ENE", suffix: suffix, ext: "txt")
        try Files.write(Data(text.utf8), to: dest)
        return ToolResult(files: [dest], message: message, text: text)
    }

    static func textOperation(op: String, preset: [String: String],
                              params: [String: String], text: String) throws -> String {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw FWError.msg("الصق أو اكتب النص أولًا")
        }
        switch op {
        case "summarize":
            return summarize(text, ratio: MegaEngine.presetInt(preset, "ratio", 30),
                             style: preset["style"] ?? "paragraph")
        case "keypoints":
            return keyPoints(text, count: MegaEngine.presetInt(preset, "count", 7))
        case "keywords":
            let count = MegaEngine.presetInt(preset, "count", 10)
            return MegaTextEngine.keywordScores(text).prefix(count)
                .map { "• \($0.0) (\($0.1))" }.joined(separator: "\n")
        case "flashcards":
            return flashcards(text, count: MegaEngine.presetInt(preset, "count", 10))
        case "questions":
            return questions(text, type: preset["type"] ?? "mixed",
                             count: MegaEngine.presetInt(preset, "count", 10))
        case "definitions":
            let defs = definitions(text)
            if defs.isEmpty { return "لم نجد تعاريف بصيغة واضحة في النص." }
            return defs.map { "• \($0.term): \($0.definition)" }.joined(separator: "\n")
        case "events":
            let found = regexMatches(#"\d{4}[-/]\d{1,2}[-/]\d{1,2}|\d{1,2}[-/]\d{1,2}[-/]\d{4}"#, in: text)
            let dated = sentences(text).filter { sentence in
                found.contains { sentence.contains($0) }
            }
            return dated.isEmpty ? "لم نجد تواريخ وأحداثًا واضحة."
                : dated.map { "• \($0)" }.joined(separator: "\n")
        case "entities":
            let names = regexMatches(#"\b[A-Z][a-z]+(?: [A-Z][a-z]+)*\b"#, in: text)
            let unique = Array(Set(names)).sorted()
            return unique.isEmpty ? "لم نجد أسماء أعلام لاتينية واضحة."
                : unique.map { "• \($0)" }.joined(separator: "\n")
        case "studyPlan":
            let topics = MegaTextEngine.keywordScores(text).prefix(7).map { $0.0 }
            var plan = "خطة مذاكرة من محتواك:\n"
            for (index, topic) in topics.enumerated() {
                plan += "\nاليوم \(index + 1): راجع \(topic)، لخّصه، ثم حل أسئلة عنه."
            }
            plan += "\n\nاليوم الأخير: مراجعة شاملة وبطاقات وأسئلة مختلطة."
            return plan
        case "titles":
            let keywords = MegaTextEngine.keywordScores(text).prefix(4).map { $0.0 }
            let first = sentences(text).first ?? ""
            return (["• " + keywords.joined(separator: " و"),
                     "• مدخل إلى \(keywords.first ?? "الموضوع")",
                     "• أهم ما يجب معرفته عن \(keywords.first ?? "الموضوع")",
                     "• " + String(first.prefix(60))]).joined(separator: "\n")
        case "outline":
            return summarize(text, ratio: 40, style: "outline")
        case "classify":
            return classify(text)
        case "repeatedMeaning":
            let all = sentences(text)
            var pairs: [String] = []
            for i in all.indices {
                for j in (i + 1)..<all.count {
                    let sim = cosine(all[i], all[j])
                    if sim >= 0.6 {
                        pairs.append("تشابه \(Int(sim * 100)) بالمئة:\n• \(all[i])\n• \(all[j])")
                    }
                }
            }
            return pairs.isEmpty ? "لا تكرار معنى واضح." : pairs.joined(separator: "\n\n")
        case "discussion":
            return questions(text, type: "short", count: 8)
        case "executive":
            return "الخلاصة التنفيذية:\n" + summarize(text, ratio: 20, style: "points")
                + "\n\nالتصنيف:\n" + classify(text)
        case "glossary":
            let defs = definitions(text)
            let keywords = MegaTextEngine.keywordScores(text).prefix(10).map { $0.0 }
            var out = defs.map { "• \($0.term): \($0.definition)" }.joined(separator: "\n")
            if out.isEmpty { out = "مصطلحات بارزة: " + keywords.joined(separator: "، ") }
            return out
        case "actions":
            let markers = ["يجب", "ينبغي", "المطلوب", "نحتاج", "سنقوم", "must", "should", "need"]
            let found = sentences(text).filter { sentence in
                markers.contains { sentence.lowercased().contains($0) }
            }
            return found.isEmpty ? "لم نجد نقاط عمل صريحة."
                : found.map { "☐ \($0)" }.joined(separator: "\n")
        case "simplify":
            return simplify(text, level: MegaEngine.presetInt(preset, "level", 1))
        case "rewrite":
            return rewriteLocal(text, style: preset["style"] ?? "formal")
        case "proofread":
            return proofread(text, check: preset["check"] ?? "full")
        case "glossaryTranslate":
            return glossaryTranslate(text, direction: preset["dir"] ?? "ar-en")
        case "chatDoc":
            return chatAnswer(question: MegaEngine.str(params, "question"), document: text)
        default:
            throw FWError.msg("عملية ذكاء نصية غير معروفة")
        }
    }

    private static func runText(preset: [String: String], params: [String: String],
                                text: String) throws -> ToolResult {
        let result = try textOperation(op: preset["op"] ?? "", preset: preset, params: params, text: text)
        return try saveText(result, suffix: "نتيجة", message: "نفّذ ENE طلبك على الجهاز.")
    }

    static func cosine(_ a: String, _ b: String) -> Double {
        func vector(_ text: String) -> [String: Double] {
            var counts: [String: Double] = [:]
            for word in words(text.lowercased()) {
                let clean = word.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
                if clean.count >= 3 { counts[clean, default: 0] += 1 }
            }
            return counts
        }
        let va = vector(a), vb = vector(b)
        if va.isEmpty || vb.isEmpty { return 0 }
        var dot = 0.0
        for (key, value) in va { dot += value * (vb[key] ?? 0) }
        let normA = sqrt(va.values.reduce(0) { $0 + $1 * $1 })
        let normB = sqrt(vb.values.reduce(0) { $0 + $1 * $1 })
        return normA == 0 || normB == 0 ? 0 : dot / (normA * normB)
    }

    // MARK: ذكاء الملفات

    private static func runFile(preset: [String: String], inputs: [URL],
                                params: [String: String]) async throws -> ToolResult {
        guard let url = inputs.first else { throw FWError.msg("اختر ملفًا أولًا") }
        let op = preset["op"] ?? ""
        switch op {
        case "summarize", "keypoints", "definitions", "questions", "flashcards",
             "simplify", "classify", "titles", "studyPlan", "outline":
            let pageTexts = try PDFTools.pageTexts(url)
            let text = pageTexts.joined(separator: "\n")
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw FWError.msg("المستند مصور بلا نص، جرّب قراءة النص من الصور أولًا")
            }
            var mapped = preset
            if op == "summarize" { mapped["ratio"] = "30"; mapped["style"] = "points" }
            if op == "keypoints" || op == "flashcards" { mapped["count"] = "10" }
            if op == "questions" { mapped["type"] = "mixed"; mapped["count"] = "10" }
            if op == "simplify" { mapped["level"] = "2" }
            let result = try textOperation(op: op, preset: mapped, params: params, text: text)
            return try saveText(result, suffix: "مستند", message: "نفّذ ENE طلبك على الجهاز.")
        case "chatDoc":
            let pageTexts = try PDFTools.pageTexts(url)
            let answer = chatAnswer(question: MegaEngine.str(params, "question"),
                                    document: pageTexts.joined(separator: "\n"),
                                    pageTexts: pageTexts)
            return ToolResult(message: "أجاب ENE من داخل المستند.", text: answer)
        case "ocrOrganize", "ocrSummary", "ocrQuestions":
            let image = try ImageTools.load(url)
            let extracted = try ImageTools.ocrText(image: image)
            if op == "ocrOrganize" {
                let organized = TextTools.clean(extracted, spaces: true, blank: true, punct: false)
                return try saveText(organized + "\n\nالنقاط الرئيسية:\n" + keyPoints(organized, count: 5),
                                    suffix: "صورة", message: "قرأنا نص الصورة ونظّمناه على الجهاز.")
            }
            let result = op == "ocrSummary"
                ? summarize(extracted, ratio: 30, style: "points")
                : questions(extracted, type: "mixed", count: 10)
            return try saveText(result, suffix: "صورة", message: "نفّذ ENE طلبك على الجهاز.")
        case "bgRemove":
            let image = try ImageTools.load(url)
            let cutout = try removeBackground(image)
            let dest = try ImageTools.save(cutout, base: url.lastPathComponent,
                                           suffix: "بدون-خلفية", format: "بي إن جي")
            return ToolResult(files: [dest], message: "أزلنا الخلفية على الجهاز.", image: cutout)
        case "classifyImage":
            let image = try ImageTools.load(url)
            let labels = try classifyImage(image)
            return ToolResult(message: "هذا وصف محتوى الصورة على الجهاز.",
                              text: labels.isEmpty ? "لم نتعرف على محتوى واضح."
                                : labels.map { "• \($0)" }.joined(separator: "\n"))
        case "faceCount":
            let image = try ImageTools.load(url)
            let count = try faceCount(image)
            return ToolResult(message: "عددنا الوجوه دون أي تعريف بها.",
                              text: "عدد الوجوه الظاهرة: \(count)")
        case "rectangles":
            let image = try ImageTools.load(url)
            let count = try rectangleCount(image)
            return ToolResult(message: "بحثنا عن مستطيلات ومستندات.",
                              text: "مستطيلات واضحة: \(count)")
        case "scanEnhance":
            let image = try ImageTools.load(url)
            let strength = MegaEngine.presetInt(preset, "strength", 2)
            let enhanced = try ImageTools.adjusted(image,
                                                   bright: Double(strength) * 6,
                                                   contrast: 100 + Double(strength) * 12,
                                                   sat: 55,
                                                   sharp: Double(strength) * 30)
            let dest = try ImageTools.save(enhanced, base: url.lastPathComponent,
                                           suffix: "مسح-محسن", quality: 0.92)
            return ToolResult(files: [dest], message: "حسّنا المسح على الجهاز.", image: enhanced)
        case "transcribe", "transcribeSummary", "transcribePoints", "transcribeQuestions":
            let audioURL: URL
            if ["mp4", "mov", "m4v"].contains(url.pathExtension.lowercased()) {
                audioURL = try await MediaTools.extractAudio(url)
            } else {
                audioURL = url
            }
            let transcript = try await transcribe(audioURL)
            switch op {
            case "transcribe":
                return try saveText(transcript, suffix: "تفريغ",
                                    message: "فرّغنا الكلام إلى نص على الجهاز.")
            case "transcribeSummary":
                return try saveText(summarize(transcript, ratio: 30, style: "points"),
                                    suffix: "ملخص-تسجيل", message: "فرّغنا ولخّصنا على الجهاز.")
            case "transcribePoints":
                return try saveText(keyPoints(transcript, count: 10),
                                    suffix: "نقاط-تسجيل", message: "استخرجنا نقاط التسجيل.")
            default:
                return try saveText(questions(transcript, type: "mixed", count: 10),
                                    suffix: "أسئلة-تسجيل", message: "ولّدنا أسئلة من التسجيل.")
            }
        default:
            throw FWError.msg("عملية ذكاء ملفات غير معروفة")
        }
    }

    static func removeBackground(_ image: UIImage) throws -> UIImage {
        guard let cg = image.cgImage else { throw FWError.msg("تعذر قراءة الصورة") }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try handler.perform([request])
        guard let result = request.results?.first else {
            throw FWError.msg("لم نجد عنصرًا أماميًا واضحًا لإزالة خلفيته")
        }
        let buffer = try result.generateMaskedImage(ofInstances: result.allInstances, from: handler)
        let ci = CIImage(cvPixelBuffer: buffer)
        let context = CIContext()
        guard let out = context.createCGImage(ci, from: ci.extent) else {
            throw FWError.msg("تعذر بناء الصورة دون خلفية")
        }
        return UIImage(cgImage: out)
    }

    static func classifyImage(_ image: UIImage) throws -> [String] {
        guard let cg = image.cgImage else { throw FWError.msg("تعذر قراءة الصورة") }
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try handler.perform([request])
        return (request.results ?? [])
            .filter { $0.confidence > 0.15 }
            .prefix(8)
            .map { "\($0.identifier) — ثقة \(Int($0.confidence * 100)) بالمئة" }
    }

    static func faceCount(_ image: UIImage) throws -> Int {
        guard let cg = image.cgImage else { throw FWError.msg("تعذر قراءة الصورة") }
        let request = VNFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try handler.perform([request])
        return request.results?.count ?? 0
    }

    static func rectangleCount(_ image: UIImage) throws -> Int {
        guard let cg = image.cgImage else { throw FWError.msg("تعذر قراءة الصورة") }
        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 8
        request.minimumConfidence = 0.6
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try handler.perform([request])
        return request.results?.count ?? 0
    }

    static func transcribe(_ url: URL) async throws -> String {
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard status == .authorized else {
            throw FWError.msg("اسمح بالتعرف على الكلام من إعدادات الجهاز أولًا")
        }
        let locale = Locale(identifier: "ar-SA")
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            throw FWError.msg("التعرف على الكلام غير متاح الآن")
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        request.shouldReportPartialResults = false
        return try await withCheckedThrowingContinuation { continuation in
            var finished = false
            recognizer.recognitionTask(with: request) { result, error in
                if finished { return }
                if let error = error {
                    finished = true
                    continuation.resume(throwing: FWError.msg("تعذر التفريغ: \(error.localizedDescription)"))
                } else if let result = result, result.isFinal {
                    finished = true
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }
        }
    }

    // MARK: ذكاء المكتبة

    struct LibraryDoc { let url: URL; let text: String }

    static func libraryDocs(limit: Int = 120) -> [LibraryDoc] {
        let files = Files.allFiles(under: Files.library)
            .sorted { Fmt.size(of: $0) < Fmt.size(of: $1) }
        var docs: [LibraryDoc] = []
        for url in files.prefix(limit) {
            let ext = url.pathExtension.lowercased()
            var text = url.deletingPathExtension().lastPathComponent
            if ["txt", "md", "csv", "json", "html", "xml"].contains(ext),
               let content = try? String(contentsOf: url, encoding: .utf8) {
                text += "\n" + String(content.prefix(20000))
            } else if ext == "pdf", let pages = try? PDFTools.pageTexts(url) {
                text += "\n" + String(pages.joined(separator: "\n").prefix(20000))
            }
            docs.append(LibraryDoc(url: url, text: text))
        }
        return docs
    }

    private static func runLibrary(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let op = preset["op"] ?? ""
        let docs = libraryDocs()
        if docs.isEmpty {
            return ToolResult(message: "المكتبة فارغة.", text: "أضف ملفات أولًا ثم عد إلى ذكاء المكتبة.")
        }
        switch op {
        case "semanticSearch":
            let query = MegaEngine.str(params, "question")
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                throw FWError.msg("اكتب ما تبحث عنه بالمعنى")
            }
            let ranked = docs.map { (doc: $0, score: cosine(query, $0.text)) }
                .filter { $0.score > 0.02 }
                .sorted { $0.score > $1.score }
            if ranked.isEmpty {
                return ToolResult(message: "لا نتائج قريبة بالمعنى.",
                                  text: "جرّب كلمات أخرى من محتوى ملفاتك.")
            }
            let lines = ranked.prefix(20).map {
                "• \($0.doc.url.lastPathComponent) — تشابه \(Int($0.score * 100)) بالمئة"
            }
            return ToolResult(message: "هذه أقرب الملفات لمعنى بحثك.", text: lines.joined(separator: "\n"))
        case "classifyLibrary", "topics":
            var counts: [String: Int] = [:]
            for doc in docs {
                let topic = classify(doc.text).components(separatedBy: "\n").first ?? "عام"
                counts[topic, default: 0] += 1
            }
            let lines = counts.sorted { $0.value > $1.value }
                .map { "• \($0.key): \($0.value) ملف" }
            return ToolResult(message: "هذا تصنيف مكتبتك.", text: lines.joined(separator: "\n"))
        case "smartNames":
            let lines = docs.prefix(40).map { doc -> String in
                let keywords = MegaTextEngine.keywordScores(doc.text).prefix(3).map { $0.0 }
                let suggestion = keywords.isEmpty ? doc.url.deletingPathExtension().lastPathComponent
                    : keywords.joined(separator: "-")
                return "• \(doc.url.lastPathComponent) ← \(suggestion).\(doc.url.pathExtension)"
            }
            return ToolResult(message: "هذه أسماء مقترحة دون تغيير أي ملف.",
                              text: lines.joined(separator: "\n"))
        case "meaningDup":
            let threshold = Double(MegaEngine.presetInt(preset, "threshold", 70)) / 100
            var pairs: [String] = []
            for i in docs.indices {
                for j in (i + 1)..<docs.count {
                    let sim = cosine(docs[i].text, docs[j].text)
                    if sim >= threshold {
                        pairs.append("• \(docs[i].url.lastPathComponent) يشبه \(docs[j].url.lastPathComponent) بنسبة \(Int(sim * 100)) بالمئة")
                    }
                }
            }
            return ToolResult(message: pairs.isEmpty ? "لا مكررات بالمعنى عند هذا الحد." : "وجدنا مكررات بالمعنى.",
                              text: pairs.isEmpty ? "مكتبتك نظيفة عند هذا الحد." : pairs.joined(separator: "\n"))
        case "organize":
            var groups: [String: [String]] = [:]
            for doc in docs {
                let ext = doc.url.pathExtension.lowercased()
                let folder: String
                switch ext {
                case "pdf", "docx", "xlsx", "pptx", "txt", "md": folder = "مستندات"
                case "jpg", "jpeg", "png", "heic", "gif", "webp": folder = "صور"
                case "mp4", "mov", "m4v": folder = "مقاطع"
                case "mp3", "m4a", "wav", "aac": folder = "صوت"
                case "zip", "tar": folder = "أرشيفات"
                default: folder = "أخرى"
                }
                groups[folder, default: []].append(doc.url.lastPathComponent)
            }
            let lines = groups.sorted { $0.key < $1.key }.map {
                "\($0.key) (\($0.value.count)):\n" + $0.value.prefix(10).map { "  • \($0)" }.joined(separator: "\n")
            }
            return ToolResult(message: "هذه خطة تنظيم مقترحة دون نقل أي ملف.",
                              text: lines.joined(separator: "\n\n"))
        case "librarySummary", "unclearNames":
            if op == "unclearNames" {
                let unclear = docs.filter { doc in
                    let name = doc.url.deletingPathExtension().lastPathComponent
                    return name.count < 4 || name.allSatisfy { $0.isNumber }
                        || name.lowercased().hasPrefix("img") || name.lowercased().hasPrefix("file")
                }
                return ToolResult(message: "هذه ملفات بلا اسم واضح.",
                                  text: unclear.isEmpty ? "كل الأسماء واضحة."
                                    : unclear.map { "• \($0.url.lastPathComponent)" }.joined(separator: "\n"))
            }
            let totalSize = docs.reduce(Int64(0)) { $0 + Fmt.size(of: $1.url) }
            return ToolResult(message: "هذا ملخص مكتبتك.",
                              text: "الملفات المحللة: \(docs.count)\nالحجم: \(Fmt.size(totalSize))\n\n"
                                + classify(docs.map { $0.text }.joined(separator: "\n")))
        default:
            throw FWError.msg("عملية مكتبة غير معروفة")
        }
    }

    // MARK: نموذج كمبيوتر المستخدم

    static func pcPrompt(preset: [String: String], text: String, params: [String: String]) -> String {
        switch preset["op"] ?? "" {
        case "translate":
            return "Translate the following text from \(preset["from"] ?? "") to \(preset["to"] ?? ""). Reply with the translation only.\n\n\(text)"
        case "chat":
            return text
        case "rewrite":
            return "Rewrite the following text in a \(preset["style"] ?? "formal") style, keeping the meaning and language. Reply with the rewritten text only.\n\n\(text)"
        case "proofread":
            return "Proofread the following text, fix spelling and grammar, and reply with the corrected text followed by a short list of fixes.\n\n\(text)"
        case "summarize":
            return "Summarize the following text clearly with key points, in the same language.\n\n\(text)"
        case "explain":
            return "Explain the following in a \(preset["style"] ?? "simple") way, in the same language.\n\n\(text)"
        case "questions":
            return "Create exam questions with answers from the following content, in the same language.\n\n\(text)"
        case "plan":
            return "Turn this idea into a practical action plan with steps and timing, in the same language.\n\n\(text)"
        case "email":
            return "Write a professional email based on these points, in the same language.\n\n\(text)"
        case "letter":
            return "Write a formal letter based on these points, in the same language.\n\n\(text)"
        case "resume":
            return "Write a clean resume from these bullet points, in the same language.\n\n\(text)"
        case "product":
            return "Write an attractive product description from these details, in the same language.\n\n\(text)"
        case "swot":
            return "Analyze strengths, weaknesses, opportunities and threats for the following, in the same language.\n\n\(text)"
        case "compare":
            return "Compare the following options in a clear table with a recommendation, in the same language.\n\n\(text)"
        case "docChat":
            return "Answer the question using only the document text. Question: \(MegaEngine.str(params, "question"))\n\nDocument:\n\(text)"
        case "docTranslate":
            return "Translate the following document text to \(MegaEngine.str(params, "language", "English")). Reply with the translation only.\n\n\(text)"
        default:
            return text
        }
    }

    static func pcSystemPrompt(preset: [String: String]) -> String {
        if preset["op"] == "chat" {
            switch preset["persona"] ?? "general" {
            case "teacher": return "You are ENE, a patient teacher inside the ENERGY app. Explain step by step."
            case "editor": return "You are ENE, a careful language editor inside the ENERGY app."
            case "business": return "You are ENE, a practical business advisor inside the ENERGY app."
            case "coder": return "You are ENE, an expert programmer inside the ENERGY app. Give working code."
            case "writer": return "You are ENE, a creative writer inside the ENERGY app."
            case "analyst": return "You are ENE, a data analyst inside the ENERGY app."
            case "translator": return "You are ENE, a professional translator inside the ENERGY app."
            case "coach": return "You are ENE, a study coach inside the ENERGY app."
            case "researcher": return "You are ENE, a research assistant inside the ENERGY app."
            case "planner": return "You are ENE, a project planner inside the ENERGY app."
            case "legal": return "You are ENE, a general legal information reviewer inside the ENERGY app. You are not a lawyer."
            default: return "You are ENE, the assistant inside the ENERGY app. Answer in the user's language."
            }
        }
        return "You are ENE, the assistant inside the ENERGY app. Answer in the user's language unless asked otherwise."
    }

    /// بناء جسم الطلب: متوافق مع أولاما وواجهات المحادثة المفتوحة
    static func pcRequestBody(model: String, system: String, prompt: String,
                              openAIStyle: Bool) throws -> Data {
        let messages: [[String: String]] = [
            ["role": "system", "content": system],
            ["role": "user", "content": prompt],
        ]
        var object: [String: Any] = ["model": model, "messages": messages]
        if !openAIStyle { object["stream"] = false }
        return try JSONSerialization.data(withJSONObject: object)
    }

    static func pcEndpoint(baseURL: String) -> (url: URL, openAIStyle: Bool)? {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        if trimmed.contains("/v1") {
            let full = trimmed.hasSuffix("/chat/completions") ? trimmed
                : trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/chat/completions"
            guard let url = URL(string: full) else { return nil }
            return (url, true)
        }
        let full = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/chat"
        guard let url = URL(string: full) else { return nil }
        return (url, false)
    }

    static func parsePCResponse(_ data: Data) throws -> String {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw FWError.msg("رد النموذج غير مفهوم")
        }
        if let message = object["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        if let choices = object["choices"] as? [[String: Any]],
           let first = choices.first,
           let message = first["message"] as? [String: Any],
           let content = message["content"] as? String {
            return content
        }
        if let response = object["response"] as? String { return response }
        if let error = object["error"] as? String {
            throw FWError.msg("رد النموذج بخطأ: \(error)")
        }
        throw FWError.msg("رد النموذج بلا نص")
    }

    static func callPC(settings: AppSettings, system: String, prompt: String) async throws -> String {
        guard let endpoint = pcEndpoint(baseURL: settings.pcAIURL) else {
            throw FWError.msg("اربط نموذج كمبيوترك أولًا من الإعدادات: اكتب عنوانه على شبكتك واسم النموذج، ولا يرسل شيء إلا بضغطك التنفيذ.")
        }
        let model = settings.pcAIModel.trimmingCharacters(in: .whitespaces)
        if model.isEmpty {
            throw FWError.msg("اكتب اسم النموذج على كمبيوترك في الإعدادات أولًا")
        }
        var request = URLRequest(url: endpoint.url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 180
        request.httpBody = try pcRequestBody(model: model, system: system, prompt: prompt,
                                             openAIStyle: endpoint.openAIStyle)
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            throw FWError.msg("كمبيوترك رد بخطأ رقم \(http.statusCode)، تحقق من العنوان واسم النموذج")
        }
        return try parsePCResponse(data)
    }

    private static func runPC(preset: [String: String], inputs: [URL], params: [String: String],
                              text: String, settings: AppSettings) async throws -> ToolResult {
        var content = text
        if preset["op"] == "docChat" || preset["op"] == "docTranslate" {
            guard let url = inputs.first else { throw FWError.msg("اختر مستندًا أولًا") }
            content = try PDFTools.pageTexts(url).joined(separator: "\n")
            if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw FWError.msg("المستند مصور بلا نص")
            }
        }
        if content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw FWError.msg("اكتب نصك أو سؤالك أولًا")
        }
        let prompt = pcPrompt(preset: preset, text: String(content.prefix(30000)), params: params)
        let answer = try await callPC(settings: settings,
                                      system: pcSystemPrompt(preset: preset), prompt: prompt)
        return try saveText(answer, suffix: "نموذج-كمبيوترك",
                            message: "أجاب نموذج كمبيوترك عبر شبكتك.")
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
