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
    private var lang: String { store.settings.language }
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
                        Label(L.pick(lang, "سلة المحذوفات", "Trash"), systemImage: "trash.fill")
                    }
                    if !store.history.isEmpty {
                        NavigationLink {
                            HistoryView()
                        } label: {
                            Label(L.pick(lang, "سجل العمليات", "History"), systemImage: "clock.arrow.circlepath")
                        }
                    }
                }
            }
            Section {
                if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "folder.badge.plus")
                            .font(.largeTitle)
                            .foregroundStyle(EnergyPalette.muted)
                        Text(L.pick(lang, "هذا المجلد فارغ", "This folder is empty"))
                            .font(.headline)
                        Text(L.pick(lang, "استورد ملفات من جهازك أو اصنعها بأدوات التطبيق، وستجدها هنا.", "Import files from your device or make them with the app tools, and you will find them here."))
                            .font(.subheadline)
                            .foregroundStyle(EnergyPalette.muted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                }
                ForEach(items) { item in
                    row(item)
                }
            } footer: {
                Text(L.pick(lang, "\(items.count) عنصر في هذا المجلد", "\(items.count) items in this folder"))
            }
        }
        .energyList()
        .navigationTitle(title)
        .searchable(text: $query, prompt: Text(L.pick(lang, "ابحث في المكتبة", "Search the library")))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button { showImporter = true } label: {
                        Label(L.pick(lang, "استيراد من الجهاز", "Import from device"), systemImage: "folder.badge.plus")
                    }
                    Button { showPhotoImporter = true } label: {
                        Label(L.pick(lang, "استيراد من الصور", "Import from Photos"), systemImage: "photo.badge.plus")
                    }
                    Button { showNewFolder = true } label: {
                        Label(L.pick(lang, "مجلد جديد", "New folder"), systemImage: "folder.badge.plus.fill")
                    }
                    Divider()
                    Picker(L.pick(lang, "الفرز", "Sort"), selection: $sortMode) {
                        Text(L.pick(lang, "الأحدث", "Newest")).tag("الأحدث")
                        Text(L.pick(lang, "الاسم", "Name")).tag("الاسم")
                        Text(L.pick(lang, "الحجم", "Size")).tag("الحجم")
                        Text(L.pick(lang, "المفضلة أولًا", "Favorites first")).tag("المفضلة أولًا")
                    }
                    Picker(L.pick(lang, "التصفية", "Filter"), selection: $filterMode) {
                        ForEach(["الكل", "مستند", "صورة", "مقطع", "صوت", "أرشيف", "ملف"], id: \.self) { mode in
                            Text(FileKind.localizedLabel(mode, lang)).tag(mode)
                        }
                    }
                    Divider()
                    Button(selecting ? L.pick(lang, "إنهاء التحديد", "Finish selecting") : L.pick(lang, "تحديد متعدد", "Select multiple")) {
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
                    } label: { Label(L.pick(lang, "مشاركة", "Share"), systemImage: "square.and.arrow.up") }
                    Button {
                        zipSelected()
                    } label: { Label(L.pick(lang, "ضغط", "Compress"), systemImage: "archivebox.fill") }
                    Button(role: .destructive) {
                        for url in selectedURLs { store.moveToTrash(url) }
                        selected = []
                        selecting = false
                    } label: { Label(L.pick(lang, "حذف", "Delete"), systemImage: "trash.fill") }
                }
                .buttonStyle(.energyPrimary)
                .padding(12)
                .background(.ultraThinMaterial)
                .overlay(Rectangle().fill(Color.white.opacity(0.06)))
            }
        }
        .sheet(isPresented: $showImporter) {
            DocumentPicker(types: [.data], allowsMultiple: true) { urls in
                for url in urls { _ = try? Files.copyIntoLibrary(url) }
                store.refreshLibrary()
                if !urls.isEmpty { store.showToast(L.pick(lang, "استوردنا \(urls.count) ملف إلى المكتبة", "We imported \(urls.count) files into the library")) }
            }
        }
        .sheet(isPresented: $showPhotoImporter) {
            PhotoPicker(allowsMultiple: true, videosOnly: false) { urls in
                store.refreshLibrary()
                if !urls.isEmpty { store.showToast(L.pick(lang, "استوردنا \(urls.count) من صورك", "We imported \(urls.count) items from your photos")) }
            }
        }
        .alert(L.pick(lang, "مجلد جديد", "New folder"), isPresented: $showNewFolder) {
            TextField(L.pick(lang, "اسم المجلد", "Folder name"), text: $newFolderName)
            Button(L.pick(lang, "إنشاء", "Create")) {
                let dest = Files.uniqueURL(in: folder, name: Files.sanitize(newFolderName))
                Files.ensure(dest)
                newFolderName = ""
                store.refreshLibrary()
            }
            Button(L.pick(lang, "إلغاء", "Cancel"), role: .cancel) { newFolderName = "" }
        }
        .alert(L.pick(lang, "إعادة تسمية", "Rename"), isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField(L.pick(lang, "الاسم الجديد", "New name"), text: $renameText)
            Button(L.pick(lang, "حفظ", "Save")) {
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
            Button(L.pick(lang, "إلغاء", "Cancel"), role: .cancel) { renameTarget = nil }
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
            store.showToast(L.pick(lang, "ضغطنا \(urls.count) ملف في أرشيف واحد", "We compressed \(urls.count) files into one archive"))
            selected = []
            selecting = false
            store.refreshLibrary()
        } catch {
            store.showToast(error.localizedDescription)
        }
    }

    private func rowContent(_ item: LibraryItem) -> some View {
        let url = item.url
        return HStack(spacing: 12) {
            if selecting && !item.isFolder {
                Image(systemName: selected.contains(url.path) ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(selected.contains(url.path)
                                     ? Themes.accent(settings: store.settings) : .secondary)
            }
            Image(systemName: item.isFolder ? "folder.fill" : FileKind.icon(for: url))
                .foregroundStyle(EnergyPalette.text)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .lineLimit(2)
                Text(item.isFolder ? L.pick(lang, "مجلد", "Folder") : "\(FileKind.localizedLabel(FileKind.label(for: url), lang)) — \(Fmt.size(Fmt.size(of: url)))")
                    .font(.caption)
                    .foregroundStyle(EnergyPalette.muted)
            }
            Spacer()
            if store.isFavoriteFile(url) {
                Image(systemName: "star.fill").foregroundStyle(EnergyPalette.warning)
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
                Button { previewURL = url } label: { Label(L.pick(lang, "معاينة", "Preview"), systemImage: "eye.fill") }
                Button { suggestionFile = url } label: { Label(L.pick(lang, "أدوات مقترحة", "Suggested tools"), systemImage: "wand.and.stars") }
                Button {
                    shareItems = [url]
                    showShare = true
                } label: { Label(L.pick(lang, "مشاركة", "Share"), systemImage: "square.and.arrow.up") }
                Button {
                    exportItems = [url]
                    showExport = true
                } label: { Label(L.pick(lang, "حفظ في ملفات الجهاز", "Save to device Files"), systemImage: "folder.badge.plus") }
                if ["jpg", "jpeg", "png", "heic", "gif"].contains(url.pathExtension.lowercased()) {
                    Button { saveToPhotos(url) } label: {
                        Label(L.pick(lang, "حفظ في الصور", "Save to Photos"), systemImage: "photo.badge.arrow.down.fill")
                    }
                }
                Button {
                    store.toggleFavoriteFile(url)
                } label: {
                    Label(store.isFavoriteFile(url) ? L.pick(lang, "إزالة من المفضلة", "Remove from Favorites") : L.pick(lang, "إضافة للمفضلة", "Add to Favorites"),
                          systemImage: "star.fill")
                }
                Button {
                    let dest = Files.uniqueURL(in: url.deletingLastPathComponent(),
                                               name: url.deletingPathExtension().lastPathComponent + "-نسخة." + url.pathExtension)
                    try? FileManager.default.copyItem(at: url, to: dest)
                    store.refreshLibrary()
                } label: { Label(L.pick(lang, "تكرار", "Duplicate"), systemImage: "doc.on.doc.fill") }
            }
            Button {
                renameText = url.deletingPathExtension().lastPathComponent
                renameTarget = url
            } label: { Label(L.pick(lang, "إعادة تسمية", "Rename"), systemImage: "pencil") }
            Button(role: .destructive) {
                store.moveToTrash(url)
            } label: { Label(L.pick(lang, "نقل إلى السلة", "Move to Trash"), systemImage: "trash.fill") }
        }
        .swipeActions(edge: .leading) {
            if !item.isFolder {
                Button {
                    store.toggleFavoriteFile(url)
                } label: {
                    Label(L.pick(lang, "مفضلة", "Favorite"), systemImage: "star.fill")
                }
                .tint(EnergyPalette.warning)
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                store.moveToTrash(url)
            } label: {
                Label(L.pick(lang, "السلة", "Trash"), systemImage: "trash.fill")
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
                    store.showToast(success ? L.pick(lang, "حفظنا الصورة في مكتبة صورك", "We saved the image to your photo library") : L.pick(lang, "تعذر الحفظ في الصور", "The image could not be saved to Photos"))
                }
            }
        }
    }
}

struct TrashView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var body: some View {
        let files = Files.allFiles(under: Files.trash)
        List {
            if files.isEmpty {
                Text(L.pick(lang, "السلة فارغة. ما تحذفه من المكتبة يبقى هنا حتى تحذفه نهائيًا.", "The trash is empty. What you delete from the library stays here until you delete it for good."))
                    .foregroundStyle(EnergyPalette.muted)
            }
            ForEach(files, id: \.path) { url in
                HStack {
                    Image(systemName: FileKind.icon(for: url))
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: url))).font(.caption).foregroundStyle(EnergyPalette.muted)
                    }
                    Spacer()
                    Button(L.pick(lang, "استعادة", "Restore")) { store.restoreFromTrash(url) }
                        .buttonStyle(.energySecondary)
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
                        store.showToast(L.pick(lang, "أفرغنا السلة نهائيًا", "We emptied the trash for good"))
                    } label: {
                        Label(L.pick(lang, "إفراغ السلة نهائيًا", "Empty the trash for good"), systemImage: "trash.slash.fill")
                    }
                }
            }
        }
        .energyList()
        .navigationTitle(L.pick(lang, "سلة المحذوفات", "Trash"))
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var body: some View {
        List {
            ForEach(store.history) { entry in
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.toolTitle).font(.subheadline.bold())
                    Text(Fmt.date(entry.date)).font(.caption).foregroundStyle(EnergyPalette.muted)
                    if !entry.outputNames.isEmpty {
                        Text(entry.outputNames.joined(separator: lang == "en" ? ", " : "، "))
                            .font(.caption).foregroundStyle(EnergyPalette.muted).lineLimit(2)
                    }
                }
            }
        }
        .energyList()
        .navigationTitle(L.pick(lang, "سجل العمليات", "History"))
    }
}
