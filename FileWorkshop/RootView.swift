import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack { ENEHomeView() }
                .tabItem { Label(L.t("home", store.settings.language), systemImage: "sparkles") }
                .tag(0)
            NavigationStack { LibraryView(folder: Files.library, title: L.t("library", store.settings.language)) }
                .tabItem { Label(L.t("library", store.settings.language), systemImage: "folder.fill") }
                .tag(1)
            NavigationStack { CatalogView() }
                .tabItem { Label(L.t("allTools", store.settings.language), systemImage: "square.grid.2x2.fill") }
                .tag(2)
            NavigationStack { SettingsView() }
                .tabItem { Label(L.t("settings", store.settings.language), systemImage: "gearshape.fill") }
                .tag(3)
        }
        .onChange(of: store.pendingDownloadURL) { value in
            if value != nil { tab = 0 }
        }
        .sheet(item: Binding(
            get: { store.pendingImport.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { store.pendingImport = nil } }
        )) { imported in
            ImportSuggestionView(file: imported.url)
                .environmentObject(store)
        }
    }
}

struct ImportedFile: Identifiable {
    let url: URL
    var id: String { url.path }
}

struct ImportSuggestionView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @Environment(\.dismiss) var dismiss
    let file: URL
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(file.lastPathComponent, systemImage: "doc.fill")
                    Text(L.pick(lang, "الحجم: \(Fmt.size(Fmt.size(of: file)))", "Size: \(Fmt.size(Fmt.size(of: file)))"))
                        .foregroundStyle(EnergyPalette.muted)
                } header: {
                    Text(L.pick(lang, "ملف مستورد جديد", "New imported file"))
                }
                Section {
                    ForEach(ToolRegistry.suggested(forExtension: file.pathExtension)) { tool in
                        NavigationLink {
                            ToolHostView(tool: tool, presetInputs: [file])
                        } label: {
                            Label(tool.localizedTitle(lang), systemImage: tool.icon)
                        }
                    }
                } header: {
                    Text(L.pick(lang, "أدوات مقترحة لهذا النوع", "Suggested tools for this type"))
                }
            }
            .energyList()
            .navigationTitle(L.pick(lang, "وصل ملفك", "Your file arrived"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.pick(lang, "لاحقًا", "Later")) { dismiss() }
                }
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var query = ""

    private var accent: Color { Themes.accent(settings: store.settings) }
    private var visibleTools: [ToolDef] {
        store.settings.advancedMode ? ToolRegistry.all : ToolRegistry.all.filter { !$0.advanced }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                header
                if let pending = store.pendingDownloadURL {
                    NavigationLink {
                        DownloadView(mode: "مقطع", initialURL: pending)
                    } label: {
                        Label(L.pick(lang, "عندك رابط بانتظار التحميل، اضغط للمتابعة", "You have a link waiting to download. Tap to continue."), systemImage: "arrow.down.circle.fill")
                            .font(.subheadline.bold())
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(accent.opacity(0.15))
                            .cornerRadius(14)
                    }
                }
                if !query.isEmpty {
                    searchResults
                } else {
                    templates
                    if !store.favoriteTools.isEmpty { toolRow(title: L.pick(lang, "المفضلة", "Favorites"), ids: store.favoriteTools) }
                    if !store.recentTools.isEmpty { toolRow(title: L.pick(lang, "استخدمتها أخيرًا", "Recently used"), ids: store.recentTools) }
                    if !store.recipes.isEmpty { recipesSection }
                    ForEach(ToolCategory.allCases) { category in
                        categorySection(category)
                    }
                    undoButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .energyScreen()
        .navigationTitle("ENERGY")
        .searchable(text: $query, prompt: Text(L.pick(lang, "ابحث عن أداة", "Search for a tool")))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            BrandLogoView(height: 230)
            Text(L.pick(lang, "كل ملفاتك في مكان واحد", "All your files in one place"))
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(EnergyPalette.text)
            Text(L.pick(lang, "\(ToolRegistry.all.count) أداة تعمل على جهازك، والنت لقسم تحميل المقاطع فقط.", "\(ToolRegistry.all.count) tools work on your device. Only Video Downloads needs internet."))
                .font(.body)
                .foregroundStyle(EnergyPalette.muted)
            HStack(spacing: 12) {
                NavigationLink {
                    LibraryView(folder: Files.library, title: L.pick(lang, "المكتبة", "Library"))
                } label: {
                    Label(L.pick(lang, "افتح المكتبة", "Open library"), systemImage: "folder.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.energyPrimary)
                NavigationLink {
                    CatalogView()
                } label: {
                    Label(L.pick(lang, "كتالوج المزايا", "Feature Catalog"), systemImage: "square.grid.2x2.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.energySecondary)
            }
        }
        .padding(.top, 10)
    }

    private var searchResults: some View {
        let results = ToolRegistry.search(query).filter { store.settings.advancedMode || !$0.advanced }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L.pick(lang, "نتائج البحث: \(results.count)", "Search results: \(results.count)"))
            if results.isEmpty {
                Text(L.pick(lang, "لا توجد أداة بهذا الاسم، جرّب كلمة أقصر.", "No tool matches that name. Try a shorter word."))
                    .foregroundStyle(EnergyPalette.muted)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(results.prefix(120))) { tool in
                    NavigationLink { ToolHostView(tool: tool) } label: {
                        ToolCard(tool: tool, accent: accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L.pick(lang, "قوالب جاهزة", "Ready templates"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    templateCard(title: L.pick(lang, "دمج محاضرات", "Merge lectures"), detail: L.pick(lang, "اجمع محاضراتك في ملف واحد", "Combine your lectures into one file"),
                                 icon: "doc.on.doc.fill", toolID: "pdfMerge")
                    templateCard(title: L.pick(lang, "ضغط للإرسال", "Compress to send"), detail: L.pick(lang, "صغّر مستندًا قبل إرساله", "Shrink a document before sending it"),
                                 icon: "paperplane.fill", toolID: "pdfCompress")
                    templateCard(title: L.pick(lang, "صور واجب إلى مستند", "Homework photos to document"), detail: L.pick(lang, "صوّر الواجب وحوّله ملفًا", "Photograph the homework and turn it into a file"),
                                 icon: "camera.fill", toolID: "pdfFromImages")
                    templateCard(title: L.pick(lang, "مسح ورقة", "Scan a page"), detail: L.pick(lang, "امسح مستندًا بالكاميرا", "Scan a document with the camera"),
                                 icon: "doc.viewfinder.fill", toolID: "scanToPDF")
                }
            }
        }
    }

    private func templateCard(title: String, detail: String, icon: String, toolID: String) -> some View {
        NavigationLink {
            if let tool = ToolRegistry.tool(toolID) { ToolHostView(tool: tool) }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(.white)
                    .frame(width: 42, height: 42)
                    .background(accent)
                    .cornerRadius(12)
                Text(title).font(.subheadline.bold()).foregroundStyle(EnergyPalette.text)
                Text(detail).font(.caption).foregroundStyle(EnergyPalette.muted)
            }
            .frame(width: 160, alignment: .leading)
            .padding(12)
            .energyGlass(corner: 16)
        }
        .buttonStyle(.plain)
    }

    private func toolRow(title: String, ids: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: title)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(ids.compactMap { ToolRegistry.tool($0) }) { tool in
                        NavigationLink { ToolHostView(tool: tool) } label: {
                            ToolCard(tool: tool, accent: accent).frame(width: 170)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var recipesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: L.pick(lang, "وصفاتي المركبة", "My combined recipes"))
            ForEach(store.recipes) { recipe in
                NavigationLink {
                    RecipeRunView(recipe: recipe)
                } label: {
                    HStack {
                        Image(systemName: "wand.and.stars")
                            .foregroundColor(accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recipe.name).font(.subheadline.bold()).foregroundStyle(EnergyPalette.text)
                            Text(L.pick(lang, "\(recipe.toolIDs.count) خطوة متتالية", "\(recipe.toolIDs.count) steps in a row"))
                                .font(.caption).foregroundStyle(EnergyPalette.muted)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward").foregroundStyle(EnergyPalette.muted)
                    }
                    .padding(12)
                    .energyGlass(corner: 14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func categorySection(_ category: ToolCategory) -> some View {
        let tools = visibleTools.filter { $0.cat == category }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(category.localizedTitle(lang), systemImage: category.icon)
                    .font(.headline)
                Spacer()
                NavigationLink(L.pick(lang, "الكل (\(tools.count))", "All (\(tools.count))")) {
                    CategoryView(category: category)
                }
                .font(.subheadline)
            }
            .padding(.top, 8)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(tools.prefix(6))) { tool in
                    NavigationLink { ToolHostView(tool: tool) } label: {
                        ToolCard(tool: tool, accent: accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var undoButton: some View {
        Button {
            store.showToast(store.undoLast())
        } label: {
            Label(L.pick(lang, "تراجع عن آخر عملية", "Undo last operation"), systemImage: "arrow.uturn.backward.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.energySecondary)
        .padding(.top, 10)
    }
}

struct CategoryView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    let category: ToolCategory
    var body: some View {
        let tools = ToolRegistry.tools(in: category)
            .filter { store.settings.advancedMode || !$0.advanced }
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(tools) { tool in
                    NavigationLink { ToolHostView(tool: tool) } label: {
                        ToolCard(tool: tool, accent: Themes.accent(settings: store.settings))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .energyScreen()
        .navigationTitle(category.localizedTitle(store.settings.language))
    }
}

struct CatalogView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""

    private var lang: String { store.settings.language }

    var body: some View {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let results = trimmed.isEmpty ? [] : ToolRegistry.search(trimmed)
        List {
            Section {
                BrandLogoView(height: 132)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                VStack(alignment: .leading, spacing: 8) {
                    Text("ENERGY")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.3), radius: 12)
                    Text(L.t("appTagline", lang))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                    Text("ENE")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.35), radius: 10)
                        .padding(.top, 4)
                    Text(L.t("eneSubtitle", lang))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.ice)
                    Text(L.t("catalogIntro", lang))
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                    EnergyPill(text: "\(L.t("totalTools", lang)): \(ToolRegistry.all.count) \(L.t("toolsWord", lang))",
                               icon: "sparkles")
                    Text(L.t("countMethod", lang))
                        .font(.caption)
                        .foregroundStyle(EnergyPalette.muted)
                    Label(L.t("eneEmbedded", lang), systemImage: "bolt.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(EnergyPalette.ice)
                }
                .padding(.vertical, 6)
            }
            if trimmed.isEmpty {
                Section(L.t("allTools", lang)) {
                    ForEach(ToolCategory.allCases) { category in
                        NavigationLink { CategoryView(category: category) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: category.icon)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(EnergyPalette.text)
                                    .energyGlassCircle(size: 46)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(category.localizedTitle(lang))
                                        .font(.headline)
                                        .foregroundStyle(EnergyPalette.text)
                                    Text("\(ToolRegistry.tools(in: category).count) \(L.t("toolsWord", lang))")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(EnergyPalette.muted)
                                        .monospacedDigit()
                                }
                            }
                            .frame(minHeight: 56)
                        }
                    }
                }
                Section(L.t("familyBreakdown", lang)) {
                    ForEach(ToolRegistry.familyCounts, id: \.family) { item in
                        HStack {
                            Text(lang == "en" ? item.familyEN : item.family)
                                .foregroundStyle(EnergyPalette.text)
                            Spacer()
                            Text("\(item.count)")
                                .fontWeight(.bold)
                                .monospacedDigit()
                                .foregroundStyle(EnergyPalette.muted)
                        }
                        .frame(minHeight: 44)
                    }
                }
            } else {
                Section("\(L.t("results", lang)): \(results.count)") {
                    if results.isEmpty {
                        Text(L.t("noResults", lang))
                            .foregroundStyle(EnergyPalette.muted)
                    }
                    ForEach(Array(results.prefix(400))) { tool in
                        NavigationLink { ToolHostView(tool: tool) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tool.icon)
                                    .foregroundStyle(EnergyPalette.text)
                                    .energyGlassCircle(size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tool.localizedTitle(lang))
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(EnergyPalette.text)
                                    Text(tool.localizedSummary(lang))
                                        .font(.caption)
                                        .foregroundStyle(EnergyPalette.muted)
                                        .lineLimit(2)
                                }
                            }
                            .frame(minHeight: 52)
                        }
                    }
                    if results.count > 400 {
                        Text(lang == "en"
                             ? "Showing the first 400. Refine your search to narrow it down."
                             : "نعرض أول 400 نتيجة. ضيّق بحثك بكلمة أدق.")
                            .font(.caption)
                            .foregroundStyle(EnergyPalette.muted)
                    }
                }
            }
        }
        .energyList()
        .navigationTitle(L.t("catalog", lang))
        .searchable(text: $query, prompt: Text(L.t("searchCatalog", lang)))
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var showBackupImporter = false
    @State private var showRecipeCreator = false
    @State private var message: String? = nil
    @State private var shareItems: [URL] = []
    @State private var showShare = false

    var body: some View {
        Form {
            Section(L.t("language", store.settings.language)) {
                Picker(L.t("language", store.settings.language), selection: Binding(
                    get: { store.settings.language },
                    set: { store.settings.language = $0 }
                )) {
                    ForEach(L.languages, id: \.code) { item in
                        Text(item.name).tag(item.code)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section {
                VStack(spacing: 4) {
                    BrandLogoView(height: 128)
                    Text("ENE")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(EnergyPalette.text)
                        .shadow(color: .white.opacity(0.4), radius: 14)
                    Text(L.t("eneSubtitle", store.settings.language))
                        .font(.headline)
                        .foregroundStyle(EnergyPalette.ice)
                    Label(L.t("eneEmbedded", store.settings.language), systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(EnergyPalette.text)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                }
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 14, trailing: 16))
                .listRowBackground(Color.clear)
            }
            Section(store.settings.language == "en" ? "Glow accent" : "لمسة التوهج") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 14) {
                    ForEach(Themes.presets) { preset in
                        Button {
                            store.settings.themeName = preset.name
                            store.settings.appearance = "داكن"
                        } label: {
                            VStack(spacing: 7) {
                                Circle()
                                    .fill(preset.name == "مخصص" ? Color(hex: store.settings.customHex) : preset.color)
                                    .frame(width: 46, height: 46)
                                    .overlay(Circle().stroke(EnergyPalette.stroke, lineWidth: 1))
                                    .overlay(
                                        Circle().stroke(Color.white,
                                                        lineWidth: store.settings.themeName == preset.name ? 3 : 0)
                                            .padding(-4)
                                    )
                                    .shadow(color: .white.opacity(0.25), radius: 10)
                                Text(preset.localizedName(lang))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(EnergyPalette.text)
                            }
                            .frame(maxWidth: .infinity, minHeight: 76)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preset.localizedName(lang))
                        .accessibilityAddTraits(store.settings.themeName == preset.name ? .isSelected : [])
                    }
                }
                .padding(.vertical, 6)
                ColorPicker(store.settings.language == "en" ? "Custom glow" : "توهج مخصص",
                            selection: Binding(
                    get: { Color(hex: store.settings.customHex) },
                    set: { newColor in
                        store.settings.customHex = newColor.hexString
                        store.settings.themeName = "مخصص"
                    }
                ))
                .frame(minHeight: 44)
            }
            Section(L.pick(lang, "طريقة العرض", "Display")) {
                Toggle(L.pick(lang, "الوضع المتقدم (إظهار كل الأدوات)", "Advanced mode (show every tool)"), isOn: Binding(
                    get: { store.settings.advancedMode },
                    set: { store.settings.advancedMode = $0 }
                ))
                Text(store.settings.advancedMode
                     ? L.pick(lang, "كل الأدوات ظاهرة، بما فيها المتقدمة.", "Every tool is shown, including the advanced ones.")
                     : L.pick(lang, "الأدوات المتقدمة مخفية لتبسيط الواجهة، والأدوات الأساسية باقية.", "Advanced tools are hidden to keep things simple. The core tools remain."))
                    .font(.caption).foregroundStyle(EnergyPalette.muted)
            }
            Section(L.pick(lang, "الحماية", "Protection")) {
                Toggle(L.pick(lang, "قفل التطبيق بالبصمة", "Lock the app with biometrics"), isOn: Binding(
                    get: { store.settings.biometricLock },
                    set: { store.settings.biometricLock = $0 }
                ))
                Text(L.pick(lang, "عند التفعيل يطلب التطبيق بصمتك أو رمز الجهاز عند فتحه وبعد خروجه للخلفية.", "When on, the app asks for your biometrics or device passcode when it opens and after it goes to the background."))
                    .font(.caption).foregroundStyle(EnergyPalette.muted)
            }
            Section(L.pick(lang, "وصفات مركبة", "Combined recipes")) {
                Button {
                    showRecipeCreator = true
                } label: {
                    Label(L.pick(lang, "إنشاء وصفة جديدة", "Create a new recipe"), systemImage: "wand.and.stars")
                }
                ForEach(store.recipes) { recipe in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(recipe.name)
                            Text(L.pick(lang, "\(recipe.toolIDs.count) خطوة", "\(recipe.toolIDs.count) steps")).font(.caption).foregroundStyle(EnergyPalette.muted)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            store.deleteRecipe(recipe)
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
            Section(L.pick(lang, "نسخ احتياطي محلي", "Local backup")) {
                Button {
                    do {
                        let file = try store.exportBackup()
                        shareItems = [file]
                        showShare = true
                        message = L.pick(lang, "أنشأنا ملف النسخة الاحتياطية في المكتبة.", "We created the backup file in your library.")
                    } catch {
                        message = error.localizedDescription
                    }
                } label: {
                    Label(L.pick(lang, "تصدير الإعدادات والتوقيعات", "Export settings and signatures"), systemImage: "square.and.arrow.up.fill")
                }
                Button {
                    showBackupImporter = true
                } label: {
                    Label(L.pick(lang, "استيراد نسخة احتياطية", "Import a backup"), systemImage: "square.and.arrow.down.fill")
                }
            }
            Section(L.t("about", store.settings.language)) {
                Text("ENERGY").font(.headline)
                Text(L.t("appTagline", store.settings.language))
                    .font(.caption).foregroundStyle(EnergyPalette.muted)
                LabeledContent(L.t("totalTools", store.settings.language),
                               value: "\(ToolRegistry.all.count)")
                NavigationLink(L.t("about", store.settings.language)) { AboutView() }
                NavigationLink(L.t("privacy", store.settings.language)) { PrivacyView() }
                Button(L.t("replayOnboarding", store.settings.language)) {
                    store.settings.onboardingDone = false
                }
                .frame(minHeight: 44)
            }
            if let message = message {
                Section { Text(message).font(.subheadline) }
            }
        }
        .energyList()
        .navigationTitle(L.t("settings", store.settings.language))
        .sheet(isPresented: $showBackupImporter) {
            DocumentPicker(types: [.json, .data], allowsMultiple: false) { urls in
                if let url = urls.first {
                    do {
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        message = try store.importBackup(url)
                    } catch {
                        message = error.localizedDescription
                    }
                }
            }
        }
        .sheet(isPresented: $showRecipeCreator) {
            RecipeCreatorView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: shareItems)
        }
    }
}

struct RecipeCreatorView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var selected: [String] = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section(L.pick(lang, "اسم الوصفة", "Recipe name")) {
                    TextField(L.pick(lang, "مثال: تجهيز محاضرة", "Example: Prepare a lecture"), text: $name)
                }
                Section(L.pick(lang, "الخطوات بالترتيب الذي تختاره", "Steps in the order you choose")) {
                    ForEach(selected.compactMap { ToolRegistry.tool($0) }) { tool in
                        HStack {
                            Image(systemName: tool.icon)
                            Text(tool.localizedTitle(lang))
                            Spacer()
                            Button(role: .destructive) {
                                selected.removeAll { $0 == tool.id }
                            } label: { Image(systemName: "minus.circle.fill") }
                        }
                    }
                    if selected.isEmpty {
                        Text(L.pick(lang, "اختر أدوات من الأسفل، وستعمل واحدة بعد الأخرى على ناتج سابقتها.", "Pick tools below. Each one runs on the previous step’s output."))
                            .font(.caption).foregroundStyle(EnergyPalette.muted)
                    }
                }
                Section(L.pick(lang, "أضف خطوة", "Add a step")) {
                    ForEach(Array(ToolRegistry.search(query)
                        .filter { $0.input.needsFiles && !ToolEngine.specialIDs.contains($0.id) }
                        .prefix(80))) { tool in
                        Button {
                            selected.append(tool.id)
                        } label: {
                            Label(tool.localizedTitle(lang), systemImage: tool.icon)
                        }
                    }
                }
            }
            .energyList()
            .navigationTitle(L.pick(lang, "وصفة جديدة", "New recipe"))
            .searchable(text: $query, prompt: Text(L.t("searchTool", store.settings.language)))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.pick(lang, "إلغاء", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.pick(lang, "احفظ", "Save")) {
                        store.addRecipe(name: name.isEmpty ? L.pick(lang, "وصفة", "Recipe") : name, toolIDs: selected)
                        dismiss()
                    }
                    .disabled(selected.isEmpty)
                }
            }
        }
    }
}

struct RecipeRunView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    let recipe: Recipe
    @State private var inputs: [URL] = []
    @State private var showPicker = false
    @State private var running = false
    @State private var log: [String] = []
    @State private var outputs: [URL] = []
    @State private var showShare = false

    var body: some View {
        List {
            Section(L.pick(lang, "الخطوات", "Steps")) {
                ForEach(Array(recipe.toolIDs.enumerated()), id: \.offset) { pair in
                    Label(ToolRegistry.tool(pair.element)?.localizedTitle(lang) ?? pair.element,
                          systemImage: "\(pair.offset + 1).circle.fill")
                }
            }
            Section(L.pick(lang, "ملفات البداية", "Starting files")) {
                ForEach(inputs, id: \.path) { url in
                    Label(url.lastPathComponent, systemImage: "doc.fill")
                }
                Button {
                    showPicker = true
                } label: {
                    Label(L.pick(lang, "اختر ملفات البداية", "Choose starting files"), systemImage: "folder.badge.plus")
                }
            }
            Section {
                Button {
                    run()
                } label: {
                    if running {
                        HStack { ProgressView(); Text(L.pick(lang, "الوصفة تعمل الآن", "The recipe is running")) }
                    } else {
                        Label(L.pick(lang, "شغّل الوصفة", "Run the recipe"), systemImage: "play.circle.fill")
                    }
                }
                .disabled(inputs.isEmpty || running)
                if !outputs.isEmpty {
                    Button {
                        showShare = true
                    } label: {
                        Label(L.pick(lang, "مشاركة الناتج النهائي", "Share the final output"), systemImage: "square.and.arrow.up")
                    }
                }
            }
            if !log.isEmpty {
                Section(L.pick(lang, "سجل التنفيذ", "Run log")) {
                    ForEach(Array(log.enumerated()), id: \.offset) { pair in
                        Text(pair.element).font(.subheadline)
                    }
                }
            }
        }
        .energyList()
        .navigationTitle(recipe.name)
        .sheet(isPresented: $showPicker) {
            DocumentPicker(types: [.data], allowsMultiple: true) { urls in
                inputs = urls.compactMap { try? Files.copyIntoLibrary($0) }
                store.refreshLibrary()
            }
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: outputs)
        }
    }

    private func run() {
        running = true
        log = []
        outputs = []
        Task {
            var current = inputs
            for toolID in recipe.toolIDs {
                guard let tool = ToolRegistry.tool(toolID) else { continue }
                var params: [String: String] = [:]
                for param in tool.params { params[param.key] = param.def }
                do {
                    let result = try await ToolEngine.run(tool: tool, inputs: current,
                                                          params: params, text: "",
                                                          settings: store.settings)
                    log.append(L.pick(lang, "تمت خطوة \(tool.title): \(result.message)", "Finished step \(tool.localizedTitle(lang)): \(result.message)"))
                    if result.files.isEmpty {
                        log.append(L.pick(lang, "توقفت الوصفة لأن هذه الخطوة لم تنتج ملفًا للخطوة التالية.", "The recipe stopped because this step produced no file for the next step."))
                        break
                    }
                    current = result.files
                    outputs = result.files
                    store.recordUse(tool: tool, outputs: result.files)
                } catch {
                    log.append(L.pick(lang, "توقفت الوصفة عند \(tool.title): \(error.localizedDescription)", "The recipe stopped at \(tool.localizedTitle(lang)): \(error.localizedDescription)"))
                    break
                }
            }
            running = false
        }
    }
}
