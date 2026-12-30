import SwiftUI

/// بنية ترجمة قابلة لإضافة لغات: كل مفتاح له نص لكل لغة مدعومة
enum L {
    static let languages: [(code: String, name: String)] = [
        ("ar", "العربية"),
        ("en", "English"),
    ]

    private static let table: [String: [String: String]] = [
        "appTagline": ["ar": "أدوات ملفات وذكاء شاملة على جهازك",
                       "en": "Complete file tools and smart help, on your device"],
        "home": ["ar": "الرئيسية", "en": "Home"],
        "library": ["ar": "المكتبة", "en": "Library"],
        "allTools": ["ar": "كل الأدوات", "en": "All Tools"],
        "settings": ["ar": "الإعدادات", "en": "Settings"],
        "searchTool": ["ar": "ابحث عن أداة", "en": "Search for a tool"],
        "searchCatalog": ["ar": "ابحث في الكتالوج", "en": "Search the catalog"],
        "catalog": ["ar": "كتالوج المزايا", "en": "Feature Catalog"],
        "catalogIntro": ["ar": "يعدّ هذا الكتالوج الأدوات المسجلة فعليًا في التطبيق، وكل أداة فيه تعمل وتنتج نتيجة.",
                         "en": "This catalog counts the tools actually registered in the app. Every tool here works and produces a result."],
        "totalTools": ["ar": "المجموع", "en": "Total"],
        "toolsWord": ["ar": "أداة", "en": "tools"],
        "familyBreakdown": ["ar": "تفصيل العائلات وكيف حُسب العدد",
                            "en": "Family breakdown and how the count is made"],
        "countMethod": ["ar": "العدد هو مجموع الأدوات الأساسية وعائلات الإعدادات المولدة برمجيًا، وكل مدخل يحمل إعداداته الجاهزة وينفذ عملية حقيقية بضغطة واحدة.",
                        "en": "The total combines the core tools with preset families generated in code. Every entry carries its ready-made settings and runs a real operation in one tap."],
        "onDevice": ["ar": "مساعدك الشخصي مدمج في التطبيق", "en": "Your personal assistant is built into the app"],
        "eneSubtitle": ["ar": "مساعدك الشخصي", "en": "Your personal assistant"],
        "eneEmbedded": ["ar": "مساعدك الشخصي مدمج في التطبيق، يعمل فورًا دون تحميل أي شيء ودون ربط أو إعداد.", "en": "Your personal assistant is built into the app and works instantly, with nothing to download, connect, or set up."],
        "favorites": ["ar": "المفضلة", "en": "Favorites"],
        "recent": ["ar": "المستخدمة أخيرًا", "en": "Recently used"],
        "noResults": ["ar": "لا توجد أداة بهذا الاسم. جرّب كلمة أقصر.",
                      "en": "No tool matches that name. Try a shorter word."],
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
        "copied": ["ar": "تم نسخ النتيجة", "en": "Result copied"],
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
        "eneAsk": ["ar": "اطلب من مساعدك الشخصي", "en": "Ask your personal assistant"],
        "eneHint": ["ar": "اكتب أو قل بصوتك: اضغط الصورة، لخّص المحاضرة، رقّم الصفحات، ترجم النص.",
                    "en": "Type or say: compress the photo, summarize the lecture, number the pages, translate the text."],
        "attach": ["ar": "أرفق ملفًا", "en": "Attach a file"],
        "voice": ["ar": "اطلب بصوتك", "en": "Ask by voice"],
        "stopVoice": ["ar": "أوقف الاستماع", "en": "Stop listening"],
        "send": ["ar": "أرسل الطلب", "en": "Send request"],
        "plan": ["ar": "خطة مساعدك قبل التنفيذ", "en": "Your assistant’s plan before running"],
        "executeForMe": ["ar": "نفّذها لي كاملة", "en": "Do it for me"],
        "guideMe": ["ar": "وجّهني داخل الأداة", "en": "Guide me in the tool"],
        "guidedSteps": ["ar": "خطوات موجهة", "en": "Guided steps"],
        "confirmDelete": ["ar": "تأكيد الحذف", "en": "Confirm delete"],
        "cancel": ["ar": "إلغاء", "en": "Cancel"],
        "nextStep": ["ar": "الخطوة التالية المقترحة", "en": "Suggested next step"],
        "examples": ["ar": "أمثلة جاهزة بضغطة", "en": "Ready examples"],
        "attachment": ["ar": "الملف المرفق", "en": "Attached file"],
        "removeAttachment": ["ar": "إزالة المرفق", "en": "Remove attachment"],
        "eneIntro": ["ar": "قل لي وش تحتاج، وأنا أنفذه لك أو أوجهك خطوة بخطوة.",
                     "en": "Tell me what you need, and I will do it for you or guide you step by step."],
        "onboardingTitle": ["ar": "أهلًا بك", "en": "Welcome"],
        "onboardingPrivacy": ["ar": "ملفاتك تبقى على جهازك، والمعالجة كلها على الجهاز. مساعدك الشخصي مدمج في التطبيق ويعمل دون تحميل أي شيء. تحميل المقاطع من روابط يحتاج إنترنت.", "en": "Your files stay on your device, and all processing happens on the device. Your personal assistant is built into the app and works with nothing to download. Downloading videos from links needs internet."],
        "start": ["ar": "ابدأ الآن", "en": "Get started"],
        "skip": ["ar": "تخطي", "en": "Skip"],
        "replayOnboarding": ["ar": "إعادة إعداد أول تشغيل", "en": "Replay first setup"],
        "privacyBody": ["ar": "المعالجة كلها على جهازك، ولا حسابات ولا تتبع ولا رفع سحابي. مساعدك الشخصي مدمج في التطبيق ويعمل فورًا بقدرات جهازك دون تحميل أي شيء ودون ربط أو إعداد، فلا يغادر نصك أو ملفك الهاتف. تحميل المقاطع من رابط تلصقه يحتاج إنترنت ويذهب للمنصة التي اخترتها.", "en": "All processing happens on your device, with no accounts, tracking, or cloud upload. Your personal assistant is built into the app and works instantly with your device’s capabilities, with nothing to download, connect, or set up, so your text and files never leave the phone. Downloading a video from a link you paste needs internet and goes to the platform you chose."],
        "version": ["ar": "الإصدار", "en": "Version"],
        "assistantName": ["ar": "مساعدك الشخصي", "en": "Your personal assistant"],
    ]

    static func t(_ key: String, _ lang: String) -> String {
        table[key]?[lang] ?? table[key]?["ar"] ?? key
    }

    /// نص شاشة بعينها بلغتين، كل لغة في سطرها وحده بلا خلط
    static func pick(_ lang: String, _ ar: String, _ en: String) -> String {
        lang == "en" ? en : ar
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var language = "ar"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                BrandBannerView(height: 300)
                VStack(alignment: .leading, spacing: 10) {
                    Text("ENERGY")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.4), radius: 18)
                    Text(L.t("appTagline", language))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                    Text("ENE")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 14)
                        .padding(.top, 8)
                    Text(L.t("eneSubtitle", language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.ice)
                    Text(L.t("eneIntro", language))
                        .font(.body)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, -118)
                VStack(alignment: .leading, spacing: 14) {
                    Label(L.t("eneEmbedded", language), systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(L.t("onboardingPrivacy", language), systemImage: "lock.shield.fill")
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .energyGlass(corner: 24, strong: true)

                VStack(alignment: .leading, spacing: 12) {
                    Text(L.t("language", language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.text)
                    Picker(L.t("language", language), selection: $language) {
                        ForEach(L.languages, id: \.code) { item in
                            Text(item.name).tag(item.code)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(minHeight: 44)
                }
                .padding(18)
                .energyGlass(corner: 24)

                Button { finish() } label: {
                    Text(L.t("start", language)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.energyPrimary)
                Button { finish() } label: {
                    Text(L.t("skip", language)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .environment(\.layoutDirection, language == "ar" ? .rightToLeft : .leftToRight)
        .onAppear { language = store.settings.language }
    }

    private func finish() {
        store.settings.language = language
        store.settings.appearance = "داكن"
        store.settings.onboardingDone = true
    }
}

struct PrivacyView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BrandBannerView(height: 260)
                Text(L.t("privacy", store.settings.language))
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(EnergyPalette.text)
                    .shadow(color: .white.opacity(0.3), radius: 14)
                    .padding(.top, -96)
                Text(L.t("privacyBody", store.settings.language))
                    .font(.body)
                    .foregroundStyle(EnergyPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .energyGlass(corner: 24, strong: true)
                Label(L.t("eneEmbedded", store.settings.language), systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(EnergyPalette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .energyGlass(corner: 24)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .navigationTitle(L.t("privacy", store.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AboutView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BrandBannerView(height: 280)
                VStack(alignment: .leading, spacing: 8) {
                    Text("ENERGY")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 16)
                    Text(L.t("appTagline", store.settings.language))
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                    Text("ENE")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 12)
                        .padding(.top, 8)
                    Text(L.t("eneSubtitle", store.settings.language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.ice)
                    Text(L.t("eneEmbedded", store.settings.language))
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, -108)
                VStack(spacing: 0) {
                    HStack {
                        Text(L.t("totalTools", store.settings.language))
                        Spacer()
                        Text("\(ToolRegistry.all.count) \(L.t("toolsWord", store.settings.language))")
                            .fontWeight(.bold).monospacedDigit()
                    }
                    .frame(minHeight: 48)
                    Divider().overlay(EnergyPalette.strokeSoft)
                    HStack {
                        Text(L.t("version", store.settings.language))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0.0")
                            .monospacedDigit()
                    }
                    .frame(minHeight: 48)
                }
                .foregroundStyle(EnergyPalette.text)
                .padding(.horizontal, 18)
                .energyGlass(corner: 24)
                NavigationLink { PrivacyView() } label: {
                    Text(L.t("privacy", store.settings.language))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
                NavigationLink { CatalogView() } label: {
                    Text(L.t("catalog", store.settings.language))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.energySecondary)
            }
            .padding(.horizontal, 20)
            .padding(.top, 0)
            .padding(.bottom, 32)
        }
        .energyScreen()
        .navigationTitle(L.t("about", store.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}
