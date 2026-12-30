import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import QuickLook

struct DocumentPicker: UIViewControllerRepresentable {
    let types: [UTType]
    let allowsMultiple: Bool
    let onPick: ([URL]) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = allowsMultiple
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick([])
        }
    }
}

struct ExportPicker: UIViewControllerRepresentable {
    let urls: [URL]
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator: NSObject, UIDocumentPickerDelegate {}
}

struct PhotoPicker: UIViewControllerRepresentable {
    let allowsMultiple: Bool
    let videosOnly: Bool
    let onPick: ([URL]) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = allowsMultiple ? 0 : 1
        config.filter = videosOnly ? .videos : .any(of: [.images, .videos])
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            if results.isEmpty { onPick([]); return }
            var urls: [URL] = []
            let group = DispatchGroup()
            for result in results {
                let provider = result.itemProvider
                let type = provider.registeredTypeIdentifiers.first { id in
                    UTType(id)?.conforms(to: .image) == true || UTType(id)?.conforms(to: .movie) == true
                } ?? provider.registeredTypeIdentifiers.first
                guard let type = type else { continue }
                group.enter()
                provider.loadFileRepresentation(forTypeIdentifier: type) { url, _ in
                    if let url = url {
                        let ext = UTType(type)?.preferredFilenameExtension ?? url.pathExtension
                        let name = "من-الصور-\(UUID().uuidString.prefix(8)).\(ext)"
                        let dest = Files.uniqueURL(in: Files.library, name: name)
                        if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                            urls.append(dest)
                        }
                    }
                    group.leave()
                }
            }
            group.notify(queue: .main) { self.onPick(urls) }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(url: url) }
    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

/// اختيار ملفات من مكتبة التطبيق نفسها
struct LibraryPickerView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let allowsMultiple: Bool
    let onPick: ([URL]) -> Void
    @State private var selected: Set<String> = []
    @State private var query = ""

    private var files: [URL] {
        var all = Files.allFiles(under: Files.library)
        if !query.isEmpty {
            all = all.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
        }
        return all.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    var body: some View {
        NavigationStack {
            List {
                if files.isEmpty {
                    Text("المكتبة فارغة، اختر ملفًا من جهازك بدلًا من ذلك.")
                        .foregroundColor(.secondary)
                }
                ForEach(files, id: \.path) { url in
                    Button {
                        if allowsMultiple {
                            if selected.contains(url.path) { selected.remove(url.path) }
                            else { selected.insert(url.path) }
                        } else {
                            onPick([url])
                            dismiss()
                        }
                    } label: {
                        HStack {
                            Image(systemName: FileKind.icon(for: url))
                            VStack(alignment: .leading) {
                                Text(url.lastPathComponent).foregroundColor(.primary)
                                Text(Fmt.size(Fmt.size(of: url)))
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            if selected.contains(url.path) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(Themes.accent(settings: store.settings))
                            }
                        }
                    }
                }
            }
            .navigationTitle("من المكتبة")
            .searchable(text: $query, prompt: "ابحث في المكتبة")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                if allowsMultiple {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("اختر (\(selected.count))") {
                            onPick(files.filter { selected.contains($0.path) })
                            dismiss()
                        }
                        .disabled(selected.isEmpty)
                    }
                }
            }
        }
    }
}

enum FileKind {
    static func icon(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "pdf": return "doc.richtext.fill"
        case "jpg", "jpeg", "png", "heic", "gif", "webp", "tiff": return "photo.fill"
        case "mp4", "mov", "m4v": return "play.rectangle.fill"
        case "mp3", "m4a", "wav", "aac", "caf": return "waveform"
        case "zip", "tar": return "archivebox.fill"
        case "docx": return "doc.text.fill"
        case "xlsx", "csv": return "tablecells.fill"
        case "pptx": return "rectangle.on.rectangle.angled.fill"
        case "fwenc": return "lock.fill"
        case "txt", "md", "json", "html": return "doc.plaintext.fill"
        default: return "doc.fill"
        }
    }
    static func label(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "pdf": return "مستند"
        case "jpg", "jpeg", "png", "heic", "gif", "webp", "tiff": return "صورة"
        case "mp4", "mov", "m4v": return "مقطع"
        case "mp3", "m4a", "wav", "aac", "caf": return "صوت"
        case "zip", "tar": return "أرشيف"
        default: return "ملف"
        }
    }
}
