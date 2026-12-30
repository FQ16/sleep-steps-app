import Foundation

/// عائلات ذكاء ENE: محلي على الجهاز بالكامل، واختياري عبر كمبيوتر المستخدم
enum MegaCatalogAI {
    typealias M = MegaCatalog

    static let all: [ToolDef] = localText + localFile + library + pcTools

    static func ai(_ id: String, _ ar: String, _ en: String, _ summary: String, _ summaryEN: String,
                   family: String, familyEN: String, preset: [String: String],
                   input: InputKind = .text, params: [ParamDef] = [], icon: String = "sparkles",
                   mode: String = "device", note: String = "") -> ToolDef {
        M.mk(id, ar, en, .ai, icon, summary, summaryEN, input,
             family: family, familyEN: familyEN, params: params, preset: preset,
             tags: ["ذكاء", "ENE", "AI"], aiMode: mode,
             note: note.isEmpty
                ? (mode == "pc"
                    ? "يعمل عبر نموذج كمبيوترك الذي تربطه بنفسك، ولا يرسل شيئًا إلا عند ضغطك التنفيذ."
                    : "يعمل على جهازك بالكامل، ولا يغادر نصك الهاتف.")
                : note)
    }

    // MARK: ذكاء نصي محلي استخلاصي

    static var localText: [ToolDef] {
        var out: [ToolDef] = []
        let ratios = [10, 20, 30, 40, 50, 70]
        let styles: [(ar: String, en: String, code: String)] = [
            ("فقرة واحدة", "one paragraph", "paragraph"), ("نقاط رئيسية", "key points", "points"),
            ("عناوين وأقسام", "headings and sections", "outline"), ("سؤال وجواب", "question and answer", "qa"),
        ]
        for ratio in ratios {
            for (j, style) in styles.enumerated() {
                out.append(ai("mega.ai.summary.\(ratio).\(j)",
                              "تلخيص بنسبة \(ratio) بالمئة بأسلوب \(style.ar)",
                              "Summarize to \(ratio) percent as \(style.en)",
                              "لخّص نصك أو محاضرتك استخلاصيًا على الجهاز",
                              "Summarize your text extractively on device",
                              family: "تلخيص ذكي محلي", familyEN: "Local smart summary",
                              preset: ["kind": "aiText", "op": "summarize",
                                       "ratio": String(ratio), "style": style.code]))
            }
        }
        for count in [3, 5, 7, 10, 15, 20] {
            out.append(ai("mega.ai.keypoints.\(count)",
                          "استخراج \(count) نقاط رئيسية", "Extract \(count) key points",
                          "اسحب أهم الجمل مرتبة بالأهمية", "Pull the most important sentences",
                          family: "استخراج ذكي محلي", familyEN: "Local smart extraction",
                          preset: ["kind": "aiText", "op": "keypoints", "count": String(count)]))
            out.append(ai("mega.ai.keywords.\(count)",
                          "استخراج \(count) كلمات مفتاحية ذكية", "Extract \(count) smart keywords",
                          "رتّب الكلمات المفتاحية بأهميتها في النص", "Rank keywords by importance",
                          family: "استخراج ذكي محلي", familyEN: "Local smart extraction",
                          preset: ["kind": "aiText", "op": "keywords", "count": String(count)]))
            out.append(ai("mega.ai.flashcards.\(count)",
                          "بطاقات مذاكرة عددها \(count)", "\(count) study flashcards",
                          "حوّل التعاريف والنقاط إلى بطاقات سؤال وجواب",
                          "Turn definitions and points into flashcards",
                          family: "مذاكرة ذكية محلية", familyEN: "Local smart study",
                          preset: ["kind": "aiText", "op": "flashcards", "count": String(count)],
                          icon: "rectangle.stack.fill"))
        }
        let questionTypes: [(ar: String, en: String, code: String)] = [
            ("اختيار من متعدد", "multiple choice", "mcq"), ("صح أو خطأ", "true or false", "truefalse"),
            ("أكمل الفراغ", "fill in the blank", "fill"), ("أسئلة قصيرة", "short answer", "short"),
            ("مختلطة", "mixed", "mixed"),
        ]
        for (i, type) in questionTypes.enumerated() {
            for count in [5, 10, 15, 20, 30] {
                out.append(ai("mega.ai.questions.\(i).\(count)",
                              "أسئلة \(type.ar) عددها \(count) من نصك",
                              "\(count) \(type.en) questions from your text",
                              "ولّد أسئلة اختبار من محتوى محاضرتك مع الإجابات",
                              "Generate exam questions from your content with answers",
                              family: "مذاكرة ذكية محلية", familyEN: "Local smart study",
                              preset: ["kind": "aiText", "op": "questions",
                                       "type": type.code, "count": String(count)],
                              icon: "questionmark.circle.fill"))
            }
        }
        let singles: [(ar: String, en: String, op: String, icon: String)] = [
            ("استخراج التعاريف", "Extract definitions", "definitions", "text.book.closed.fill"),
            ("استخراج التواريخ والأحداث", "Extract dates and events", "events", "calendar"),
            ("استخراج الأسماء والأماكن", "Extract names and places", "entities", "person.text.rectangle.fill"),
            ("خطة مذاكرة من المحتوى", "Study plan from content", "studyPlan", "list.clipboard.fill"),
            ("عناوين مقترحة للنص", "Suggested titles", "titles", "textformat.size.larger"),
            ("مخطط هيكلي للنص", "Text outline", "outline", "list.bullet.indent"),
            ("تصنيف موضوع النص", "Classify text topic", "classify", "tag.fill"),
            ("كشف تكرار المعنى", "Detect repeated meaning", "repeatedMeaning", "doc.on.doc.fill"),
            ("أسئلة متوقعة للمناقشة", "Expected discussion questions", "discussion", "bubble.left.and.bubble.right.fill"),
            ("ملخص تنفيذي", "Executive summary", "executive", "briefcase.fill"),
            ("شرح المصطلحات الصعبة", "Explain hard terms", "glossary", "character.book.closed.fill"),
            ("تحويل إلى نقاط عمل", "Turn into action items", "actions", "checklist"),
        ]
        for (i, item) in singles.enumerated() {
            out.append(ai("mega.ai.single.\(i)", item.ar, item.en,
                          "نفّذ \(item.ar) على نصك محليًا", "Run \(item.en.lowercased()) locally",
                          family: "ذكاء نصي محلي", familyEN: "Local text intelligence",
                          preset: ["kind": "aiText", "op": item.op], icon: item.icon))
        }
        for level in 1...4 {
            out.append(ai("mega.ai.simplify.\(level)",
                          "شرح مبسط مستوى \(level)", "Simple explanation level \(level)",
                          "بسّط الجمل الطويلة واشرح المصطلحات بمستوى \(level)",
                          "Simplify long sentences at level \(level)",
                          family: "ذكاء نصي محلي", familyEN: "Local text intelligence",
                          preset: ["kind": "aiText", "op": "simplify", "level": String(level)],
                          icon: "lightbulb.fill"))
        }
        let rewrites: [(ar: String, en: String, code: String)] = [
            ("رسمي", "formal", "formal"), ("مختصر", "concise", "concise"),
            ("نقاط", "bullets", "bullets"), ("فقرات مرتبة", "tidy paragraphs", "paragraphs"),
            ("مهذب للمراسلات", "polite for messages", "polite"), ("أكاديمي", "academic", "academic"),
        ]
        for (i, style) in rewrites.enumerated() {
            out.append(ai("mega.ai.rewriteLocal.\(i)",
                          "إعادة صياغة محلية بأسلوب \(style.ar)",
                          "Local rewrite in \(style.en) style",
                          "أعد صياغة ميكانيكية محلية ومراجعة لغوية أساسية، والصياغة الكاملة عبر كمبيوترك",
                          "Mechanical local rewrite with basic proofreading",
                          family: "ذكاء نصي محلي", familyEN: "Local text intelligence",
                          preset: ["kind": "aiText", "op": "rewrite", "style": style.code],
                          icon: "pencil.and.scribble"))
        }
        let proof: [(ar: String, en: String, code: String)] = [
            ("مسافات وترقيم", "spacing and punctuation", "spacing"),
            ("همزات وتاء مربوطة", "Arabic spelling marks", "arabic"),
            ("تكرار كلمات", "repeated words", "repeated"),
            ("جمل طويلة جدًا", "overly long sentences", "longSentences"),
            ("فحص شامل", "full check", "full"),
        ]
        for (i, check) in proof.enumerated() {
            out.append(ai("mega.ai.proof.\(i)",
                          "تصحيح ومراجعة: \(check.ar)", "Proofread: \(check.en)",
                          "افحص نصك واعرض الملاحظات مع نسخة مصححة",
                          "Check your text and show a corrected copy",
                          family: "ذكاء نصي محلي", familyEN: "Local text intelligence",
                          preset: ["kind": "aiText", "op": "proofread", "check": check.code],
                          icon: "checkmark.bubble.fill"))
        }
        // ترجمة قاموسية محلية محدودة موسومة بصدق
        let directions: [(ar: String, en: String, code: String)] = [
            ("من العربية إلى الإنجليزية", "Arabic to English", "ar-en"),
            ("من الإنجليزية إلى العربية", "English to Arabic", "en-ar"),
        ]
        for (i, dir) in directions.enumerated() {
            out.append(ai("mega.ai.glossary.\(i)",
                          "ترجمة قاموسية محلية \(dir.ar)",
                          "Local dictionary translation \(dir.en)",
                          "ترجمة كلمة بكلمة من قاموس مدمج للكلمات الشائعة، والترجمة الكاملة عبر كمبيوترك",
                          "Word by word translation from a built-in common dictionary",
                          family: "ذكاء نصي محلي", familyEN: "Local text intelligence",
                          preset: ["kind": "aiText", "op": "glossaryTranslate", "dir": dir.code],
                          icon: "character.bubble.fill"))
        }
        out.append(ai("mega.ai.chatDocText",
                      "اسأل عن نصك", "Ask about your text",
                      "الصق نصًا واكتب سؤالك في الخيارات، ونجيب من داخل النص نفسه",
                      "Paste text and ask a question answered from the text itself",
                      family: "محادثة ذكية محلية", familyEN: "Local smart chat",
                      preset: ["kind": "aiText", "op": "chatDoc"],
                      params: [M.txt("question", "سؤالك", "Your question")],
                      icon: "bubble.left.and.text.bubble.right.fill"))
        return out
    }

    // MARK: ذكاء ملفات محلي

    static var localFile: [ToolDef] {
        var out: [ToolDef] = []
        let docOps: [(ar: String, en: String, op: String)] = [
            ("تلخيص مستند", "Summarize document", "summarize"),
            ("نقاط رئيسية من مستند", "Key points from document", "keypoints"),
            ("تعاريف من مستند", "Definitions from document", "definitions"),
            ("أسئلة اختبار من مستند", "Exam questions from document", "questions"),
            ("بطاقات مذاكرة من مستند", "Flashcards from document", "flashcards"),
            ("شرح مبسط لمستند", "Simplify document", "simplify"),
            ("تصنيف مستند", "Classify document", "classify"),
            ("عنوان ذكي لمستند", "Smart document title", "titles"),
            ("خطة مذاكرة من مستند", "Study plan from document", "studyPlan"),
            ("مخطط مستند", "Document outline", "outline"),
        ]
        for (i, op) in docOps.enumerated() {
            out.append(ai("mega.ai.doc.\(i)", op.ar, op.en,
                          "اقرأ نص المستند ونفّذ \(op.ar) على الجهاز",
                          "Read the document and run \(op.en.lowercased()) on device",
                          family: "ذكاء المستندات المحلي", familyEN: "Local document intelligence",
                          preset: ["kind": "aiFile", "op": op.op], input: .onePDF,
                          icon: "doc.text.magnifyingglass"))
        }
        out.append(ai("mega.ai.docChat",
                      "محادثة عن المستند المفتوح", "Chat about the open document",
                      "اسأل سؤالًا ونجيب من صفحات المستند مع ذكر الصفحة",
                      "Ask a question answered from the document pages",
                      family: "محادثة ذكية محلية", familyEN: "Local smart chat",
                      preset: ["kind": "aiFile", "op": "chatDoc"], input: .onePDF,
                      params: [M.txt("question", "سؤالك", "Your question")],
                      icon: "bubble.left.and.text.bubble.right.fill"))
        let imageOps: [(ar: String, en: String, op: String, icon: String)] = [
            ("قراءة نص الصورة وتنظيمه", "Read and organize image text", "ocrOrganize", "text.viewfinder"),
            ("تلخيص نص الصورة", "Summarize image text", "ocrSummary", "text.viewfinder"),
            ("أسئلة من صورة محاضرة", "Questions from a lecture image", "ocrQuestions", "questionmark.circle.fill"),
            ("إزالة خلفية الصورة", "Remove image background", "bgRemove", "person.crop.rectangle.fill"),
            ("وصف محتوى الصورة", "Describe image content", "classifyImage", "eye.fill"),
            ("عد الوجوه دون تعريف", "Count faces without identification", "faceCount", "face.smiling"),
            ("كشف المستطيلات والمستندات", "Detect rectangles and documents", "rectangles", "rectangle.dashed"),
            ("تحسين مسح مستند", "Enhance document scan", "scanEnhance", "doc.viewfinder.fill"),
        ]
        for (i, op) in imageOps.enumerated() {
            out.append(ai("mega.ai.image.\(i)", op.ar, op.en,
                          "نفّذ \(op.ar) بقدرات الجهاز المحلية",
                          "Run \(op.en.lowercased()) with on-device capabilities",
                          family: "ذكاء الصور المحلي", familyEN: "Local image intelligence",
                          preset: ["kind": "aiFile", "op": op.op], input: .oneImage, icon: op.icon))
        }
        for strength in [1, 2, 3] {
            out.append(ai("mega.ai.scanEnhance.\(strength)",
                          "تحسين مسح بقوة \(strength)", "Scan enhancement strength \(strength)",
                          "نظّف الخلفية وارفع التباين والحدة بقوة \(strength)",
                          "Clean background and boost contrast at strength \(strength)",
                          family: "ذكاء الصور المحلي", familyEN: "Local image intelligence",
                          preset: ["kind": "aiFile", "op": "scanEnhance", "strength": String(strength)],
                          input: .oneImage, icon: "doc.viewfinder.fill"))
        }
        let audioOps: [(ar: String, en: String, op: String, input: InputKind)] = [
            ("تفريغ صوت إلى نص", "Transcribe audio to text", "transcribe", .oneAudio),
            ("تفريغ صوت وتلخيصه", "Transcribe and summarize audio", "transcribeSummary", .oneAudio),
            ("نقاط رئيسية من تسجيل", "Key points from recording", "transcribePoints", .oneAudio),
            ("أسئلة من محاضرة صوتية", "Questions from audio lecture", "transcribeQuestions", .oneAudio),
            ("تفريغ مقطع إلى نص", "Transcribe video to text", "transcribe", .oneVideo),
            ("تفريغ مقطع وتلخيصه", "Transcribe and summarize video", "transcribeSummary", .oneVideo),
        ]
        for (i, op) in audioOps.enumerated() {
            out.append(ai("mega.ai.audio.\(i)", op.ar, op.en,
                          "فرّغ الكلام على الجهاز ثم عالجه ذكيًا",
                          "Transcribe speech on device then process it",
                          family: "ذكاء الصوت المحلي", familyEN: "Local audio intelligence",
                          preset: ["kind": "aiFile", "op": op.op], input: op.input,
                          icon: "waveform.badge.mic"))
        }
        return out
    }

    // MARK: ذكاء المكتبة

    static var library: [ToolDef] {
        var out: [ToolDef] = []
        let ops: [(ar: String, en: String, op: String, icon: String)] = [
            ("بحث دلالي في المكتبة", "Semantic library search", "semanticSearch", "magnifyingglass.circle.fill"),
            ("تصنيف ملفات المكتبة ذكيًا", "Smart library classification", "classifyLibrary", "folder.badge.gearshape"),
            ("اقتراح أسماء ذكية للملفات", "Smart file name suggestions", "smartNames", "pencil.and.list.clipboard"),
            ("كشف المكررات بالمعنى", "Detect meaning duplicates", "meaningDup", "doc.on.doc.fill"),
            ("تنظيم المكتبة في مجلدات مقترحة", "Organize library into suggested folders", "organize", "folder.fill.badge.plus"),
            ("ملخص مكتبتك", "Your library summary", "librarySummary", "books.vertical.fill"),
            ("ملفات بلا اسم واضح", "Files with unclear names", "unclearNames", "questionmark.folder.fill"),
            ("أكبر المواضيع في مكتبتك", "Top topics in your library", "topics", "chart.pie.fill"),
        ]
        for (i, op) in ops.enumerated() {
            out.append(ai("mega.ai.library.\(i)", op.ar, op.en,
                          "حلّل مكتبة التطبيق على الجهاز دون رفع أي ملف",
                          "Analyze the app library on device without uploading",
                          family: "ذكاء المكتبة المحلي", familyEN: "Local library intelligence",
                          preset: ["kind": "aiLibrary", "op": op.op], input: .none,
                          params: op.op == "semanticSearch"
                            ? [M.txt("question", "ابحث بالمعنى", "Search by meaning")] : [],
                          icon: op.icon))
        }
        for threshold in [50, 60, 70, 80, 90] {
            out.append(ai("mega.ai.meaningDup.\(threshold)",
                          "مكررات بالمعنى بتشابه \(threshold) بالمئة",
                          "Meaning duplicates at \(threshold) percent similarity",
                          "قارن معنى النصوص والمستندات في مكتبتك",
                          "Compare document meaning across your library",
                          family: "ذكاء المكتبة المحلي", familyEN: "Local library intelligence",
                          preset: ["kind": "aiLibrary", "op": "meaningDup", "threshold": String(threshold)],
                          input: .none, icon: "doc.on.doc.fill"))
        }
        return out
    }

    // MARK: نموذج كمبيوتر المستخدم الاختياري

    static let languages: [(ar: String, en: String, code: String)] = [
        ("العربية", "Arabic", "Arabic"), ("الإنجليزية", "English", "English"),
        ("الفرنسية", "French", "French"), ("الألمانية", "German", "German"),
        ("الإسبانية", "Spanish", "Spanish"), ("التركية", "Turkish", "Turkish"),
        ("الأردية", "Urdu", "Urdu"), ("الهندية", "Hindi", "Hindi"),
        ("الصينية", "Chinese", "Chinese"), ("اليابانية", "Japanese", "Japanese"),
        ("الكورية", "Korean", "Korean"), ("الروسية", "Russian", "Russian"),
        ("البرتغالية", "Portuguese", "Portuguese"), ("الإيطالية", "Italian", "Italian"),
        ("الهولندية", "Dutch", "Dutch"), ("الفارسية", "Persian", "Persian"),
        ("الإندونيسية", "Indonesian", "Indonesian"), ("الماليزية", "Malay", "Malay"),
    ]

    static var pcTools: [ToolDef] {
        var out: [ToolDef] = []
        for (i, from) in languages.enumerated() {
            for (j, to) in languages.enumerated() where i != j {
                out.append(ai("mega.ai.translate.\(i).\(j)",
                              "ترجمة كاملة من \(from.ar) إلى \(to.ar)",
                              "Full translation from \(from.en) to \(to.en)",
                              "ترجم نصك ترجمة كاملة عبر نموذج كمبيوترك",
                              "Translate your text fully through your computer model",
                              family: "ترجمة عبر كمبيوترك", familyEN: "Translation via your computer",
                              preset: ["kind": "aiPC", "op": "translate",
                                       "from": from.code, "to": to.code],
                              icon: "character.bubble.fill", mode: "pc"))
            }
        }
        let personas: [(ar: String, en: String, code: String)] = [
            ("مساعد عام", "general assistant", "general"), ("معلم صبور", "patient teacher", "teacher"),
            ("محرر لغوي", "language editor", "editor"), ("مستشار أعمال", "business advisor", "business"),
            ("مبرمج", "programmer", "coder"), ("كاتب إبداعي", "creative writer", "writer"),
            ("محلل بيانات", "data analyst", "analyst"), ("مترجم محترف", "professional translator", "translator"),
            ("مدرب مذاكرة", "study coach", "coach"), ("مساعد بحث", "research assistant", "researcher"),
            ("مخطط مشاريع", "project planner", "planner"), ("مراجع قانوني عام", "general legal reviewer", "legal"),
        ]
        for (i, persona) in personas.enumerated() {
            out.append(ai("mega.ai.chat.\(i)",
                          "محادثة ENE بصفة \(persona.ar)",
                          "Chat with ENE as a \(persona.en)",
                          "تحدث مع نموذج كمبيوترك بصفة \(persona.ar)",
                          "Chat with your computer model as a \(persona.en)",
                          family: "محادثة عبر كمبيوترك", familyEN: "Chat via your computer",
                          preset: ["kind": "aiPC", "op": "chat", "persona": persona.code],
                          icon: "bubble.left.and.bubble.right.fill", mode: "pc"))
        }
        let pcOps: [(ar: String, en: String, op: String, style: String)] = [
            ("إعادة صياغة كاملة رسمية", "Full formal rewrite", "rewrite", "formal"),
            ("إعادة صياغة كاملة مبسطة", "Full simple rewrite", "rewrite", "simple"),
            ("إعادة صياغة كاملة أكاديمية", "Full academic rewrite", "rewrite", "academic"),
            ("إعادة صياغة كاملة تسويقية", "Full marketing rewrite", "rewrite", "marketing"),
            ("إعادة صياغة كاملة قصصية", "Full storytelling rewrite", "rewrite", "story"),
            ("تصحيح لغوي كامل", "Full proofreading", "proofread", "full"),
            ("تلخيص ذكي كامل", "Full smart summary", "summarize", "smart"),
            ("شرح مبسط كامل", "Full simple explanation", "explain", "simple"),
            ("شرح معمق", "Deep explanation", "explain", "deep"),
            ("شرح لطفل", "Explain like a child", "explain", "child"),
            ("أسئلة اختبار ذكية كاملة", "Full smart exam questions", "questions", "smart"),
            ("خطة عمل من فكرة", "Action plan from an idea", "plan", "action"),
            ("بريد إلكتروني احترافي", "Professional email draft", "email", "professional"),
            ("رسالة رسمية", "Formal letter draft", "letter", "formal"),
            ("سيرة ذاتية من نقاط", "Resume from bullet points", "resume", "standard"),
            ("وصف منتج", "Product description", "product", "standard"),
            ("تحليل نقاط قوة وضعف", "Strengths and weaknesses analysis", "swot", "standard"),
            ("مقارنة خيارات", "Compare options", "compare", "standard"),
        ]
        for (i, op) in pcOps.enumerated() {
            out.append(ai("mega.ai.pcop.\(i)", op.ar, op.en,
                          "نفّذ \(op.ar) عبر نموذج كمبيوترك",
                          "Run \(op.en.lowercased()) through your computer model",
                          family: "ذكاء كامل عبر كمبيوترك", familyEN: "Full intelligence via your computer",
                          preset: ["kind": "aiPC", "op": op.op, "style": op.style],
                          icon: "desktopcomputer", mode: "pc"))
        }
        // محادثة عن مستند عبر النموذج
        out.append(ai("mega.ai.pcDocChat",
                      "محادثة كاملة عن مستند عبر كمبيوترك",
                      "Full document chat via your computer",
                      "نرسل نص المستند وسؤالك إلى نموذج كمبيوترك فقط عند ضغطك التنفيذ",
                      "Send document text and your question only to your computer model",
                      family: "محادثة عبر كمبيوترك", familyEN: "Chat via your computer",
                      preset: ["kind": "aiPC", "op": "docChat"], input: .onePDF,
                      params: [M.txt("question", "سؤالك", "Your question")],
                      icon: "desktopcomputer", mode: "pc"))
        out.append(ai("mega.ai.pcDocTranslate",
                      "ترجمة مستند كاملة عبر كمبيوترك",
                      "Full document translation via your computer",
                      "ترجم نص المستند إلى لغة تختارها في الخيارات",
                      "Translate the document text to a language you choose",
                      family: "ترجمة عبر كمبيوترك", familyEN: "Translation via your computer",
                      preset: ["kind": "aiPC", "op": "docTranslate"], input: .onePDF,
                      params: [M.txt("language", "لغة الهدف", "Target language", "English")],
                      icon: "desktopcomputer", mode: "pc"))
        return out
    }
}
