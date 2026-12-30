import SwiftUI
import Foundation

// القسم الوحيد الذي يستخدم الشبكة: جلب صفحة رابط لصقه المستخدم
// واستخراج روابط الوسائط المباشرة الظاهرة فيها ثم تحميلها باستئناف.

@MainActor
final class DownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var progress: Double = 0
    @Published var isDownloading = false
    @Published var statusText = ""
    var onFinish: ((URL?, String?) -> Void)?

    private var session: URLSession!
    private var task: URLSessionDownloadTask?
    private var resumeData: Data?
    private var targetName = "مقطع-محمل"
    private var targetExt = "mp4"

    override init() {
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    }

    var canResume: Bool { resumeData != nil && !isDownloading }

    func start(url: URL, name: String, ext: String) {
        targetName = name
        targetExt = ext
        resumeData = nil
        progress = 0
        isDownloading = true
        statusText = "يبدأ التحميل"
        task = session.downloadTask(with: url)
        task?.resume()
    }

    func cancelKeepingResume() {
        task?.cancel(byProducingResumeData: { [weak self] data in
            Task { @MainActor in
                self?.resumeData = data
                self?.isDownloading = false
                self?.statusText = data == nil ? "أوقفنا التحميل" : "أوقفنا التحميل ويمكنك استئنافه"
            }
        })
    }

    func resume() {
        guard let data = resumeData else { return }
        resumeData = nil
        isDownloading = true
        statusText = "يستأنف التحميل"
        task = session.downloadTask(withResumeData: data)
        task?.resume()
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        Task { @MainActor in
            if totalBytesExpectedToWrite > 0 {
                self.progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
                self.statusText = "حمّلنا \(Fmt.size(totalBytesWritten)) من \(Fmt.size(totalBytesExpectedToWrite))"
            } else {
                self.statusText = "حمّلنا \(Fmt.size(totalBytesWritten))"
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        // يجب نقل الملف فورًا قبل عودة الدالة
        let tempCopy = FileManager.default.temporaryDirectory
            .appendingPathComponent("download-\(UUID().uuidString)")
        try? FileManager.default.copyItem(at: location, to: tempCopy)
        Task { @MainActor in
            self.isDownloading = false
            self.progress = 1
            let dest = Files.outputURL(base: self.targetName, suffix: "محمل", ext: self.targetExt)
            do {
                try FileManager.default.moveItem(at: tempCopy, to: dest)
                self.statusText = "اكتمل التحميل"
                self.onFinish?(dest, nil)
            } catch {
                self.onFinish?(nil, "تعذر حفظ الملف المحمل")
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                didCompleteWithError error: Error?) {
        guard let error = error else { return }
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled { return }
        Task { @MainActor in
            self.isDownloading = false
            if let data = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
                self.resumeData = data
                self.statusText = "انقطع التحميل ويمكنك استئنافه"
            }
            self.onFinish?(nil, "تعذر التحميل: \(error.localizedDescription)")
        }
    }
}

struct DownloadView: View {
    @EnvironmentObject var store: Store
    let mode: String // مقطع أو صوت أو صورة
    var initialURL: String = ""

    @StateObject private var manager = DownloadManager()
    @State private var linkText = ""
    @State private var fetching = false
    @State private var links: [MediaLink] = []
    @State private var pageTitle = ""
    @State private var platform = ""
    @State private var message: String? = nil
    @State private var errorMessage: String? = nil
    @State private var downloaded: [URL] = []
    @State private var didSetup = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label("هذا القسم وحده يحتاج إنترنت. نبحث في الصفحة عن رابط وسائط مباشر ظاهر فيها، ولا نتجاوز حماية أو اشتراكًا أو تسجيل دخول.",
                      systemImage: "info.circle.fill")
                    .font(.caption)
                    .foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 10) {
                    Text("رابط الصفحة أو الملف المباشر").font(.headline)
                    TextField("الصق الرابط هنا", text: $linkText)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    HStack(spacing: 12) {
                        Button {
                            linkText = UIPasteboard.general.string ?? linkText
                        } label: {
                            Label("الصق من الحافظة", systemImage: "doc.on.clipboard.fill")
                        }
                        .buttonStyle(.bordered)
                        Button {
                            fetch()
                        } label: {
                            if fetching {
                                HStack { ProgressView(); Text("نفحص الرابط") }
                            } else {
                                Label("افحص الرابط", systemImage: "magnifyingglass.circle.fill")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(fetching || linkText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if !platform.isEmpty {
                        Text("المنصة المكتشفة: \(platform)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    if !pageTitle.isEmpty {
                        Text(pageTitle).font(.subheadline.bold()).lineLimit(2)
                    }
                }
                if let message = message {
                    Label(message, systemImage: "info.circle.fill")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                if !links.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("روابط وسائط وجدناها: \(links.count)").font(.headline)
                        ForEach(links) { link in
                            HStack(spacing: 10) {
                                Image(systemName: link.kind == "مقطع" ? "play.rectangle.fill"
                                      : (link.kind == "صوت" ? "waveform" : "photo.fill"))
                                    .foregroundColor(Themes.accent(settings: store.settings))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(link.kind) — \(link.url.pathExtension.uppercased())")
                                        .font(.subheadline.bold())
                                    Text(link.url.host ?? "")
                                        .font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("حمّل") { startDownload(link) }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(manager.isDownloading)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .cornerRadius(14)
                        }
                    }
                }
                if manager.isDownloading || manager.canResume {
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: manager.progress)
                        Text(manager.statusText).font(.subheadline)
                        HStack(spacing: 12) {
                            if manager.isDownloading {
                                Button(role: .destructive) {
                                    manager.cancelKeepingResume()
                                } label: {
                                    Label("أوقف مع حفظ الاستئناف", systemImage: "pause.circle.fill")
                                }
                                .buttonStyle(.bordered)
                            }
                            if manager.canResume {
                                Button {
                                    manager.resume()
                                } label: {
                                    Label("استأنف التحميل", systemImage: "play.circle.fill")
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(14)
                }
                if !downloaded.isEmpty {
                    ResultActions(files: downloaded, message: "حمّلنا الملف وحفظناه في مكتبتك.")
                    afterDownloadActions
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.subheadline)
                }
                NavigationLink {
                    DownloadHistoryView()
                } label: {
                    Label("سجل التحميلات", systemImage: "clock.arrow.circlepath")
                }
            }
            .padding(16)
        }
        .onAppear {
            if !didSetup {
                didSetup = true
                if !initialURL.isEmpty { linkText = initialURL }
                else if let pending = store.pendingDownloadURL {
                    linkText = pending
                    store.pendingDownloadURL = nil
                }
            }
            manager.onFinish = { url, error in
                if let url = url {
                    downloaded = [url]
                    store.addDownload(title: pageTitle.isEmpty ? url.lastPathComponent : pageTitle,
                                      platform: platform.isEmpty ? "موقع عام" : platform, file: url)
                    let toolID = mode == "صوت" ? "downloadAudioOnly"
                        : (mode == "صورة" ? "grabThumbnail" : "downloadVideo")
                    if let tool = ToolRegistry.tool(toolID) {
                        store.recordUse(tool: tool, outputs: [url])
                    }
                } else if let error = error {
                    errorMessage = error
                }
            }
        }
    }

    @ViewBuilder
    private var afterDownloadActions: some View {
        if let file = downloaded.first,
           ["mp4", "mov", "m4v"].contains(file.pathExtension.lowercased()) {
            VStack(alignment: .leading, spacing: 10) {
                Text("بعد التحميل").font(.headline)
                HStack(spacing: 10) {
                    if let tool = ToolRegistry.tool("vidTrim") {
                        NavigationLink("قص المقطع") { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.bordered)
                    }
                    if let tool = ToolRegistry.tool("vidExtractAudio") {
                        NavigationLink("استخرج الصوت") { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.bordered)
                    }
                    if let tool = ToolRegistry.tool("vidGIF") {
                        NavigationLink("صورة متحركة") { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func fetch() {
        var text = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix("http") { text = "https://" + text }
        guard let url = URL(string: text), url.host != nil else {
            errorMessage = "الرابط غير صحيح"
            return
        }
        fetching = true
        errorMessage = nil
        message = nil
        links = []
        platform = DownloadTools.platform(for: url)
        if let kind = DownloadTools.isDirectMedia(url) {
            links = [MediaLink(url: url, kind: kind)]
            pageTitle = url.lastPathComponent
            fetching = false
            message = "هذا رابط ملف مباشر، جاهز للتحميل."
            return
        }
        Task {
            do {
                var request = URLRequest(url: url)
                request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
                                 forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 30
                let (data, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                    throw FWError.msg("الصفحة ردت بخطأ رقم \(http.statusCode)، قد تحتاج تسجيل دخول أو تحمي محتواها")
                }
                let html = String(data: data, encoding: .utf8)
                    ?? String(decoding: data, as: UTF8.self)
                pageTitle = DownloadTools.pageTitle(fromHTML: html)
                var found = DownloadTools.extractLinks(fromHTML: html, base: url)
                if mode == "صوت" {
                    let audio = found.filter { $0.kind == "صوت" }
                    if audio.isEmpty && found.contains(where: { $0.kind == "مقطع" }) {
                        message = "لا يوجد رابط صوت مباشر في الصفحة، حمّل المقطع ثم استخرج صوته بأداة استخراج الصوت."
                    }
                    found = audio.isEmpty ? found : audio
                } else if mode == "صورة" {
                    let images = found.filter { $0.kind == "صورة" }
                    found = images.isEmpty ? found : images
                }
                links = found
                if links.isEmpty {
                    message = DownloadTools.hasStreamingOnly(html)
                        ? "هذه الصفحة تبث المقطع بثًا مجزأً ولا تعرض ملفًا مباشرًا، فلا يمكن تحميله من هنا. جرّب رابطًا مباشرًا لملف مقطع."
                        : "لم نجد رابط وسائط مباشرًا في هذه الصفحة. الدعم يعتمد على ما تعرضه الصفحة علنًا، ولا نتجاوز حماية أو اشتراكات."
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            fetching = false
        }
    }

    private func startDownload(_ link: MediaLink) {
        errorMessage = nil
        downloaded = []
        let ext = link.url.pathExtension.lowercased()
        let name = pageTitle.isEmpty ? "مقطع-محمل" : String(pageTitle.prefix(60))
        manager.start(url: link.url, name: Files.sanitize(name),
                      ext: ext.isEmpty ? "mp4" : ext)
    }
}

struct DownloadHistoryView: View {
    @EnvironmentObject var store: Store
    @State private var previewURL: URL? = nil
    var body: some View {
        List {
            if store.downloads.isEmpty {
                Text("لا توجد تحميلات بعد. ما تحمّله من قسم تحميل المقاطع يظهر هنا.")
                    .foregroundColor(.secondary)
            }
            ForEach(store.downloads) { record in
                let file = Files.library.appendingPathComponent(record.fileName)
                let exists = FileManager.default.fileExists(atPath: file.path)
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundColor(Themes.accent(settings: store.settings))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.title).lineLimit(2)
                        Text("\(record.platform) — \(Fmt.date(record.date))")
                            .font(.caption).foregroundColor(.secondary)
                        if !exists {
                            Text("الملف لم يعد في المكتبة")
                                .font(.caption).foregroundColor(.orange)
                        }
                    }
                    Spacer()
                    if exists {
                        Button("معاينة") { previewURL = file }
                            .buttonStyle(.bordered)
                    }
                    Button(role: .destructive) {
                        store.deleteDownloadRecord(record)
                    } label: { Image(systemName: "trash") }
                }
            }
        }
        .navigationTitle("سجل التحميلات")
        .sheet(item: Binding(
            get: { previewURL.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { previewURL = nil } }
        )) { item in
            QuickLookPreview(url: item.url).ignoresSafeArea()
        }
    }
}
