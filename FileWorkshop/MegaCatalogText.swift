import Foundation

/// عائلات النصوص والترميز والبصمات والفاحصات والمولدات
enum MegaCatalogText {
    typealias M = MegaCatalog

    static let all: [ToolDef] = textOps + parameterized + encodings + hashes + validators + generators

    static func tool(_ id: String, _ ar: String, _ en: String, _ summary: String, _ summaryEN: String,
                     family: String, familyEN: String, preset: [String: String],
                     input: InputKind = .text, params: [ParamDef] = [], icon: String = "text.alignright",
                     cat: ToolCategory = .text) -> ToolDef {
        M.mk(id, ar, en, cat, icon, summary, summaryEN, input,
             family: family, familyEN: familyEN, params: params, preset: preset)
    }

    // MARK: عمليات نصية مفردة

    static let ops: [(ar: String, en: String, code: String)] = [
        ("عد الكلمات", "Count words", "countWords"), ("عد الحروف", "Count characters", "countChars"),
        ("عد الحروف دون مسافات", "Count characters without spaces", "countCharsNoSpace"),
        ("عد الأسطر", "Count lines", "countLines"), ("عد الجمل", "Count sentences", "countSentences"),
        ("عد الفقرات", "Count paragraphs", "countParagraphs"), ("وقت القراءة", "Reading time", "readingTime"),
        ("وقت الإلقاء", "Speaking time", "speakingTime"), ("متوسط طول الكلمة", "Average word length", "avgWordLen"),
        ("أطول كلمة", "Longest word", "longestWord"), ("أقصر كلمة", "Shortest word", "shortestWord"),
        ("تكرار الكلمات", "Word frequency", "wordFreq"), ("الكلمات الفريدة", "Unique words", "uniqueWords"),
        ("تنظيف المسافات", "Clean spaces", "cleanSpaces"), ("حذف الأسطر الفارغة", "Remove blank lines", "removeBlank"),
        ("توحيد علامات الترقيم", "Normalize punctuation", "normalizePunct"),
        ("حذف علامات الترقيم", "Remove punctuation", "removePunct"),
        ("حذف الأرقام", "Remove digits", "removeDigits"), ("حذف الحروف", "Remove letters", "removeLetters"),
        ("حذف الرموز التعبيرية", "Remove emoji", "removeEmoji"), ("حذف الروابط", "Remove links", "removeLinks"),
        ("حذف التشكيل العربي", "Remove Arabic diacritics", "removeDiacritics"),
        ("توحيد الهمزات", "Normalize Arabic hamza", "normalizeHamza"),
        ("توحيد التاء المربوطة", "Normalize Arabic ta marbuta", "normalizeTa"),
        ("توحيد الألف المقصورة", "Normalize Arabic alef maksura", "normalizeAlef"),
        ("أرقام عربية إلى غربية", "Arabic digits to Western", "digitsToWestern"),
        ("أرقام غربية إلى عربية", "Western digits to Arabic", "digitsToArabic"),
        ("كل الحروف كبيرة", "Uppercase", "upper"), ("كل الحروف صغيرة", "Lowercase", "lower"),
        ("بداية كل كلمة كبيرة", "Title case", "titleCase"), ("بداية كل جملة كبيرة", "Sentence case", "sentenceCase"),
        ("قلب حالة الحروف", "Swap case", "swapCase"), ("حروف متناوبة", "Alternating case", "altCase"),
        ("عكس الحروف", "Reverse characters", "reverseChars"), ("عكس الكلمات", "Reverse words", "reverseWords"),
        ("عكس الأسطر", "Reverse lines", "reverseLines"), ("عكس كل كلمة", "Reverse each word", "reverseEachWord"),
        ("فرز الأسطر أبجديًا", "Sort lines ascending", "sortAsc"), ("فرز الأسطر تنازليًا", "Sort lines descending", "sortDesc"),
        ("فرز الأسطر بالأقصر", "Sort lines shortest first", "sortShort"), ("فرز الأسطر بالأطول", "Sort lines longest first", "sortLong"),
        ("فرز الأسطر رقميًا", "Sort lines numerically", "sortNumeric"),
        ("حذف الأسطر المكررة", "Remove duplicate lines", "dedupLines"),
        ("حذف الكلمات المكررة", "Remove duplicate words", "dedupWords"),
        ("الأسطر المكررة فقط", "Duplicate lines only", "dupLinesOnly"),
        ("خلط الأسطر", "Shuffle lines", "shuffleLines"), ("خلط الكلمات", "Shuffle words", "shuffleWords"),
        ("ترقيم الأسطر", "Number lines", "numberLines"), ("نقاط قبل الأسطر", "Bullet lines", "bulletLines"),
        ("اقتباس الأسطر", "Quote lines", "quoteLines"), ("دمج الأسطر بمسافة", "Join lines with space", "joinSpace"),
        ("دمج الأسطر بفاصلة", "Join lines with comma", "joinComma"),
        ("تقسيم الجمل أسطرًا", "Split sentences to lines", "splitSentences"),
        ("تقسيم الكلمات أسطرًا", "Split words to lines", "splitWords"),
        ("أول سطر", "First line", "firstLine"), ("آخر سطر", "Last line", "lastLine"),
        ("أول جملة", "First sentence", "firstSentence"), ("آخر جملة", "Last sentence", "lastSentence"),
        ("استخراج الروابط", "Extract links", "extractLinks"), ("استخراج البريد", "Extract emails", "extractEmails"),
        ("استخراج أرقام الجوال", "Extract phone numbers", "extractPhones"),
        ("استخراج الأرقام", "Extract numbers", "extractNumbers"),
        ("استخراج الوسوم", "Extract hashtags", "extractHashtags"),
        ("استخراج الإشارات", "Extract mentions", "extractMentions"),
        ("استخراج التواريخ", "Extract dates", "extractDates"),
        ("استخراج عناوين الشبكة", "Extract IP addresses", "extractIPs"),
        ("استخراج الكلمات العربية", "Extract Arabic words", "extractArabic"),
        ("استخراج الكلمات الإنجليزية", "Extract English words", "extractEnglish"),
        ("جمع الأرقام في النص", "Sum numbers in text", "sumNumbers"),
        ("متوسط الأرقام في النص", "Average numbers in text", "avgNumbers"),
        ("أكبر رقم في النص", "Largest number in text", "maxNumber"),
        ("أصغر رقم في النص", "Smallest number in text", "minNumber"),
        ("هل النص متناظر", "Palindrome check", "palindrome"),
        ("تنسيق البيانات المنظمة", "Format JSON", "jsonPretty"), ("ضغط البيانات المنظمة", "Minify JSON", "jsonMinify"),
        ("التحقق من البيانات المنظمة", "Validate JSON", "jsonValidate"),
        ("جدول إلى بيانات منظمة", "CSV to JSON", "csvToJson"), ("بيانات منظمة إلى جدول", "JSON to CSV", "jsonToCsv"),
        ("جدول مرتب الأعمدة", "Align CSV columns", "csvAlign"),
        ("نص إلى صفحة ويب", "Text to HTML", "textToHtml"), ("صفحة ويب إلى نص", "HTML to text", "htmlToText"),
        ("نص مزخرف إلى صفحة ويب", "Markdown to HTML", "mdToHtml"),
        ("صفحة ويب إلى نص مزخرف", "HTML to Markdown", "htmlToMd"),
        ("بيانات وصفية إلى بيانات منظمة", "XML to JSON", "xmlToJson"),
        ("بيانات منظمة إلى وصفية", "JSON to XML", "jsonToXml"),
        ("رابط صديق للبحث", "Slugify", "slug"),
        ("إزالة كلمات الوقف العربية", "Remove Arabic stop words", "removeStopAr"),
        ("إزالة كلمات الوقف الإنجليزية", "Remove English stop words", "removeStopEn"),
        ("الكلمات المفتاحية", "Keywords", "keywords"),
        ("كشف لغة النص", "Detect text language", "detectLang"),
        ("نسبة العربية والإنجليزية", "Arabic and English ratio", "langRatio"),
        ("تحليل المشاعر المعجمي", "Lexicon sentiment", "sentiment"),
        ("مستوى سهولة القراءة", "Readability level", "readability"),
        ("أخطاء المسافات قبل الترقيم", "Spacing before punctuation check", "punctSpacing"),
        ("تكرار الحروف", "Letter frequency", "letterFreq"),
        ("ترتيب الكلمات بتكرارها", "Words ranked by frequency", "wordRank"),
    ]

    static var textOps: [ToolDef] {
        ops.enumerated().map { i, op in
            tool("mega.text.\(i)", op.ar, op.en,
                 "نفّذ عملية \(op.ar) على نصك", "Run \(op.en) on your text",
                 family: "عمليات النصوص", familyEN: "Text operations",
                 preset: ["kind": "textOp", "mode": op.code])
        }
    }

    // MARK: عمليات بمعلمات مهيأة

    static var parameterized: [ToolDef] {
        var out: [ToolDef] = []
        let widths = [20, 30, 40, 50, 60, 70, 80, 90, 100, 120]
        for w in widths {
            out.append(tool("mega.wrap.\(w)", "لف النص عند \(w) حرفًا", "Wrap text at \(w) characters",
                            "قسّم الأسطر الطويلة عند حد \(w) حرفًا", "Wrap long lines at \(w) characters",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "wrap", "n": String(w)]))
        }
        for n in [10, 20, 30, 50, 80, 100, 150, 200, 280, 500, 1000] {
            out.append(tool("mega.truncate.\(n)", "اختصار النص إلى \(n) حرف", "Truncate text to \(n) characters",
                            "اقطع النص بعد \(n) حرف مع نقاط حذف", "Cut the text after \(n) characters",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "truncate", "n": String(n)]))
            out.append(tool("mega.firstwords.\(n)", "أول \(n) كلمة", "First \(n) words",
                            "خذ أول \(n) كلمة من النص", "Take the first \(n) words",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "firstWords", "n": String(n)]))
            out.append(tool("mega.lastwords.\(n)", "آخر \(n) كلمة", "Last \(n) words",
                            "خذ آخر \(n) كلمة من النص", "Take the last \(n) words",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "lastWords", "n": String(n)]))
        }
        for n in [2, 3, 4, 5, 6, 8, 10] {
            out.append(tool("mega.repeatline.\(n)", "تكرار كل سطر \(n) مرات", "Repeat each line \(n) times",
                            "كرر كل سطر \(n) مرات متتالية", "Repeat every line \(n) times",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "repeatLines", "n": String(n)]))
            out.append(tool("mega.chunks.\(n)", "تقسيم النص مجموعات \(n) كلمات", "Split text into \(n) word chunks",
                            "كل مجموعة \(n) كلمات في سطر", "Each chunk of \(n) words on its own line",
                            family: "تنسيق النصوص", familyEN: "Text formatting",
                            preset: ["kind": "textOp", "mode": "wordChunks", "n": String(n)]))
        }
        let numbering: [(ar: String, en: String, code: String)] = [
            ("ترقيم بنقطة", "Number with dot", "numDot"), ("ترقيم بقوس", "Number with bracket", "numBracket"),
            ("ترقيم بشرطة", "Number with dash", "numDash"), ("ترقيم عربي", "Arabic numbering", "numArabic"),
            ("نقاط دائرية", "Round bullets", "bulletRound"), ("نقاط مربعة", "Square bullets", "bulletSquare"),
            ("نقاط نجمية", "Star bullets", "bulletStar"), ("علامات صح", "Check marks", "bulletCheck"),
            ("أسهم قبل الأسطر", "Arrow bullets", "bulletArrow"), ("اقتباس مزدوج", "Double quotes", "quoteDouble"),
            ("اقتباس مفرد", "Single quotes", "quoteSingle"), ("أقواس معقوفة", "Curly brackets", "bracketCurly"),
            ("أقواس مربعة", "Square brackets", "bracketSquare"), ("مسافة بادئة مسافتان", "Indent two spaces", "indent2"),
            ("مسافة بادئة أربع", "Indent four spaces", "indent4"), ("مسافة بادئة ثمان", "Indent eight spaces", "indent8"),
            ("مسافة بادئة جدولة", "Indent with tab", "indentTab"),
        ]
        for (i, item) in numbering.enumerated() {
            out.append(tool("mega.linefmt.\(i)", item.ar, item.en,
                            "نسّق كل سطر بأسلوب \(item.ar)", "Format each line as \(item.en)",
                            family: "تنسيق الأسطر", familyEN: "Line formatting",
                            preset: ["kind": "textOp", "mode": item.code]))
        }
        // أنماط التسمية: كل زوج
        let naming: [(ar: String, en: String, code: String)] = [
            ("الجمل", "camelCase", "camel"), ("باسكال", "PascalCase", "pascal"),
            ("الثعبان", "snake_case", "snake"), ("الكباب", "kebab-case", "kebab"),
            ("الثابت", "CONSTANT_CASE", "constant"), ("العنواني", "Title Case", "title"),
            ("النقطي", "dot.case", "dot"), ("المسطح", "flatcase", "flat"),
        ]
        for (i, from) in naming.enumerated() {
            for (j, to) in naming.enumerated() where i != j {
                out.append(tool("mega.naming.\(i).\(j)",
                                "تسمية من نمط \(from.ar) إلى \(to.ar)",
                                "Naming from \(from.en) to \(to.en)",
                                "حوّل معرفًا أو عبارة من نمط \(from.ar) إلى \(to.ar)",
                                "Convert an identifier from \(from.en) to \(to.en)",
                                family: "أنماط التسمية", familyEN: "Naming styles",
                                preset: ["kind": "naming", "from": from.code, "to": to.code]))
            }
        }
        return out
    }

    // MARK: الترميز

    static var encodings: [ToolDef] {
        var out: [ToolDef] = []
        let modes: [(ar: String, en: String, code: String)] = [
            ("ترميز القاعدة أربعة وستين", "Base64 encode", "b64e"), ("فك القاعدة أربعة وستين", "Base64 decode", "b64d"),
            ("ترميز القاعدة الآمن للروابط", "Base64 URL encode", "b64ue"), ("فك القاعدة الآمن للروابط", "Base64 URL decode", "b64ud"),
            ("نص إلى ست عشري", "Text to hex", "hexe"), ("ست عشري إلى نص", "Hex to text", "hexd"),
            ("نص إلى ثنائي", "Text to binary", "bine"), ("ثنائي إلى نص", "Binary to text", "bind"),
            ("نص إلى ثماني", "Text to octal", "octe"), ("ثماني إلى نص", "Octal to text", "octd"),
            ("نص إلى عشري بايتات", "Text to decimal bytes", "dece"), ("عشري بايتات إلى نص", "Decimal bytes to text", "decd"),
            ("ترميز رابط", "URL encode", "urle"), ("فك ترميز رابط", "URL decode", "urld"),
            ("ترميز كيانات الويب", "HTML entities encode", "htmle"), ("فك كيانات الويب", "HTML entities decode", "htmld"),
            ("ترميز البيانات المنظمة", "JSON string escape", "jsone"), ("فك ترميز البيانات المنظمة", "JSON string unescape", "jsond"),
            ("مورس ترميز", "Morse encode", "morsee"), ("مورس فك", "Morse decode", "morsed"),
            ("عكس الأبجدية اللاتينية", "Atbash cipher", "atbash"), ("تدوير ثلاثة عشر", "ROT13", "rot13"),
            ("نقاط الترميز العالمي", "Unicode code points", "codepoints"),
            ("بايتات الترميز العالمي", "UTF-8 bytes", "utf8bytes"),
            ("ترميز البريد المقتبس", "Quoted printable encode", "qpe"),
            ("فك البريد المقتبس", "Quoted printable decode", "qpd"),
            ("ترميز جدول بفواصل", "CSV quote", "csve"), ("فك جدول بفواصل", "CSV unquote", "csvd"),
        ]
        for (i, mode) in modes.enumerated() {
            out.append(tool("mega.encode.\(i)", mode.ar, mode.en,
                            "نفّذ \(mode.ar) على نصك", "Run \(mode.en) on your text",
                            family: "الترميز والتشفير الخفيف", familyEN: "Encoding",
                            preset: ["kind": "encode", "mode": mode.code], icon: "lock.rectangle.stack.fill"))
        }
        for shift in 1...25 {
            out.append(tool("mega.caesar.e.\(shift)", "تشفير قيصر بإزاحة \(shift)", "Caesar cipher shift \(shift)",
                            "أزح الحروف اللاتينية \(shift) خطوة للأمام", "Shift Latin letters forward by \(shift)",
                            family: "الترميز والتشفير الخفيف", familyEN: "Encoding",
                            preset: ["kind": "encode", "mode": "caesar", "shift": String(shift)],
                            icon: "lock.rectangle.stack.fill"))
            out.append(tool("mega.caesar.d.\(shift)", "فك قيصر بإزاحة \(shift)", "Caesar decode shift \(shift)",
                            "أزح الحروف اللاتينية \(shift) خطوة للخلف", "Shift Latin letters back by \(shift)",
                            family: "الترميز والتشفير الخفيف", familyEN: "Encoding",
                            preset: ["kind": "encode", "mode": "caesar", "shift": String(-shift)],
                            icon: "lock.rectangle.stack.fill"))
        }
        return out
    }

    // MARK: البصمات

    static var hashes: [ToolDef] {
        var out: [ToolDef] = []
        let algos: [(ar: String, en: String, code: String)] = [
            ("بصمة الرسالة الخامسة", "MD5", "md5"), ("بصمة آمنة أولى", "SHA-1", "sha1"),
            ("بصمة آمنة مئتان وستة وخمسون", "SHA-256", "sha256"),
            ("بصمة آمنة ثلاثمائة وأربعة وثمانون", "SHA-384", "sha384"),
            ("بصمة آمنة خمسمائة واثنا عشر", "SHA-512", "sha512"),
            ("فحص التكرار الدوري", "CRC32", "crc32"), ("فحص أدلر", "Adler-32", "adler32"),
            ("بصمة إف إن في قصيرة", "FNV-1a 32", "fnv32"), ("بصمة إف إن في طويلة", "FNV-1a 64", "fnv64"),
            ("بصمة دي جي بي", "DJB2", "djb2"),
        ]
        let formats: [(ar: String, en: String, code: String)] = [
            ("ست عشري صغير", "lowercase hex", "hex"), ("ست عشري كبير", "uppercase hex", "HEX"),
            ("قاعدة أربعة وستين", "base64", "b64"), ("ست عشري مجمع", "grouped hex", "grouped"),
        ]
        for (i, algo) in algos.enumerated() {
            for (j, format) in formats.enumerated() {
                out.append(tool("mega.hash.\(i).\(j)",
                                "\(algo.ar) بصيغة \(format.ar)",
                                "\(algo.en) in \(format.en)",
                                "احسب بصمة نصك بخوارزمية \(algo.ar)",
                                "Hash your text with \(algo.en)",
                                family: "بصمات النصوص", familyEN: "Text hashes",
                                preset: ["kind": "hashText", "algo": algo.code, "format": format.code],
                                icon: "fingerprint"))
            }
        }
        for (i, algo) in algos.prefix(5).enumerated() {
            out.append(tool("mega.hmac.\(i)",
                            "بصمة موقعة بمفتاح \(algo.ar)",
                            "HMAC with \(algo.en)",
                            "احسب بصمة موقعة بمفتاح تدخله",
                            "Compute a keyed hash with your key",
                            family: "بصمات النصوص", familyEN: "Text hashes",
                            preset: ["kind": "hashText", "algo": algo.code, "format": "hex", "hmac": "1"],
                            params: [M.txt("key", "المفتاح", "Key")], icon: "key.fill"))
        }
        return out
    }

    // MARK: الفاحصات

    static var validators: [ToolDef] {
        let kinds: [(ar: String, en: String, code: String)] = [
            ("فحص بريد إلكتروني", "Validate email", "email"), ("فحص رابط", "Validate URL", "url"),
            ("فحص عنوان شبكة رابع", "Validate IPv4", "ipv4"), ("فحص عنوان شبكة سادس", "Validate IPv6", "ipv6"),
            ("فحص رقم حساب دولي", "Validate IBAN", "iban"), ("فحص بطاقة ائتمان", "Validate card number", "luhn"),
            ("فحص رقم كتاب دولي", "Validate ISBN", "isbn"), ("فحص رقم دورية دولي", "Validate ISSN", "issn"),
            ("فحص رقم جوال سعودي", "Validate Saudi mobile", "saudiMobile"),
            ("فحص رمز لون", "Validate hex color", "hexcolor"), ("فحص معرف فريد", "Validate UUID", "uuid"),
            ("فحص تاريخ", "Validate date", "date"), ("فحص إحداثيات", "Validate coordinates", "coords"),
            ("فحص عنوان جهاز شبكي", "Validate MAC address", "mac"),
            ("فحص إصدار برمجي", "Validate semantic version", "semver"),
            ("قوة كلمة المرور", "Password strength", "passwordStrength"),
            ("فحص بيانات منظمة", "Validate JSON structure", "json"),
            ("فحص بيانات وصفية", "Validate XML structure", "xml"),
            ("فحص جدول بفواصل", "Validate CSV structure", "csv"),
            ("فحص رقم هاتف دولي", "Validate international phone", "phone"),
            ("فحص رمز بريدي سعودي", "Validate Saudi postal code", "saudiPostal"),
            ("فحص سجل تجاري سعودي", "Validate Saudi commercial register", "saudiCR"),
            ("فحص هوية سعودية", "Validate Saudi national ID format", "saudiID"),
            ("فحص إقامة سعودية", "Validate Saudi residency format", "saudiIqama"),
            ("فحص باركود منتج", "Validate product barcode", "ean"),
            ("فحص اسم نطاق", "Validate domain name", "domain"),
            ("فحص وقت", "Validate time", "time"), ("فحص نسبة مئوية", "Validate percentage", "percent"),
        ]
        return kinds.enumerated().map { i, item in
            tool("mega.validate.\(i)", item.ar, item.en,
                 "تحقق من صحة القيمة واشرح النتيجة", "Check the value and explain the result",
                 family: "الفاحصات", familyEN: "Validators",
                 preset: ["kind": "validate", "mode": item.code], icon: "checkmark.seal.fill")
        }
    }

    // MARK: المولدات

    static var generators: [ToolDef] {
        var out: [ToolDef] = []
        let charsets: [(ar: String, en: String, code: String)] = [
            ("حروف وأرقام ورموز", "letters digits symbols", "all"), ("حروف وأرقام", "letters and digits", "alnum"),
            ("حروف فقط", "letters only", "letters"), ("حروف صغيرة وأرقام", "lowercase and digits", "lowerDigits"),
            ("أرقام فقط", "digits only", "digits"), ("حروف كبيرة وأرقام", "uppercase and digits", "upperDigits"),
        ]
        for length in [6, 8, 10, 12, 14, 16, 20, 24, 32, 48, 64] {
            for (j, charset) in charsets.enumerated() {
                out.append(tool("mega.password.\(length).\(j)",
                                "كلمة مرور طولها \(length) من \(charset.ar)",
                                "Password length \(length) with \(charset.en)",
                                "ولّد خمس كلمات مرور قوية بهذا الطول والتكوين",
                                "Generate five strong passwords with this length and set",
                                family: "مولدات كلمات المرور", familyEN: "Password generators",
                                preset: ["kind": "generate", "mode": "password",
                                         "length": String(length), "charset": charset.code],
                                input: .none, icon: "key.fill", cat: .quick))
            }
        }
        for length in 4...10 {
            out.append(tool("mega.pin.\(length)", "رقم سري من \(length) خانات", "PIN of \(length) digits",
                            "ولّد عشرة أرقام سرية عشوائية", "Generate ten random PIN codes",
                            family: "المولدات", familyEN: "Generators",
                            preset: ["kind": "generate", "mode": "pin", "length": String(length)],
                            input: .none, icon: "number.circle.fill", cat: .quick))
        }
        for words in [3, 4, 5, 6, 7, 8] {
            out.append(tool("mega.passphrase.\(words)", "عبارة مرور من \(words) كلمات",
                            "Passphrase of \(words) words",
                            "ولّد عبارات مرور سهلة الحفظ من قاموس عربي وإنجليزي",
                            "Generate memorable passphrases",
                            family: "مولدات كلمات المرور", familyEN: "Password generators",
                            preset: ["kind": "generate", "mode": "passphrase", "length": String(words)],
                            input: .none, icon: "text.book.closed.fill", cat: .quick))
        }
        let uuidFormats: [(ar: String, en: String, code: String)] = [
            ("قياسي", "standard", "std"), ("أحرف كبيرة", "uppercase", "upper"),
            ("دون شرطات", "without dashes", "nodash"), ("بأقواس", "with braces", "braces"),
        ]
        for (i, format) in uuidFormats.enumerated() {
            for count in [1, 5, 10, 25, 50, 100] {
                out.append(tool("mega.uuid.\(i).\(count)",
                                "معرفات فريدة \(format.ar) عددها \(count)",
                                "\(count) unique IDs \(format.en)",
                                "ولّد معرفات فريدة بصيغة \(format.ar)",
                                "Generate unique IDs in \(format.en) format",
                                family: "المولدات", familyEN: "Generators",
                                preset: ["kind": "generate", "mode": "uuid",
                                         "format": format.code, "count": String(count)],
                                input: .none, icon: "number.square.fill", cat: .quick))
            }
        }
        for sides in [4, 6, 8, 10, 12, 20, 100] {
            for count in [1, 2, 3, 5] {
                out.append(tool("mega.dice.\(sides).\(count)",
                                "رمي \(count) نرد ذي \(sides) وجوه",
                                "Roll \(count) dice with \(sides) sides",
                                "ارم النرد واعرض النتائج والمجموع", "Roll the dice and show the total",
                                family: "المولدات", familyEN: "Generators",
                                preset: ["kind": "generate", "mode": "dice",
                                         "sides": String(sides), "count": String(count)],
                                input: .none, icon: "dice.fill", cat: .quick))
            }
        }
        for flips in [1, 3, 5, 10, 20, 50, 100] {
            out.append(tool("mega.coin.\(flips)", "رمي عملة \(flips) مرة", "Flip a coin \(flips) times",
                            "اعرض الوجه والظهر وعدد كل منهما", "Show heads and tails counts",
                            family: "المولدات", familyEN: "Generators",
                            preset: ["kind": "generate", "mode": "coin", "count": String(flips)],
                            input: .none, icon: "circle.circle.fill", cat: .quick))
        }
        let ranges: [(Int, Int)] = [(1, 10), (1, 100), (1, 1000), (0, 1), (1, 6), (1, 49), (1, 59),
                                    (10, 99), (100, 999), (1000, 9999), (1, 1000000), (-100, 100)]
        for (i, range) in ranges.enumerated() {
            for count in [1, 5, 10, 20] {
                out.append(tool("mega.random.\(i).\(count)",
                                "أرقام عشوائية بين \(range.0) و\(range.1) عددها \(count)",
                                "\(count) random numbers between \(range.0) and \(range.1)",
                                "ولّد أرقامًا عشوائية ضمن النطاق", "Generate random numbers in the range",
                                family: "المولدات", familyEN: "Generators",
                                preset: ["kind": "generate", "mode": "random",
                                         "min": String(range.0), "max": String(range.1),
                                         "count": String(count)],
                                input: .none, icon: "shuffle.circle.fill", cat: .quick))
            }
        }
        for paragraphs in [1, 2, 3, 5, 10] {
            out.append(tool("mega.lorem.ar.\(paragraphs)",
                            "نص تجريبي عربي من \(paragraphs) فقرات",
                            "Arabic placeholder text with \(paragraphs) paragraphs",
                            "ولّد نصًا عربيًا تجريبيًا للتصميم والاختبار",
                            "Generate Arabic placeholder text",
                            family: "المولدات", familyEN: "Generators",
                            preset: ["kind": "generate", "mode": "loremAr", "count": String(paragraphs)],
                            input: .none, icon: "doc.plaintext.fill", cat: .quick))
            out.append(tool("mega.lorem.en.\(paragraphs)",
                            "نص تجريبي إنجليزي من \(paragraphs) فقرات",
                            "English placeholder text with \(paragraphs) paragraphs",
                            "ولّد نصًا إنجليزيًا تجريبيًا للتصميم والاختبار",
                            "Generate English placeholder text",
                            family: "المولدات", familyEN: "Generators",
                            preset: ["kind": "generate", "mode": "loremEn", "count": String(paragraphs)],
                            input: .none, icon: "doc.plaintext.fill", cat: .quick))
        }
        // رموز الاستجابة بأنواع محتوى ومستويات تصحيح
        let qrTypes: [(ar: String, en: String, code: String, hintAr: String, hintEn: String)] = [
            ("نص حر", "plain text", "text", "اكتب النص", "Type the text"),
            ("رابط", "link", "url", "اكتب الرابط كاملًا", "Type the full link"),
            ("شبكة لاسلكية", "Wi-Fi network", "wifi", "اسم الشبكة ثم كلمة المرور في سطرين", "Network name then password on two lines"),
            ("جهة اتصال", "contact card", "vcard", "الاسم ثم الجوال ثم البريد في أسطر", "Name then phone then email on lines"),
            ("رسالة نصية", "text message", "sms", "الرقم ثم نص الرسالة في سطرين", "Number then message on two lines"),
            ("بريد إلكتروني", "email", "email", "البريد ثم العنوان ثم النص في أسطر", "Email then subject then body on lines"),
            ("اتصال هاتفي", "phone call", "tel", "اكتب رقم الهاتف", "Type the phone number"),
            ("موقع جغرافي", "geographic location", "geo", "خط العرض ثم خط الطول في سطرين", "Latitude then longitude on two lines"),
            ("حدث تقويم", "calendar event", "event", "العنوان ثم البداية ثم النهاية في أسطر", "Title then start then end on lines"),
            ("واتساب", "WhatsApp chat", "whatsapp", "الرقم الدولي ثم الرسالة في سطرين", "International number then message on two lines"),
        ]
        let corrections: [(ar: String, en: String, code: String)] = [
            ("تصحيح خفيف", "low correction", "L"), ("تصحيح متوسط", "medium correction", "M"),
            ("تصحيح عال", "high correction", "Q"), ("تصحيح أقصى", "maximum correction", "H"),
        ]
        for (i, type) in qrTypes.enumerated() {
            for (j, correction) in corrections.enumerated() {
                out.append(tool("mega.qr.\(i).\(j)",
                                "رمز استجابة \(type.ar) مع \(correction.ar)",
                                "QR code for \(type.en) with \(correction.en)",
                                type.hintAr, type.hintEn,
                                family: "رموز الاستجابة", familyEN: "QR codes",
                                preset: ["kind": "qr", "type": type.code, "correction": correction.code],
                                icon: "qrcode", cat: .quick))
            }
        }
        let codeTypes: [(ar: String, en: String, code: String)] = [
            ("رمز استجابة سريعة", "QR code", "qr"), ("رمز أزتك", "Aztec code", "aztec"),
            ("رمز ملف محمول", "PDF417 code", "pdf417"), ("باركود خطي", "Code 128 barcode", "code128"),
        ]
        for (i, type) in codeTypes.enumerated() {
            for size in [256, 512, 1024, 2048] {
                out.append(tool("mega.code.\(i).\(size)",
                                "\(type.ar) بمقاس \(size)",
                                "\(type.en) at size \(size)",
                                "أنشئ الرمز من نصك بالمقاس المطلوب",
                                "Create the code from your text at this size",
                                family: "الرموز والباركود", familyEN: "Codes and barcodes",
                                preset: ["kind": "code", "type": type.code, "size": String(size)],
                                icon: "barcode", cat: .quick))
            }
        }
        return out
    }
}
