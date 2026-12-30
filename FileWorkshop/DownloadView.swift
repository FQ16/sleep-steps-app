import SwiftUI
import Foundation

// القسم الوحيد الذي يستخدم الشبكة: جلب صفحة رابط لصقه المستخدم
// واستخراج روابط الوسائط المباشرة الظاهرة فيها ثم تحميلها باستئناف.

@MainActor
final class DownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {
    @Published var progress: Double = 0
    @Published var isDownloading = false
    @Published var statusText = ""
    var language = "ar"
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
        statusText = L.pick(self.language, "يبدأ التحميل", "Download starting")
        task = session.downloadTask(with: url)
        task?.resume()
    }

    func cancelKeepingResume() {
        let currentLanguage = language
        task?.cancel(byProducingResumeData: { [weak self] data in
            Task { @MainActor in
                self?.resumeData = data
                self?.isDownloading = false
                self?.statusText = data == nil ? L.pick(currentLanguage, "أوقفنا التحميل", "Download stopped") : L.pick(currentLanguage, "أوقفنا التحميل ويمكنك استئنافه", "Download stopped. You can resume it.")
            }
        })
    }

    func resume() {
        guard let data = resumeData else { return }
        resumeData = nil
        isDownloading = true
        statusText = L.pick(self.language, "يستأنف التحميل", "Resuming the download")
        task = session.downloadTask(withResumeData: data)
        task?.resume()
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        Task { @MainActor in
            if totalBytesExpectedToWrite > 0 {
                self.progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
                self.statusText = L.pick(self.language, "حمّلنا \(Fmt.size(totalBytesWritten)) من \(Fmt.size(totalBytesExpectedToWrite))", "Downloaded \(Fmt.size(totalBytesWritten)) of \(Fmt.size(totalBytesExpectedToWrite))")
            } else {
                self.statusText = L.pick(self.language, "حمّلنا \(Fmt.size(totalBytesWritten))", "Downloaded \(Fmt.size(totalBytesWritten))")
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
                self.statusText = L.pick(self.language, "اكتمل التحميل", "Download complete")
                self.onFinish?(dest, nil)
            } catch {
                self.onFinish?(nil, L.pick(self.language, "تعذر حفظ الملف المحمل", "The downloaded file could not be saved"))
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
                self.statusText = L.pick(self.language, "انقطع التحميل ويمكنك استئنافه", "The download was interrupted. You can resume it.")
            }
            self.onFinish?(nil, L.pick(self.language, "تعذر التحميل: \(error.localizedDescription)", "Download failed: \(error.localizedDescription)"))
        }
    }
}

struct DownloadView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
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
                Label(L.pick(lang, "هذا القسم وحده يحتاج إنترنت. نبحث في الصفحة عن رابط وسائط مباشر ظاهر فيها، ولا نتجاوز حماية أو اشتراكًا أو تسجيل دخول.", "Only this section needs internet. We look for a direct media link shown on the page, and we never bypass protection, subscriptions, or sign-in."),
                      systemImage: "info.circle.fill")
                    .font(.caption)
                    .foregroundStyle(EnergyPalette.muted)
                VStack(alignment: .leading, spacing: 10) {
                    Text(L.pick(lang, "رابط الصفحة أو الملف المباشر", "Page link or direct file link")).font(.headline)
                    TextField(L.pick(lang, "الصق الرابط هنا", "Paste the link here"), text: $linkText)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    HStack(spacing: 12) {
                        Button {
                            linkText = UIPasteboard.general.string ?? linkText
                        } label: {
                            Label(L.pick(lang, "الصق من الحافظة", "Paste from clipboard"), systemImage: "doc.on.clipboard.fill")
                        }
                        .buttonStyle(.energySecondary)
                        Button {
                            fetch()
                        } label: {
                            if fetching {
                                HStack { ProgressView(); Text(L.pick(lang, "نفحص الرابط", "Checking the link")) }
                            } else {
                                Label(L.pick(lang, "افحص الرابط", "Check the link"), systemImage: "magnifyingglass.circle.fill")
                            }
                        }
                        .buttonStyle(.energyPrimary)
                        .disabled(fetching || linkText.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if !platform.isEmpty {
                        Text(L.pick(lang, "المنصة المكتشفة: \(platform)", "Detected platform: \(platform)"))
                            .font(.subheadline)
                            .foregroundStyle(EnergyPalette.muted)
                    }
                    if !pageTitle.isEmpty {
                        Text(pageTitle).font(.subheadline.bold()).lineLimit(2)
                    }
                }
                if let message = message {
                    Label(message, systemImage: "info.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(EnergyPalette.muted)
                }
                if !links.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L.pick(lang, "روابط وسائط وجدناها: \(links.count)", "Media links found: \(links.count)")).font(.headline)
                        ForEach(links) { link in
                            HStack(spacing: 10) {
                                Image(systemName: link.kind == "مقطع" ? "play.rectangle.fill"
                                      : (link.kind == "صوت" ? "waveform" : "photo.fill"))
                                    .foregroundStyle(EnergyPalette.text)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(FileKind.localizedLabel(link.kind, lang)) — \(link.url.pathExtension.uppercased())")
                                        .font(.subheadline.bold())
                                    Text(link.url.host ?? "")
                                        .font(.caption).foregroundStyle(EnergyPalette.muted)
                                }
                                Spacer()
                                Button(L.pick(lang, "حمّل", "Download")) { startDownload(link) }
                                    .buttonStyle(.energyPrimary)
                                    .disabled(manager.isDownloading)
                            }
                            .padding(12)
                            .energyGlass(corner: 14)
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
                                    Label(L.pick(lang, "أوقف مع حفظ الاستئناف", "Pause and keep resume"), systemImage: "pause.circle.fill")
                                }
                                .buttonStyle(.energySecondary)
                            }
                            if manager.canResume {
                                Button {
                                    manager.resume()
                                } label: {
                                    Label(L.pick(lang, "استأنف التحميل", "Resume download"), systemImage: "play.circle.fill")
                                }
                                .buttonStyle(.energyPrimary)
                            }
                        }
                    }
                    .padding(12)
                    .energyGlass(corner: 14)
                }
                if !downloaded.isEmpty {
                    ResultActions(files: downloaded, message: L.pick(lang, "حمّلنا الملف وحفظناه في مكتبتك.", "We downloaded the file and saved it in your library."))
                    afterDownloadActions
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                        .font(.subheadline)
                }
                NavigationLink {
                    DownloadHistoryView()
                } label: {
                    Label(L.pick(lang, "سجل التحميلات", "Download history"), systemImage: "clock.arrow.circlepath")
                }
            }
            .padding(16)
        }
        .energyScreen()
        .onAppear {
            manager.language = lang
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
                                      platform: platform.isEmpty ? L.pick(lang, "موقع عام", "Public site") : platform, file: url)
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
                Text(L.pick(lang, "بعد التحميل", "After downloading")).font(.headline)
                HStack(spacing: 10) {
                    if let tool = ToolRegistry.tool("vidTrim") {
                        NavigationLink(L.pick(lang, "قص المقطع", "Trim the video")) { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.energySecondary)
                    }
                    if let tool = ToolRegistry.tool("vidExtractAudio") {
                        NavigationLink(L.pick(lang, "استخرج الصوت", "Extract audio")) { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.energySecondary)
                    }
                    if let tool = ToolRegistry.tool("vidGIF") {
                        NavigationLink(L.pick(lang, "صورة متحركة", "Animated image")) { ToolHostView(tool: tool, presetInputs: [file]) }
                            .buttonStyle(.energySecondary)
                    }
                }
            }
        }
    }

    private func fetch() {
        var text = linkText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix("http") { text = "https://" + text }
        guard let url = URL(string: text), url.host != nil else {
            errorMessage = L.pick(lang, "الرابط غير صحيح", "That link is not valid")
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
            message = L.pick(lang, "هذا رابط ملف مباشر، جاهز للتحميل.", "This is a direct file link, ready to download.")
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
                    throw FWError.msg(L.pick(lang, "الصفحة ردت بخطأ رقم \(http.statusCode)، قد تحتاج تسجيل دخول أو تحمي محتواها", "The page returned error \(http.statusCode). It may need sign-in or protect its content."))
                }
                let html = String(data: data, encoding: .utf8)
                    ?? String(decoding: data, as: UTF8.self)
                pageTitle = DownloadTools.pageTitle(fromHTML: html)
                var found = DownloadTools.extractLinks(fromHTML: html, base: url)
                if mode == "صوت" {
                    let audio = found.filter { $0.kind == "صوت" }
                    if audio.isEmpty && found.contains(where: { $0.kind == "مقطع" }) {
                        message = L.pick(lang, "لا يوجد رابط صوت مباشر في الصفحة، حمّل المقطع ثم استخرج صوته بأداة استخراج الصوت.", "There is no direct audio link on the page. Download the video, then extract its audio with the Extract Audio tool.")
                    }
                    found = audio.isEmpty ? found : audio
                } else if mode == "صورة" {
                    let images = found.filter { $0.kind == "صورة" }
                    found = images.isEmpty ? found : images
                }
                links = found
                if links.isEmpty {
                    message = DownloadTools.hasStreamingOnly(html)
                        ? L.pick(lang, "هذه الصفحة تبث المقطع بثًا مجزأً ولا تعرض ملفًا مباشرًا، فلا يمكن تحميله من هنا. جرّب رابطًا مباشرًا لملف مقطع.", "This page streams the video in segments and shows no direct file, so it cannot be downloaded here. Try a direct video file link.")
                        : L.pick(lang, "لم نجد رابط وسائط مباشرًا في هذه الصفحة. الدعم يعتمد على ما تعرضه الصفحة علنًا، ولا نتجاوز حماية أو اشتراكات.", "We found no direct media link on this page. Support depends on what the page shows publicly, and we never bypass protection or subscriptions.")
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            fetching = false
        }
    }

    private func startDownload(_ link: MediaLink) {
        manager.language = lang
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
    private var lang: String { store.settings.language }
    @State private var previewURL: URL? = nil
    var body: some View {
        List {
            if store.downloads.isEmpty {
                Text(L.pick(lang, "لا توجد تحميلات بعد. ما تحمّله من قسم تحميل المقاطع يظهر هنا.", "No downloads yet. What you download in Video Downloads appears here."))
                    .foregroundStyle(EnergyPalette.muted)
            }
            ForEach(store.downloads) { record in
                let file = Files.library.appendingPathComponent(record.fileName)
                let exists = FileManager.default.fileExists(atPath: file.path)
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(EnergyPalette.text)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.title).lineLimit(2)
                        Text("\(record.platform) — \(Fmt.date(record.date))")
                            .font(.caption).foregroundStyle(EnergyPalette.muted)
                        if !exists {
                            Text(L.pick(lang, "الملف لم يعد في المكتبة", "The file is no longer in the library"))
                                .font(.caption).foregroundStyle(EnergyPalette.warning)
                        }
                    }
                    Spacer()
                    if exists {
                        Button(L.pick(lang, "معاينة", "Preview")) { previewURL = file }
                            .buttonStyle(.energySecondary)
                    }
                    Button(role: .destructive) {
                        store.deleteDownloadRecord(record)
                    } label: { Image(systemName: "trash") }
                }
            }
        }
        .energyList()
        .navigationTitle(L.pick(lang, "سجل التحميلات", "Download history"))
        .sheet(item: Binding(
            get: { previewURL.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { previewURL = nil } }
        )) { item in
            QuickLookPreview(url: item.url).ignoresSafeArea()
        }
    }
}
