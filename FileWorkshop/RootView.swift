import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject var store: Store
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
    @Environment(\.dismiss) var dismiss
    let file: URL
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(file.lastPathComponent, systemImage: "doc.fill")
                    Text("الحجم: \(Fmt.size(Fmt.size(of: file)))")
                        .foregroundColor(.secondary)
                } header: {
                    Text("ملف مستورد جديد")
                }
                Section {
                    ForEach(ToolRegistry.suggested(forExtension: file.pathExtension)) { tool in
                        NavigationLink {
                            ToolHostView(tool: tool, presetInputs: [file])
                        } label: {
                            Label(tool.title, systemImage: tool.icon)
                        }
                    }
                } header: {
                    Text("أدوات مقترحة لهذا النوع")
                }
            }
            .navigationTitle("وصل ملفك")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("لاحقًا") { dismiss() }
                }
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""

    private var accent: Color { Themes.accent(settings: store.settings) }
    private var visibleTools: [ToolDef] {
        store.settings.advancedMode ? ToolRegistry.all : ToolRegistry.all.filter { !$0.advanced }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                header
                if let pending = store.pendingDownloadURL {
                    NavigationLink {
                        DownloadView(mode: "مقطع", initialURL: pending)
                    } label: {
                        Label("عندك رابط بانتظار التحميل، اضغط للمتابعة", systemImage: "arrow.down.circle.fill")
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
                    if !store.favoriteTools.isEmpty { toolRow(title: "المفضلة", ids: store.favoriteTools) }
                    if !store.recentTools.isEmpty { toolRow(title: "استخدمتها أخيرًا", ids: store.recentTools) }
                    if !store.recipes.isEmpty { recipesSection }
                    ForEach(ToolCategory.allCases) { category in
                        categorySection(category)
                    }
                    undoButton
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("ENERGY")
        .searchable(text: $query, prompt: "ابحث عن أداة")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("كل ملفاتك في مكان واحد")
                .font(.title2.bold())
            Text("\(ToolRegistry.all.count) أداة تعمل على جهازك، والنت لقسم تحميل المقاطع فقط.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            HStack(spacing: 10) {
                NavigationLink {
                    LibraryView(folder: Files.library, title: "المكتبة")
                } label: {
                    Label("افتح المكتبة", systemImage: "folder.fill")
                }
                .buttonStyle(.borderedProminent)
                NavigationLink {
                    CatalogView()
                } label: {
                    Label("كتالوج المزايا", systemImage: "list.number")
                }
                .buttonStyle(.bordered)
            }
            .padding(.top, 4)
        }
        .padding(.top, 6)
    }

    private var searchResults: some View {
        let results = ToolRegistry.search(query).filter { store.settings.advancedMode || !$0.advanced }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "نتائج البحث: \(results.count)")
            if results.isEmpty {
                Text("لا توجد أداة بهذا الاسم، جرّب كلمة أقصر.")
                    .foregroundColor(.secondary)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(results) { tool in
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
            SectionTitle(title: "قوالب جاهزة")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    templateCard(title: "دمج محاضرات", detail: "اجمع محاضراتك في ملف واحد",
                                 icon: "doc.on.doc.fill", toolID: "pdfMerge")
                    templateCard(title: "ضغط للإرسال", detail: "صغّر مستندًا قبل إرساله",
                                 icon: "paperplane.fill", toolID: "pdfCompress")
                    templateCard(title: "صور واجب إلى مستند", detail: "صوّر الواجب وحوّله ملفًا",
                                 icon: "camera.fill", toolID: "pdfFromImages")
                    templateCard(title: "مسح ورقة", detail: "امسح مستندًا بالكاميرا",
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
                Text(title).font(.subheadline.bold()).foregroundColor(.primary)
                Text(detail).font(.caption).foregroundColor(.secondary)
            }
            .frame(width: 160, alignment: .leading)
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(16)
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
            SectionTitle(title: "وصفاتي المركبة")
            ForEach(store.recipes) { recipe in
                NavigationLink {
                    RecipeRunView(recipe: recipe)
                } label: {
                    HStack {
                        Image(systemName: "wand.and.stars")
                            .foregroundColor(accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(recipe.name).font(.subheadline.bold()).foregroundColor(.primary)
                            Text("\(recipe.toolIDs.count) خطوة متتالية")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.left").foregroundColor(.secondary)
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func categorySection(_ category: ToolCategory) -> some View {
        let tools = visibleTools.filter { $0.cat == category }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(category.title, systemImage: category.icon)
                    .font(.headline)
                Spacer()
                NavigationLink("الكل (\(tools.count))") {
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
            Label("تراجع عن آخر عملية", systemImage: "arrow.uturn.backward.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .padding(.top, 10)
    }
}

struct CategoryView: View {
    @EnvironmentObject var store: Store
    let category: ToolCategory
    var body: some View {
        let tools = ToolRegistry.tools(in: category)
            .filter { store.settings.advancedMode || !$0.advanced }
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(tools) { tool in
                    NavigationLink { ToolHostView(tool: tool) } label: {
                        ToolCard(tool: tool, accent: Themes.accent(settings: store.settings))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(category.localizedTitle(store.settings.language))
    }
}

struct CatalogView: View {
    @EnvironmentObject var store: Store
    @State private var query = ""
    var body: some View {
        let tools = ToolRegistry.search(query)
        List {
            Section {
                Text("ENERGY").font(.title2.bold())
                Text(L.t("appTagline", store.settings.language))
                    .foregroundColor(.secondary)
                Text(L.t("catalogIntro", store.settings.language))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text("\(L.t("totalTools", store.settings.language)): \(ToolRegistry.all.count) \(L.t("toolsWord", store.settings.language))")
                    .font(.headline)
                Text(L.t("countMethod", store.settings.language))
                    .font(.caption).foregroundColor(.secondary)
            }
            Section(L.t("familyBreakdown", store.settings.language)) {
                ForEach(ToolRegistry.familyCounts, id: \.family) { item in
                    HStack {
                        Text(store.settings.language == "en" ? item.familyEN : item.family)
                        Spacer()
                        Text("\(item.count)").bold().monospacedDigit()
                    }
                }
            }
            ForEach(ToolCategory.allCases) { category in
                let inCategory = tools.filter { $0.cat == category }
                if !inCategory.isEmpty {
                    Section("\(category.localizedTitle(store.settings.language)) — \(ToolRegistry.tools(in: category).count)") {
                        ForEach(Array(inCategory.enumerated()), id: \.element.id) { pair in
                            NavigationLink {
                                ToolHostView(tool: pair.element)
                            } label: {
                                HStack(spacing: 12) {
                                    Text("\(ToolRegistry.indexOfID[pair.element.id] ?? 0)")
                                        .font(.caption.bold())
                                        .foregroundColor(.secondary)
                                        .frame(width: 34)
                                    Image(systemName: pair.element.icon)
                                        .foregroundColor(Themes.accent(settings: store.settings))
                                        .frame(width: 26)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pair.element.localizedTitle(store.settings.language)).font(.subheadline.bold())
                                        Text(pair.element.localizedSummary(store.settings.language))
                                            .font(.caption).foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(L.t("catalog", store.settings.language))
        .searchable(text: $query, prompt: L.t("searchCatalog", store.settings.language))
    }

}

struct SettingsView: View {
    @EnvironmentObject var store: Store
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
            Section(L.t("pcAI", store.settings.language)) {
                Text(L.t("pcAIHint", store.settings.language))
                    .font(.caption).foregroundColor(.secondary)
                TextField(L.t("pcURL", store.settings.language), text: Binding(
                    get: { store.settings.pcAIURL },
                    set: { store.settings.pcAIURL = $0 }
                ))
                .keyboardType(.URL)
                .autocorrectionDisabled()
                TextField(L.t("pcModel", store.settings.language), text: Binding(
                    get: { store.settings.pcAIModel },
                    set: { store.settings.pcAIModel = $0 }
                ))
                .autocorrectionDisabled()
                Text(L.t("pcSetup", store.settings.language))
                    .font(.caption).foregroundColor(.secondary)
                Button {
                    let settings = store.settings
                    Task {
                        do {
                            let answer = try await AIEngine.callPC(
                                settings: settings,
                                system: "You are ENE inside ENERGY. Reply briefly.",
                                prompt: "Reply with one short word to confirm you are ready.")
                            message = answer
                        } catch {
                            message = error.localizedDescription
                        }
                    }
                } label: {
                    Label(L.t("testConnection", store.settings.language),
                          systemImage: "desktopcomputer")
                        .frame(minHeight: 44)
                }
            }
            Section("المظهر") {
                Picker("الوضع", selection: Binding(
                    get: { store.settings.appearance },
                    set: { store.settings.appearance = $0 }
                )) {
                    Text("حسب الجهاز").tag("حسب الجهاز")
                    Text("فاتح").tag("فاتح")
                    Text("داكن").tag("داكن")
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                    ForEach(Themes.presets) { preset in
                        Button {
                            store.settings.themeName = preset.name
                        } label: {
                            VStack(spacing: 5) {
                                Circle()
                                    .fill(preset.name == "مخصص" ? Color(hex: store.settings.customHex) : preset.color)
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Circle().stroke(Color.primary,
                                                        lineWidth: store.settings.themeName == preset.name ? 3 : 0)
                                    )
                                Text(preset.name).font(.caption2).foregroundColor(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
                ColorPicker("لون مخصص", selection: Binding(
                    get: { Color(hex: store.settings.customHex) },
                    set: { newColor in
                        store.settings.customHex = newColor.hexString
                        store.settings.themeName = "مخصص"
                    }
                ))
            }
            Section("طريقة العرض") {
                Toggle("الوضع المتقدم (إظهار كل الأدوات)", isOn: Binding(
                    get: { store.settings.advancedMode },
                    set: { store.settings.advancedMode = $0 }
                ))
                Text(store.settings.advancedMode
                     ? "كل الأدوات ظاهرة، بما فيها المتقدمة."
                     : "الأدوات المتقدمة مخفية لتبسيط الواجهة، والأدوات الأساسية باقية.")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section("الحماية") {
                Toggle("قفل التطبيق بالبصمة", isOn: Binding(
                    get: { store.settings.biometricLock },
                    set: { store.settings.biometricLock = $0 }
                ))
                Text("عند التفعيل يطلب التطبيق بصمتك أو رمز الجهاز عند فتحه وبعد خروجه للخلفية.")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section("وصفات مركبة") {
                Button {
                    showRecipeCreator = true
                } label: {
                    Label("إنشاء وصفة جديدة", systemImage: "wand.and.stars")
                }
                ForEach(store.recipes) { recipe in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(recipe.name)
                            Text("\(recipe.toolIDs.count) خطوة").font(.caption).foregroundColor(.secondary)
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
            Section("نسخ احتياطي محلي") {
                Button {
                    do {
                        let file = try store.exportBackup()
                        shareItems = [file]
                        showShare = true
                        message = "أنشأنا ملف النسخة الاحتياطية في المكتبة."
                    } catch {
                        message = error.localizedDescription
                    }
                } label: {
                    Label("تصدير الإعدادات والتوقيعات", systemImage: "square.and.arrow.up.fill")
                }
                Button {
                    showBackupImporter = true
                } label: {
                    Label("استيراد نسخة احتياطية", systemImage: "square.and.arrow.down.fill")
                }
            }
            Section(L.t("about", store.settings.language)) {
                Text("ENERGY").font(.headline)
                Text(L.t("appTagline", store.settings.language))
                    .font(.caption).foregroundColor(.secondary)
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
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var selected: [String] = []
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                Section("اسم الوصفة") {
                    TextField("مثال: تجهيز محاضرة", text: $name)
                }
                Section("الخطوات بالترتيب الذي تختاره") {
                    ForEach(selected.compactMap { ToolRegistry.tool($0) }) { tool in
                        HStack {
                            Image(systemName: tool.icon)
                            Text(tool.title)
                            Spacer()
                            Button(role: .destructive) {
                                selected.removeAll { $0 == tool.id }
                            } label: { Image(systemName: "minus.circle.fill") }
                        }
                    }
                    if selected.isEmpty {
                        Text("اختر أدوات من الأسفل، وستعمل واحدة بعد الأخرى على ناتج سابقتها.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                Section("أضف خطوة") {
                    ForEach(Array(ToolRegistry.search(query)
                        .filter { $0.input.needsFiles && !ToolEngine.specialIDs.contains($0.id) }
                        .prefix(80))) { tool in
                        Button {
                            selected.append(tool.id)
                        } label: {
                            Label(tool.title, systemImage: tool.icon)
                        }
                    }
                }
            }
            .navigationTitle("وصفة جديدة")
            .searchable(text: $query, prompt: L.t("searchTool", store.settings.language))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("احفظ") {
                        store.addRecipe(name: name.isEmpty ? "وصفة" : name, toolIDs: selected)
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
    let recipe: Recipe
    @State private var inputs: [URL] = []
    @State private var showPicker = false
    @State private var running = false
    @State private var log: [String] = []
    @State private var outputs: [URL] = []
    @State private var showShare = false

    var body: some View {
        List {
            Section("الخطوات") {
                ForEach(Array(recipe.toolIDs.enumerated()), id: \.offset) { pair in
                    Label(ToolRegistry.tool(pair.element)?.title ?? pair.element,
                          systemImage: "\(pair.offset + 1).circle.fill")
                }
            }
            Section("ملفات البداية") {
                ForEach(inputs, id: \.path) { url in
                    Label(url.lastPathComponent, systemImage: "doc.fill")
                }
                Button {
                    showPicker = true
                } label: {
                    Label("اختر ملفات البداية", systemImage: "folder.badge.plus")
                }
            }
            Section {
                Button {
                    run()
                } label: {
                    if running {
                        HStack { ProgressView(); Text("الوصفة تعمل الآن") }
                    } else {
                        Label("شغّل الوصفة", systemImage: "play.circle.fill")
                    }
                }
                .disabled(inputs.isEmpty || running)
                if !outputs.isEmpty {
                    Button {
                        showShare = true
                    } label: {
                        Label("مشاركة الناتج النهائي", systemImage: "square.and.arrow.up")
                    }
                }
            }
            if !log.isEmpty {
                Section("سجل التنفيذ") {
                    ForEach(Array(log.enumerated()), id: \.offset) { pair in
                        Text(pair.element).font(.subheadline)
                    }
                }
            }
        }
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
                    log.append("تمت خطوة \(tool.title): \(result.message)")
                    if result.files.isEmpty {
                        log.append("توقفت الوصفة لأن هذه الخطوة لم تنتج ملفًا للخطوة التالية.")
                        break
                    }
                    current = result.files
                    outputs = result.files
                    store.recordUse(tool: tool, outputs: result.files)
                } catch {
                    log.append("توقفت الوصفة عند \(tool.title): \(error.localizedDescription)")
                    break
                }
            }
            running = false
        }
    }
}
