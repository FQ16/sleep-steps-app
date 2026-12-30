import SwiftUI
import UniformTypeIdentifiers
import Photos

struct LibraryItem: Identifiable {
    let url: URL
    let isFolder: Bool
    var id: String { url.path }
}

struct LibraryView: View {
    @EnvironmentObject var store: Store
    let folder: URL
    let title: String
    @State private var query = ""
    @State private var sortMode = "الأحدث"
    @State private var filterMode = "الكل"
    @State private var showImporter = false
    @State private var showPhotoImporter = false
    @State private var showNewFolder = false
    @State private var newFolderName = ""
    @State private var renameTarget: URL? = nil
    @State private var renameText = ""
    @State private var previewURL: URL? = nil
    @State private var shareItems: [URL] = []
    @State private var showShare = false
    @State private var exportItems: [URL] = []
    @State private var showExport = false
    @State private var selecting = false
    @State private var selected: Set<String> = []
    @State private var suggestionFile: URL? = nil

    private var items: [LibraryItem] {
        _ = store.libraryVersion
        Files.ensure(folder)
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey])) ?? []
        var list = contents.map { url -> LibraryItem in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            return LibraryItem(url: url, isFolder: isDir)
        }
        if !query.isEmpty {
            list = list.filter { $0.url.lastPathComponent.localizedCaseInsensitiveContains(query) }
        }
        if filterMode != "الكل" {
            list = list.filter { $0.isFolder || FileKind.label(for: $0.url) == filterMode }
        }
        switch sortMode {
        case "الاسم": list.sort { $0.url.lastPathComponent < $1.url.lastPathComponent }
        case "الحجم": list.sort { Fmt.size(of: $0.url) > Fmt.size(of: $1.url) }
        case "المفضلة أولًا":
            list.sort { store.isFavoriteFile($0.url) && !store.isFavoriteFile($1.url) }
        default:
            list.sort {
                let a = (try? $0.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                let b = (try? $1.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                return a > b
            }
        }
        return list.sorted { $0.isFolder && !$1.isFolder }
    }

    var body: some View {
        List {
            if folder.path == Files.library.path {
                Section {
                    NavigationLink {
                        TrashView()
                    } label: {
                        Label("سلة المحذوفات", systemImage: "trash.fill")
                    }
                    if !store.history.isEmpty {
                        NavigationLink {
                            HistoryView()
                        } label: {
                            Label("سجل العمليات", systemImage: "clock.arrow.circlepath")
                        }
                    }
                }
            }
            Section {
                if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "folder.badge.plus")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("هذا المجلد فارغ")
                            .font(.headline)
                        Text("استورد ملفات من جهازك أو اصنعها بأدوات التطبيق، وستجدها هنا.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
                ForEach(items) { item in
                    row(item)
                }
            } footer: {
                Text("\(items.count) عنصر في هذا المجلد")
            }
        }
        .navigationTitle(title)
        .searchable(text: $query, prompt: "ابحث في المكتبة")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showImporter = true } label: {
                        Label("استيراد من الجهاز", systemImage: "folder.badge.plus")
                    }
                    Button { showPhotoImporter = true } label: {
                        Label("استيراد من الصور", systemImage: "photo.badge.plus")
                    }
                    Button { showNewFolder = true } label: {
                        Label("مجلد جديد", systemImage: "folder.badge.plus.fill")
                    }
                    Divider()
                    Picker("الفرز", selection: $sortMode) {
                        Text("الأحدث").tag("الأحدث")
                        Text("الاسم").tag("الاسم")
                        Text("الحجم").tag("الحجم")
                        Text("المفضلة أولًا").tag("المفضلة أولًا")
                    }
                    Picker("التصفية", selection: $filterMode) {
                        ForEach(["الكل", "مستند", "صورة", "مقطع", "صوت", "أرشيف", "ملف"], id: \.self) { mode in
                            Text(mode).tag(mode)
                        }
                    }
                    Divider()
                    Button(selecting ? "إنهاء التحديد" : "تحديد متعدد") {
                        selecting.toggle()
                        selected = []
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selecting && !selected.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        shareItems = selectedURLs
                        showShare = true
                    } label: { Label("مشاركة", systemImage: "square.and.arrow.up") }
                    Button {
                        zipSelected()
                    } label: { Label("ضغط", systemImage: "archivebox.fill") }
                    Button(role: .destructive) {
                        for url in selectedURLs { store.moveToTrash(url) }
                        selected = []
                        selecting = false
                    } label: { Label("حذف", systemImage: "trash.fill") }
                }
                .buttonStyle(.borderedProminent)
                .padding(12)
                .background(.bar)
            }
        }
        .sheet(isPresented: $showImporter) {
            DocumentPicker(types: [.data], allowsMultiple: true) { urls in
                for url in urls { _ = try? Files.copyIntoLibrary(url) }
                store.refreshLibrary()
                if !urls.isEmpty { store.showToast("استوردنا \(urls.count) ملف إلى المكتبة") }
            }
        }
        .sheet(isPresented: $showPhotoImporter) {
            PhotoPicker(allowsMultiple: true, videosOnly: false) { urls in
                store.refreshLibrary()
                if !urls.isEmpty { store.showToast("استوردنا \(urls.count) من صورك") }
            }
        }
        .alert("مجلد جديد", isPresented: $showNewFolder) {
            TextField("اسم المجلد", text: $newFolderName)
            Button("إنشاء") {
                let dest = Files.uniqueURL(in: folder, name: Files.sanitize(newFolderName))
                Files.ensure(dest)
                newFolderName = ""
                store.refreshLibrary()
            }
            Button("إلغاء", role: .cancel) { newFolderName = "" }
        }
        .alert("إعادة تسمية", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("الاسم الجديد", text: $renameText)
            Button("حفظ") {
                if let target = renameTarget {
                    let ext = target.pathExtension
                    var name = Files.sanitize(renameText)
                    if !ext.isEmpty && !name.hasSuffix("." + ext) { name += "." + ext }
                    let dest = Files.uniqueURL(in: target.deletingLastPathComponent(), name: name)
                    try? FileManager.default.moveItem(at: target, to: dest)
                    store.refreshLibrary()
                }
                renameTarget = nil
            }
            Button("إلغاء", role: .cancel) { renameTarget = nil }
        }
        .sheet(item: Binding(
            get: { previewURL.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { previewURL = nil } }
        )) { item in
            QuickLookPreview(url: item.url)
                .ignoresSafeArea()
        }
        .sheet(item: Binding(
            get: { suggestionFile.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { suggestionFile = nil } }
        )) { item in
            ImportSuggestionView(file: item.url)
                .environmentObject(store)
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .sheet(isPresented: $showExport) { ExportPicker(urls: exportItems) }
    }

    private var selectedURLs: [URL] {
        items.filter { selected.contains($0.url.path) && !$0.isFolder }.map { $0.url }
    }

    private func zipSelected() {
        let urls = selectedURLs
        guard !urls.isEmpty else { return }
        do {
            let data = try ZipTools.create(files: urls, level: 2)
            let dest = Files.outputURL(base: "ملفات-محددة", suffix: "أرشيف", ext: "zip")
            try Files.write(data, to: dest)
            store.showToast("ضغطنا \(urls.count) ملف في أرشيف واحد")
            selected = []
            selecting = false
            store.refreshLibrary()
        } catch {
            store.showToast(error.localizedDescription)
        }
    }

    private func rowContent(_ item: LibraryItem) -> some View {
        let url = item.url
        HStack(spacing: 12) {
            if selecting && !item.isFolder {
                Image(systemName: selected.contains(url.path) ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(selected.contains(url.path)
                                     ? Themes.accent(settings: store.settings) : .secondary)
            }
            Image(systemName: item.isFolder ? "folder.fill" : FileKind.icon(for: url))
                .foregroundColor(Themes.accent(settings: store.settings))
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .lineLimit(2)
                Text(item.isFolder ? "مجلد" : "\(FileKind.label(for: url)) — \(Fmt.size(Fmt.size(of: url)))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            if store.isFavoriteFile(url) {
                Image(systemName: "star.fill").foregroundColor(.yellow)
            }
        }
    }

    @ViewBuilder
    private func row(_ item: LibraryItem) -> some View {
        let url = item.url
        Group {
            if item.isFolder && !selecting {
                NavigationLink {
                    LibraryView(folder: url, title: url.lastPathComponent)
                } label: {
                    rowContent(item)
                }
            } else {
                rowContent(item)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selecting && !item.isFolder {
                            if selected.contains(url.path) { selected.remove(url.path) }
                            else { selected.insert(url.path) }
                        } else if !item.isFolder {
                            previewURL = url
                        }
                    }
            }
        }
        .contextMenu {
            if !item.isFolder {
                Button { previewURL = url } label: { Label("معاينة", systemImage: "eye.fill") }
                Button { suggestionFile = url } label: { Label("أدوات مقترحة", systemImage: "wand.and.stars") }
                Button {
                    shareItems = [url]
                    showShare = true
                } label: { Label("مشاركة", systemImage: "square.and.arrow.up") }
                Button {
                    exportItems = [url]
                    showExport = true
                } label: { Label("حفظ في ملفات الجهاز", systemImage: "folder.badge.plus") }
                if ["jpg", "jpeg", "png", "heic", "gif"].contains(url.pathExtension.lowercased()) {
                    Button { saveToPhotos(url) } label: {
                        Label("حفظ في الصور", systemImage: "photo.badge.arrow.down.fill")
                    }
                }
                Button {
                    store.toggleFavoriteFile(url)
                } label: {
                    Label(store.isFavoriteFile(url) ? "إزالة من المفضلة" : "إضافة للمفضلة",
                          systemImage: "star.fill")
                }
                Button {
                    let dest = Files.uniqueURL(in: url.deletingLastPathComponent(),
                                               name: url.deletingPathExtension().lastPathComponent + "-نسخة." + url.pathExtension)
                    try? FileManager.default.copyItem(at: url, to: dest)
                    store.refreshLibrary()
                } label: { Label("تكرار", systemImage: "doc.on.doc.fill") }
            }
            Button {
                renameText = url.deletingPathExtension().lastPathComponent
                renameTarget = url
            } label: { Label("إعادة تسمية", systemImage: "pencil") }
            Button(role: .destructive) {
                store.moveToTrash(url)
            } label: { Label("نقل إلى السلة", systemImage: "trash.fill") }
        }
        .swipeActions(edge: .leading) {
            if !item.isFolder {
                Button {
                    store.toggleFavoriteFile(url)
                } label: {
                    Label("مفضلة", systemImage: "star.fill")
                }
                .tint(.yellow)
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                store.moveToTrash(url)
            } label: {
                Label("السلة", systemImage: "trash.fill")
            }
        }
    }

    private func saveToPhotos(_ url: URL) {
        guard let image = UIImage(contentsOfFile: url.path) else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, _ in
                Task { @MainActor in
                    store.showToast(success ? "حفظنا الصورة في مكتبة صورك" : "تعذر الحفظ في الصور")
                }
            }
        }
    }
}

struct TrashView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let files = Files.allFiles(under: Files.trash)
        List {
            if files.isEmpty {
                Text("السلة فارغة. ما تحذفه من المكتبة يبقى هنا حتى تحذفه نهائيًا.")
                    .foregroundColor(.secondary)
            }
            ForEach(files, id: \.path) { url in
                HStack {
                    Image(systemName: FileKind.icon(for: url))
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: url))).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("استعادة") { store.restoreFromTrash(url) }
                        .buttonStyle(.bordered)
                    Button(role: .destructive) { store.deleteForever(url) } label: {
                        Image(systemName: "trash.slash.fill")
                    }
                }
            }
            if !files.isEmpty {
                Section {
                    Button(role: .destructive) {
                        for url in files { try? FileManager.default.removeItem(at: url) }
                        store.refreshLibrary()
                        store.showToast("أفرغنا السلة نهائيًا")
                    } label: {
                        Label("إفراغ السلة نهائيًا", systemImage: "trash.slash.fill")
                    }
                }
            }
        }
        .navigationTitle("سلة المحذوفات")
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List {
            ForEach(store.history) { entry in
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.toolTitle).font(.subheadline.bold())
                    Text(Fmt.date(entry.date)).font(.caption).foregroundColor(.secondary)
                    if !entry.outputNames.isEmpty {
                        Text(entry.outputNames.joined(separator: "، "))
                            .font(.caption).foregroundColor(.secondary).lineLimit(2)
                    }
                }
            }
        }
        .navigationTitle("سجل العمليات")
    }
}
