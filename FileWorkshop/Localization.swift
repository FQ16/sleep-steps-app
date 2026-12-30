import SwiftUI

/// بنية ترجمة قابلة لإضافة لغات: كل مفتاح له نص لكل لغة مدعومة
enum L {
    static let languages: [(code: String, name: String)] = [
        ("ar", "العربية"),
        ("en", "English"),
    ]

    private static let table: [String: [String: String]] = [
        "appTagline": ["ar": "أدوات ملفات وذكاء شاملة على جهازك",
                       "en": "Complete file tools and intelligence on your device"],
        "home": ["ar": "الرئيسية", "en": "Home"],
        "library": ["ar": "المكتبة", "en": "Library"],
        "allTools": ["ar": "كل الأدوات", "en": "All Tools"],
        "settings": ["ar": "الإعدادات", "en": "Settings"],
        "searchTool": ["ar": "ابحث عن أداة", "en": "Search for a tool"],
        "searchCatalog": ["ar": "ابحث في الكتالوج", "en": "Search the catalog"],
        "catalog": ["ar": "كتالوج المزايا", "en": "Feature Catalog"],
        "catalogIntro": ["ar": "يعدّ هذا الكتالوج الأدوات المسجلة فعليًا في التطبيق، وكل أداة فيه تعمل وتنتج نتيجة.",
                         "en": "This catalog counts the tools actually registered in the app, and every tool works and produces a result."],
        "totalTools": ["ar": "المجموع", "en": "Total"],
        "toolsWord": ["ar": "أداة", "en": "tools"],
        "familyBreakdown": ["ar": "تفصيل العائلات وكيف حُسب العدد",
                            "en": "Family breakdown and how the count is made"],
        "countMethod": ["ar": "العدد هو مجموع الأدوات الأساسية وعائلات الإعدادات المولدة برمجيًا، وكل مدخل يحمل معلماته المهيأة وينفذ عملية حقيقية بضغطة.",
                        "en": "The count is the core tools plus programmatically generated preset families, and every entry carries its preset and runs a real operation in one tap."],
        "onDevice": ["ar": "يعمل على الجهاز بالكامل", "en": "Runs fully on device"],
        "viaPC": ["ar": "يعمل عبر كمبيوترك على شبكتك", "en": "Runs via your computer on your network"],
        "favorites": ["ar": "المفضلة", "en": "Favorites"],
        "recent": ["ar": "استخدمتها أخيرًا", "en": "Recently used"],
        "noResults": ["ar": "لا توجد أداة بهذا الاسم، جرّب كلمة أقصر.",
                      "en": "No tool with that name, try a shorter word."],
        "results": ["ar": "نتائج البحث", "en": "Search results"],
        "undoLast": ["ar": "تراجع عن آخر عملية", "en": "Undo last operation"],
        "runNow": ["ar": "نفّذ الآن", "en": "Run now"],
        "running": ["ar": "جارٍ التنفيذ", "en": "Running"],
        "options": ["ar": "الخيارات", "en": "Options"],
        "text": ["ar": "النص", "en": "Text"],
        "paste": ["ar": "الصق من الحافظة", "en": "Paste from clipboard"],
        "clear": ["ar": "مسح", "en": "Clear"],
        "result": ["ar": "النتيجة", "en": "Result"],
        "copyResult": ["ar": "نسخ النتيجة", "en": "Copy result"],
        "copied": ["ar": "نسخنا النتيجة", "en": "Result copied"],
        "preview": ["ar": "معاينة", "en": "Preview"],
        "share": ["ar": "مشاركة", "en": "Share"],
        "saveToDevice": ["ar": "حفظ في الجهاز", "en": "Save to device"],
        "savedInLibrary": ["ar": "الناتج محفوظ في مكتبة التطبيق أيضًا.",
                           "en": "The output is also saved in the app library."],
        "chooseFromLibrary": ["ar": "اختر من مكتبة التطبيق", "en": "Choose from app library"],
        "choosePhotos": ["ar": "اختر من الصور والمقاطع", "en": "Choose from photos and videos"],
        "noFileYet": ["ar": "لم تختر ملفًا بعد.", "en": "No file chosen yet."],
        "clearSelection": ["ar": "مسح الاختيار", "en": "Clear selection"],
        "file": ["ar": "الملف", "en": "File"],
        "filesInOrder": ["ar": "الملفات بالترتيب", "en": "Files in order"],
        "language": ["ar": "لغة الواجهة", "en": "Interface language"],
        "appearance": ["ar": "المظهر", "en": "Appearance"],
        "privacy": ["ar": "الخصوصية", "en": "Privacy"],
        "about": ["ar": "حول التطبيق", "en": "About"],
        "pcAI": ["ar": "ذكاء كمبيوترك", "en": "Your computer intelligence"],
        "pcAIHint": ["ar": "اختياري: اربط نموذجًا يعمل على كمبيوترك عبر شبكتك المحلية للمحادثة والترجمة وإعادة الصياغة الكاملة. لا يُرسل شيء إلا عند ضغطك تنفيذ أداة موسومة بأنها عبر كمبيوترك.",
                     "en": "Optional: connect a model running on your computer over your local network for full chat, translation, and rewriting. Nothing is sent unless you run a tool marked as via your computer."],
        "pcURL": ["ar": "عنوان الكمبيوتر على الشبكة", "en": "Computer address on your network"],
        "pcModel": ["ar": "اسم النموذج", "en": "Model name"],
        "pcSetup": ["ar": "شغّل خادم النموذج على كمبيوترك ثم اكتب عنوانه هنا مع المنفذ، واكتب اسم النموذج كما يظهر عندك. يدعم التطبيق واجهة المحادثة المفتوحة وواجهة النماذج المحلية الشائعة.",
                    "en": "Run the model server on your computer, then enter its address with the port and the model name as shown there. The app supports the open chat interface and common local model servers."],
        "testConnection": ["ar": "اختبر الاتصال", "en": "Test connection"],
        "eneAsk": ["ar": "اطلب من ENE وش تبي", "en": "Ask ENE what you need"],
        "eneHint": ["ar": "اكتب أو قل بصوتك: اضغط الصورة، لخّص المحاضرة، رقّم الصفحات، ترجم النص",
                    "en": "Type or say: compress the photo, summarize the lecture, number the pages, translate the text"],
        "attach": ["ar": "أرفق ملفًا", "en": "Attach a file"],
        "voice": ["ar": "اطلب بصوتك", "en": "Ask by voice"],
        "stopVoice": ["ar": "أوقف الاستماع", "en": "Stop listening"],
        "send": ["ar": "أرسل إلى ENE", "en": "Send to ENE"],
        "plan": ["ar": "خطة ENE قبل التنفيذ", "en": "ENE plan before running"],
        "executeForMe": ["ar": "نفّذها لي كاملة", "en": "Do it for me"],
        "guideMe": ["ar": "وجّهني داخل الأداة", "en": "Guide me in the tool"],
        "guidedSteps": ["ar": "خطوات موجهة", "en": "Guided steps"],
        "confirmDelete": ["ar": "تأكيد الحذف", "en": "Confirm delete"],
        "cancel": ["ar": "إلغاء", "en": "Cancel"],
        "nextStep": ["ar": "الخطوة التالية المقترحة", "en": "Suggested next step"],
        "examples": ["ar": "أمثلة جاهزة بضغطة", "en": "Ready examples"],
        "attachment": ["ar": "الملف المرفق", "en": "Attached file"],
        "removeAttachment": ["ar": "إزالة المرفق", "en": "Remove attachment"],
        "eneIntro": ["ar": "أنا ENE، قل لي وش تحتاج وأنا أنفذه لك أو أوجهك خطوة بخطوة.",
                     "en": "I am ENE. Tell me what you need and I will do it for you or guide you step by step."],
        "onboardingTitle": ["ar": "أهلًا بك في ENERGY", "en": "Welcome to ENERGY"],
        "onboardingPrivacy": ["ar": "ملفاتك تبقى على جهازك، والمعالجة على الجهاز. تحميل المقاطع من روابط يحتاج إنترنت، وذكاء كمبيوترك اختياري ولا يعمل إلا بطلبك الصريح.",
                              "en": "Your files stay on your device and processing happens on device. Downloading videos from links needs internet, and your computer intelligence is optional and only runs at your explicit request."],
        "start": ["ar": "ابدأ الآن", "en": "Get started"],
        "skip": ["ar": "تخطي", "en": "Skip"],
        "replayOnboarding": ["ar": "إعادة إعداد أول تشغيل", "en": "Replay first setup"],
        "privacyBody": ["ar": "المعالجة كلها على جهازك افتراضيًا، ولا حسابات ولا تتبع ولا رفع سحابي. تحميل المقاطع من رابط تلصقه يحتاج إنترنت ويذهب للمنصة التي اخترتها. ذكاء الجهاز يعمل محليًا، وذكاء كمبيوترك اختياري: لا يُرسل أي نص أو ملف إليه إلا عند ضغطك تنفيذ أداة موسومة بأنها عبر كمبيوترك، ويذهب لعنوان شبكتك المحلية الذي كتبته بنفسك فقط.",
                        "en": "Processing happens on your device by default, with no accounts, tracking, or cloud upload. Downloading a video from a link you paste needs internet and goes to the platform you chose. On-device intelligence runs locally. Your computer intelligence is optional: no text or file is sent unless you run a tool marked as via your computer, and it only goes to the local network address you entered."],
        "version": ["ar": "الإصدار", "en": "Version"],
        "assistantName": ["ar": "مساعد التطبيق اسمه ENE", "en": "The app assistant is ENE"],
    ]

    static func t(_ key: String, _ lang: String) -> String {
        table[key]?[lang] ?? table[key]?["ar"] ?? key
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var language = "ar"
    @State private var appearance = "حسب الجهاز"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("ENERGY").font(.largeTitle.bold())
                    Text(L.t("appTagline", language)).foregroundColor(.secondary)
                    Text(L.t("eneIntro", language)).font(.subheadline)
                }
                Section(L.t("language", language)) {
                    Picker(L.t("language", language), selection: $language) {
                        ForEach(L.languages, id: \.code) { item in
                            Text(item.name).tag(item.code)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section(L.t("appearance", language)) {
                    Picker(L.t("appearance", language), selection: $appearance) {
                        Text(language == "en" ? "System" : "حسب الجهاز").tag("حسب الجهاز")
                        Text(language == "en" ? "Light" : "فاتح").tag("فاتح")
                        Text(language == "en" ? "Dark" : "داكن").tag("داكن")
                    }
                    .pickerStyle(.segmented)
                }
                Section(L.t("privacy", language)) {
                    Text(L.t("onboardingPrivacy", language)).font(.subheadline)
                }
                Section {
                    Button(L.t("start", language)) { finish() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity, minHeight: 44)
                    Button(L.t("skip", language)) { finish() }
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .navigationTitle(L.t("onboardingTitle", language))
            .environment(\.layoutDirection, language == "ar" ? .rightToLeft : .leftToRight)
            .onAppear { language = store.settings.language }
        }
    }

    private func finish() {
        store.settings.language = language
        store.settings.appearance = appearance
        store.settings.onboardingDone = true
    }
}

struct PrivacyView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List {
            Section {
                Text("ENERGY").font(.title2.bold())
                Text(L.t("appTagline", store.settings.language)).foregroundColor(.secondary)
            }
            Section(L.t("privacy", store.settings.language)) {
                Text(L.t("privacyBody", store.settings.language))
            }
            Section {
                Label(L.t("onDevice", store.settings.language), systemImage: "iphone")
                Label(L.t("viaPC", store.settings.language), systemImage: "desktopcomputer")
            }
        }
        .navigationTitle(L.t("privacy", store.settings.language))
    }
}

struct AboutView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List {
            Section {
                Text("ENERGY").font(.largeTitle.bold())
                Text("أدوات ملفات وذكاء شاملة على جهازك")
                Text("Complete file tools and intelligence on your device")
                    .foregroundColor(.secondary)
                Text(L.t("assistantName", store.settings.language))
                    .font(.subheadline.bold())
            }
            Section {
                HStack {
                    Text(L.t("totalTools", store.settings.language))
                    Spacer()
                    Text("\(ToolRegistry.all.count) \(L.t("toolsWord", store.settings.language))")
                        .bold()
                }
                HStack {
                    Text(L.t("version", store.settings.language))
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                }
            }
            Section {
                NavigationLink(L.t("privacy", store.settings.language)) { PrivacyView() }
                NavigationLink(L.t("catalog", store.settings.language)) { CatalogView() }
            }
        }
        .navigationTitle(L.t("about", store.settings.language))
    }
}
