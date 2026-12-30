import Foundation

/// خطة ENE لطلب بلغة طبيعية: تنفيذ كامل أو توجيه، مع تأكيد قبل الحذف
struct ENEPlan {
    var toolID: String
    var params: [String: String] = [:]
    var text: String = ""
    var explanationAR: String
    var explanationEN: String
    var needsConfirmation: Bool = false
    var destructive: Bool = false
    var guidedStepsAR: [String] = []
    var guidedStepsEN: [String] = []
    var nextSuggestionsAR: [String] = []
    var nextSuggestionsEN: [String] = []
}

struct ENESession {
    var lastToolID: String = ""
    var lastRequest: String = ""
    var lastOutputNames: [String] = []
    var turns: [(request: String, answer: String)] = []
}

enum ENERouter {

    static func containsAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.contains($0) }
    }

    static func plan(request raw: String, attachmentExtension: String?,
                     session: ENESession) -> ENEPlan? {
        let request = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if request.isEmpty { return nil }
        let lower = request.lowercased()
        let ext = (attachmentExtension ?? "").lowercased()
        let isPDF = ext == "pdf"
        let isImage = ["jpg", "jpeg", "png", "heic", "webp", "gif", "tiff"].contains(ext)
        let isVideo = ["mp4", "mov", "m4v"].contains(ext)
        let isAudio = ["mp3", "m4a", "wav", "aac", "caf"].contains(ext)

        // متابعة سياقية: اضغطه أكثر وأمثالها
        if containsAny(lower, ["اضغطه أكثر", "اضغطها أكثر", "صغره أكثر", "compress more", "smaller"]) {
            if session.lastToolID.hasPrefix("mega.img.compress") || isImage {
                return ENEPlan(toolID: "mega.img.compress.30.50",
                               explanationAR: "سأضغط الصورة أكثر بجودة أقل ومقاس أصغر.",
                               explanationEN: "I will compress the image more with lower quality and scale.",
                               nextSuggestionsAR: ["حوّلها إلى مستند", "أزل بياناتها"],
                               nextSuggestionsEN: ["Convert it to a document", "Strip its metadata"])
            }
            return ENEPlan(toolID: "pdfCompress", params: ["level": "قوي"],
                           explanationAR: "سأضغط المستند بقوة أكبر من المرة السابقة.",
                           explanationEN: "I will compress the document more strongly than before.",
                           nextSuggestionsAR: ["رقّم الصفحات", "أضف علامة مائية"],
                           nextSuggestionsEN: ["Number the pages", "Add a watermark"])
        }
        if containsAny(lower, ["لخصه", "لخصها", "summarize it"]) && !session.lastToolID.isEmpty {
            return ENEPlan(toolID: isPDF ? "mega.ai.doc.0" : "mega.ai.summary.30.1",
                           text: request,
                           explanationAR: "سألخص المحتوى على الجهاز.",
                           explanationEN: "I will summarize the content on device.")
        }

        // حذف: تأكيد صريح دائمًا
        if containsAny(lower, ["احذف", "امسح الملف", "delete", "remove the file"]) {
            return ENEPlan(toolID: "eneDeleteAttachment",
                           explanationAR: "الحذف ينقل الملف إلى سلة التطبيق ويمكن التراجع عنه من السلة، لكن لن أنفذ إلا بعد تأكيدك الصريح.",
                           explanationEN: "Deleting moves the file to the app trash and can be undone, but I will only do it after your explicit confirmation.",
                           needsConfirmation: true, destructive: true,
                           guidedStepsAR: ["راجع اسم الملف", "اضغط تأكيد الحذف إن كنت متأكدًا"],
                           guidedStepsEN: ["Check the file name", "Tap confirm delete if you are sure"])
        }

        // ضغط
        if containsAny(lower, ["اضغط", "صغّر", "صغر", "compress", "shrink"]) {
            if isImage {
                return ENEPlan(toolID: "imgCompress", params: ["quality": "60", "scale": "80"],
                               explanationAR: "سأضغط الصورة بجودة ستين ومقاس ثمانين بالمئة.",
                               explanationEN: "I will compress the image at quality 60 and scale 80 percent.",
                               nextSuggestionsAR: ["اضغطه أكثر", "حوّلها إلى مستند"],
                               nextSuggestionsEN: ["Compress more", "Convert it to a document"])
            }
            if isVideo {
                return ENEPlan(toolID: "vidCompress", params: ["quality": "متوسطة"],
                               explanationAR: "سأضغط المقطع بجودة متوسطة.",
                               explanationEN: "I will compress the video at medium quality.")
            }
            return ENEPlan(toolID: "pdfCompress", params: ["level": "متوسط"],
                           explanationAR: "سأضغط المستند ضغطًا متوسطًا وأعرض الحجم قبل وبعد.",
                           explanationEN: "I will compress the document and show sizes before and after.",
                           nextSuggestionsAR: ["اضغطه أكثر", "رقّم الصفحات"],
                           nextSuggestionsEN: ["Compress more", "Number the pages"])
        }

        // دمج
        if containsAny(lower, ["ادمج", "اجمع", "merge", "combine"]) {
            if isImage {
                return ENEPlan(toolID: "pdfFromImages",
                               explanationAR: "سأجمع الصور في مستند واحد بالترتيب.",
                               explanationEN: "I will combine the images into one document in order.")
            }
            if isVideo {
                return ENEPlan(toolID: "vidMerge",
                               explanationAR: "سأدمج المقاطع بالترتيب.",
                               explanationEN: "I will merge the videos in order.")
            }
            if isAudio {
                return ENEPlan(toolID: "audMerge",
                               explanationAR: "سأدمج الملفات الصوتية بالترتيب.",
                               explanationEN: "I will merge the audio files in order.")
            }
            return ENEPlan(toolID: "pdfMerge",
                           explanationAR: "سأدمج المستندات في ملف واحد بالترتيب الذي اخترته.",
                           explanationEN: "I will merge the documents into one file in your chosen order.",
                           guidedStepsAR: ["رتّب الملفات إن احتجت", "اضغط نفّذ"],
                           guidedStepsEN: ["Reorder files if needed", "Tap run"])
        }

        // تقسيم
        if containsAny(lower, ["قسّم", "قسم", "افصل الصفحات", "split"]) {
            return ENEPlan(toolID: "pdfSplitEach",
                           explanationAR: "سأقسم المستند بحيث تصبح كل صفحة ملفًا مستقلًا.",
                           explanationEN: "I will split the document so each page becomes its own file.")
        }

        // تحويل صيغ
        if containsAny(lower, ["حوّل", "حول", "convert"]) {
            if containsAny(lower, ["وورد", "word"]) {
                return ENEPlan(toolID: "pdfToWord",
                               explanationAR: "سأحوّل نص المستند إلى ملف وورد قابل للتحرير.",
                               explanationEN: "I will convert the document text to an editable Word file.")
            }
            if containsAny(lower, ["صور", "image", "jpg", "png"]) && isPDF {
                return ENEPlan(toolID: "pdfToImages",
                               explanationAR: "سأحوّل كل صفحة إلى صورة عالية الدقة.",
                               explanationEN: "I will convert every page to a high resolution image.")
            }
            if isImage {
                return ENEPlan(toolID: "pdfFromImages",
                               explanationAR: "سأحوّل الصور إلى مستند واحد.",
                               explanationEN: "I will convert the images into one document.")
            }
            if isVideo && containsAny(lower, ["صوت", "audio", "mp3"]) {
                return ENEPlan(toolID: "vidExtractAudio",
                               explanationAR: "سأستخرج صوت المقطع ملفًا مستقلًا.",
                               explanationEN: "I will extract the video audio as its own file.")
            }
            return ENEPlan(toolID: "imgConvert",
                           explanationAR: "سأفتح محول الصيغ معبأً مسبقًا لتختار الصيغة.",
                           explanationEN: "I will open the format converter prefilled for you.",
                           guidedStepsAR: ["اختر الصيغة الجديدة", "اضغط نفّذ"],
                           guidedStepsEN: ["Choose the new format", "Tap run"])
        }

        // استخراج نص وقراءة
        if containsAny(lower, ["استخرج النص", "اقرأ النص", "extract text", "ocr"]) {
            if isImage {
                return ENEPlan(toolID: "imgOCR",
                               explanationAR: "سأقرأ نص الصورة على الجهاز.",
                               explanationEN: "I will read the image text on device.")
            }
            return ENEPlan(toolID: "pdfExtractText",
                           explanationAR: "سأستخرج نص المستند ملفًا نصيًا.",
                           explanationEN: "I will extract the document text to a text file.")
        }

        // تلخيص وأسئلة وشرح
        if containsAny(lower, ["لخّص", "لخص", "summarize", "summary"]) {
            return ENEPlan(toolID: isPDF ? "mega.ai.doc.0" : "mega.ai.summary.30.1",
                           text: request,
                           explanationAR: "سألخص على الجهاز دون رفع أي شيء.",
                           explanationEN: "I will summarize on device without uploading anything.",
                           nextSuggestionsAR: ["ولّد أسئلة اختبار", "بطاقات مذاكرة"],
                           nextSuggestionsEN: ["Generate exam questions", "Study flashcards"])
        }
        if containsAny(lower, ["أسئلة", "اسئلة", "اختبرني", "questions", "quiz"]) {
            return ENEPlan(toolID: isPDF ? "mega.ai.doc.3" : "mega.ai.questions.4.10",
                           text: request,
                           explanationAR: "سأولّد أسئلة اختبار من المحتوى مع الإجابات.",
                           explanationEN: "I will generate exam questions from the content with answers.")
        }
        if containsAny(lower, ["اشرح", "بسّط", "explain", "simplify"]) {
            return ENEPlan(toolID: isPDF ? "mega.ai.doc.5" : "mega.ai.simplify.2",
                           text: request,
                           explanationAR: "سأشرح ببساطة على الجهاز.",
                           explanationEN: "I will explain simply on device.")
        }
        if containsAny(lower, ["ترجم", "translate"]) {
            let toEnglish = containsAny(lower, ["إنجليزي", "انجليزي", "english"])
            return ENEPlan(toolID: toEnglish ? "mega.ai.translate.0.1" : "mega.ai.translate.1.0",
                           text: request,
                           explanationAR: "الترجمة الكاملة عبر نموذج كمبيوترك إن ربطته، ولن يرسل شيء إلا بضغطك التنفيذ.",
                           explanationEN: "Full translation runs through your computer model if linked, and nothing is sent until you tap run.",
                           guidedStepsAR: ["الصق النص الكامل", "اضغط نفّذ"],
                           guidedStepsEN: ["Paste the full text", "Tap run"])
        }

        // علامة مائية وأرقام صفحات وحماية
        if containsAny(lower, ["علامة مائية", "watermark"]) {
            return ENEPlan(toolID: isImage ? "imgWatermark" : "watermarkText",
                           params: ["text": "نسخة خاصة"],
                           explanationAR: "سأضع علامة مائية نصية شفافة.",
                           explanationEN: "I will add a transparent text watermark.")
        }
        if containsAny(lower, ["رقّم الصفحات", "ارقام الصفحات", "أرقام الصفحات", "page numbers"]) {
            return ENEPlan(toolID: "pageNumbers",
                           explanationAR: "سأرقّم الصفحات أسفل الوسط.",
                           explanationEN: "I will number the pages at the bottom center.")
        }
        if containsAny(lower, ["احم", "كلمة مرور", "protect", "password"]) {
            return ENEPlan(toolID: "protectPDF",
                           explanationAR: "سأفتح حماية المستند لتكتب كلمة مرورك بنفسك.",
                           explanationEN: "I will open document protection so you type your own password.",
                           guidedStepsAR: ["اكتب كلمة المرور مرتين", "اضغط نفّذ"],
                           guidedStepsEN: ["Type the password twice", "Tap run"])
        }
        if containsAny(lower, ["شفّر", "شفر", "encrypt"]) {
            return ENEPlan(toolID: "encryptFile",
                           explanationAR: "سأفتح تشفير الملف لتكتب كلمة مرورك بنفسك.",
                           explanationEN: "I will open file encryption so you type your own password.",
                           guidedStepsAR: ["اكتب كلمة المرور مرتين", "اضغط نفّذ"],
                           guidedStepsEN: ["Type the password twice", "Tap run"])
        }
        if containsAny(lower, ["بصمة", "hash", "fingerprint"]) {
            return ENEPlan(toolID: "fileHash",
                           explanationAR: "سأحسب بصمة الملف للتحقق من سلامته.",
                           explanationEN: "I will compute the file fingerprint.")
        }
        if containsAny(lower, ["أرشف", "ارشيف", "zip", "archive"]) {
            if containsAny(lower, ["فك", "extract", "unzip"]) {
                return ENEPlan(toolID: "zipExtract",
                               explanationAR: "سأفك الأرشيف إلى المكتبة.",
                               explanationEN: "I will extract the archive into the library.")
            }
            return ENEPlan(toolID: "zipCreate",
                           explanationAR: "سأجمع الملفات في أرشيف مضغوط.",
                           explanationEN: "I will pack the files into a compressed archive.")
        }
        if containsAny(lower, ["خلفية", "background"]) && isImage {
            return ENEPlan(toolID: "mega.ai.image.3",
                           explanationAR: "سأزيل خلفية الصورة على الجهاز.",
                           explanationEN: "I will remove the image background on device.")
        }
        if containsAny(lower, ["فرّغ", "تفريغ", "transcribe"]) {
            return ENEPlan(toolID: isVideo ? "mega.ai.audio.4" : "mega.ai.audio.0",
                           explanationAR: "سأفرّغ الكلام إلى نص على الجهاز.",
                           explanationEN: "I will transcribe speech to text on device.")
        }
        if containsAny(lower, ["ابحث في مكتبتي", "بحث دلالي", "search my library"]) {
            return ENEPlan(toolID: "mega.ai.library.0",
                           params: ["question": request],
                           explanationAR: "سأبحث في مكتبتك بالمعنى على الجهاز.",
                           explanationEN: "I will search your library by meaning on device.")
        }
        if containsAny(lower, ["مكرر", "duplicate"]) {
            return ENEPlan(toolID: "mega.ai.library.3",
                           explanationAR: "سأكشف المكررات بالمعنى في مكتبتك دون حذف أي شيء.",
                           explanationEN: "I will detect meaning duplicates without deleting anything.")
        }

        // بحث عام في الكتالوج كتوجيه
        let results = ToolRegistry.search(request)
        if let first = results.first {
            return ENEPlan(toolID: first.id,
                           explanationAR: "أقرب أداة لطلبك هي \(first.title)، سأفتحها معبأة لتنفذها بنفسك.",
                           explanationEN: "The closest tool is \(first.localizedTitle("en")), I will open it prefilled.",
                           guidedStepsAR: ["راجع الخيارات", "اضغط نفّذ"],
                           guidedStepsEN: ["Review the options", "Tap run"])
        }
        return nil
    }
}
