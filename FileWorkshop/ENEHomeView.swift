import SwiftUI
import UniformTypeIdentifiers
import Speech
import AVFoundation

/// شاشة ENE الرئيسية: طلب كبير وصوت ومرفق وخطة وتنفيذ أو توجيه وتراجع
struct ENEHomeView: View {
    @EnvironmentObject var store: Store
    @State private var request = ""
    @State private var attachment: URL? = nil
    @State private var plan: ENEPlan? = nil
    @State private var running = false
    @State private var result: ToolResult? = nil
    @State private var errorMessage: String? = nil
    @State private var showPicker = false
    @State private var showLibraryPicker = false
    @State private var showDeleteConfirm = false
    @State private var session = ENESession()
    @StateObject private var speech = SpeechRecognizer()

    private var lang: String { store.settings.language }
    private var accent: Color { Themes.accent(settings: store.settings) }

    private var examples: [String] {
        lang == "en"
            ? ["Compress this photo", "Summarize the lecture", "Number the pages",
               "Translate this text", "Remove the background", "Make exam questions"]
            : ["اضغط الصورة", "لخّص المحاضرة", "رقّم الصفحات",
               "ترجم النص", "أزل الخلفية", "اصنع أسئلة اختبار"]
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                header
                requestBox
                examplesRow
                if let plan = plan { planCard(plan) }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.subheadline)
                }
                if let result = result { resultCard(result) }
                quickLinks
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("ENERGY")
        .sheet(isPresented: $showPicker) {
            DocumentPicker(types: [.data], allowsMultiple: false) { urls in
                if let url = urls.first {
                    attachment = try? Files.copyIntoLibrary(url)
                    store.refreshLibrary()
                }
            }
        }
        .sheet(isPresented: $showLibraryPicker) {
            LibraryPickerView(allowsMultiple: false) { urls in
                attachment = urls.first
            }
            .environmentObject(store)
        }
        .confirmationDialog(L.t("confirmDelete", lang), isPresented: $showDeleteConfirm,
                            titleVisibility: .visible) {
            Button(L.t("confirmDelete", lang), role: .destructive) { deleteAttachment() }
            Button(L.t("cancel", lang), role: .cancel) {}
        } message: {
            Text(attachment?.lastPathComponent ?? "")
        }
        .onChange(of: speech.transcript) { value in
            if !value.isEmpty { request = value }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ENERGY").font(.largeTitle.bold())
            Text(L.t("appTagline", lang)).foregroundColor(.secondary)
            Text(L.t("eneIntro", lang)).font(.subheadline)
            Text("\(ToolRegistry.all.count) \(L.t("toolsWord", lang))")
                .font(.caption.bold())
                .foregroundColor(accent)
        }
        .padding(.top, 6)
    }

    private var requestBox: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("eneAsk", lang)).font(.headline)
            TextEditor(text: $request)
                .frame(minHeight: 96)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(.separator)))
                .accessibilityLabel(L.t("eneAsk", lang))
            Text(L.t("eneHint", lang)).font(.caption).foregroundColor(.secondary)
            if let attachment = attachment {
                HStack(spacing: 10) {
                    Image(systemName: FileKind.icon(for: attachment)).foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(attachment.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: attachment)))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) { self.attachment = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(L.t("removeAttachment", lang))
                }
                .padding(10)
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
            }
            HStack(spacing: 10) {
                Button { showPicker = true } label: {
                    Label(L.t("attach", lang), systemImage: "paperclip")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                Button { showLibraryPicker = true } label: {
                    Label(L.t("library", lang), systemImage: "books.vertical.fill")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                Button {
                    speech.toggle(language: lang)
                } label: {
                    Label(speech.isRecording ? L.t("stopVoice", lang) : L.t("voice", lang),
                          systemImage: speech.isRecording ? "stop.circle.fill" : "mic.fill")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
            if let speechError = speech.errorMessage {
                Text(speechError).font(.caption).foregroundColor(.red)
            }
            Button { makePlan() } label: {
                Label(L.t("send", lang), systemImage: "sparkles")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(18)
    }

    private var examplesRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("examples", lang)).font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(examples, id: \.self) { example in
                        Button(example) {
                            request = example
                            makePlan()
                        }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func planCard(_ plan: ENEPlan) -> some View {
        let tool = ToolRegistry.tool(plan.toolID)
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("plan", lang)).font(.headline)
            Text(lang == "en" ? plan.explanationEN : plan.explanationAR)
                .font(.subheadline)
            if let tool = tool {
                Label(tool.localizedTitle(lang), systemImage: tool.icon)
                    .font(.subheadline.bold())
                if tool.aiMode == "pc" {
                    Label(L.t("viaPC", lang), systemImage: "desktopcomputer")
                        .font(.caption.bold()).foregroundColor(.orange)
                } else if tool.aiMode == "device" {
                    Label(L.t("onDevice", lang), systemImage: "iphone")
                        .font(.caption.bold()).foregroundColor(.green)
                }
            }
            let steps = lang == "en" ? plan.guidedStepsEN : plan.guidedStepsAR
            if !steps.isEmpty {
                Text(L.t("guidedSteps", lang)).font(.subheadline.bold())
                ForEach(Array(steps.enumerated()), id: \.offset) { pair in
                    Text("\(pair.offset + 1). \(pair.element)").font(.subheadline)
                }
            }
            if plan.destructive {
                Button(role: .destructive) { showDeleteConfirm = true } label: {
                    Label(L.t("confirmDelete", lang), systemImage: "trash.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(attachment == nil)
            } else if let tool = tool {
                HStack(spacing: 10) {
                    Button { execute(plan) } label: {
                        if running {
                            HStack { ProgressView(); Text(L.t("running", lang)) }
                                .frame(minHeight: 44)
                        } else {
                            Label(L.t("executeForMe", lang), systemImage: "play.circle.fill")
                                .frame(minHeight: 44)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(running)
                    NavigationLink {
                        ToolHostView(tool: tool, presetInputs: attachment.map { [$0] } ?? [])
                    } label: {
                        Label(L.t("guideMe", lang), systemImage: "list.number")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(18)
    }

    @ViewBuilder
    private func resultCard(_ result: ToolResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(result.message, systemImage: "checkmark.circle.fill")
                .foregroundColor(.green).font(.subheadline.bold())
            if let image = result.image {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxHeight: 240).cornerRadius(12)
            }
            if let text = result.text {
                Text(text).font(.subheadline).textSelection(.enabled)
                Button {
                    UIPasteboard.general.string = text
                    store.showToast(L.t("copied", lang))
                } label: {
                    Label(L.t("copyResult", lang), systemImage: "doc.on.doc.fill")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
            ForEach(result.files, id: \.path) { url in
                Label("\(url.lastPathComponent) — \(Fmt.size(Fmt.size(of: url)))",
                      systemImage: FileKind.icon(for: url))
                    .font(.subheadline)
            }
            Button {
                store.showToast(store.undoLast())
            } label: {
                Label(L.t("undoLast", lang), systemImage: "arrow.uturn.backward.circle.fill")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            if let plan = plan {
                let suggestions = lang == "en" ? plan.nextSuggestionsEN : plan.nextSuggestionsAR
                if !suggestions.isEmpty {
                    Text(L.t("nextStep", lang)).font(.subheadline.bold())
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button(suggestion) {
                            request = suggestion
                            makePlan()
                        }
                        .buttonStyle(.bordered)
                        .frame(minHeight: 44)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(18)
    }

    private var quickLinks: some View {
        HStack(spacing: 10) {
            NavigationLink {
                LibraryView(folder: Files.library, title: L.t("library", lang))
            } label: {
                Label(L.t("library", lang), systemImage: "folder.fill").frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            NavigationLink { CatalogView() } label: {
                Label(L.t("catalog", lang), systemImage: "list.number").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
    }

    private func makePlan() {
        errorMessage = nil
        result = nil
        let ext = attachment?.pathExtension
        if let made = ENERouter.plan(request: request, attachmentExtension: ext, session: session) {
            plan = made
            session.lastRequest = request
        } else {
            plan = nil
            errorMessage = lang == "en"
                ? "ENE could not understand that yet. Try a shorter request or attach the file."
                : "لم يفهم ENE الطلب بعد. جرّب طلبًا أقصر أو أرفق الملف."
        }
    }

    private func execute(_ plan: ENEPlan) {
        guard let tool = ToolRegistry.tool(plan.toolID) else {
            errorMessage = lang == "en" ? "That tool is not available." : "هذه الأداة غير متاحة."
            return
        }
        running = true
        errorMessage = nil
        let inputs = attachment.map { [$0] } ?? []
        let textValue = plan.text.isEmpty ? request : plan.text
        let settings = store.settings
        Task {
            do {
                let output = try await ToolEngine.run(tool: tool, inputs: inputs,
                                                      params: plan.params, text: textValue,
                                                      settings: settings)
                result = output
                session.lastToolID = tool.id
                session.lastOutputNames = output.files.map { $0.lastPathComponent }
                session.turns.append((request: request, answer: output.message))
                if let first = output.files.first { attachment = first }
                store.recordUse(tool: tool, outputs: output.files)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                errorMessage = error.localizedDescription
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            running = false
        }
    }

    private func deleteAttachment() {
        guard let attachment = attachment else { return }
        let dest = Files.uniqueURL(in: Files.trash, name: attachment.lastPathComponent)
        do {
            try FileManager.default.moveItem(at: attachment, to: dest)
            store.lastOutputs = [dest]
            self.attachment = nil
            result = ToolResult(message: lang == "en"
                                ? "Moved to the app trash. You can undo."
                                : "نقلناه إلى سلة التطبيق، ويمكنك التراجع.")
            store.refreshLibrary()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// تعرف صوتي على الجهاز لطلبات ENE
@MainActor
final class SpeechRecognizer: ObservableObject {
    @Published var transcript = ""
    @Published var isRecording = false
    @Published var errorMessage: String? = nil

    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer? = nil
    private var task: SFSpeechRecognitionTask? = nil
    private var request: SFSpeechAudioBufferRecognitionRequest? = nil

    func toggle(language: String) {
        if isRecording { stop() } else { start(language: language) }
    }

    private func start(language: String) {
        errorMessage = nil
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self = self else { return }
                guard status == .authorized else {
                    self.errorMessage = language == "en"
                        ? "Speech permission is needed for voice requests."
                        : "يلزم إذن التعرف على الكلام للطلب بالصوت."
                    return
                }
                self.begin(language: language)
            }
        }
    }

    private func begin(language: String) {
        let locale = Locale(identifier: language == "en" ? "en-US" : "ar-SA")
        recognizer = SFSpeechRecognizer(locale: locale)
        guard let recognizer = recognizer, recognizer.isAvailable else {
            errorMessage = language == "en" ? "Speech recognition is unavailable."
                : "التعرف على الكلام غير متاح حاليًا."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            recognitionRequest.shouldReportPartialResults = true
            if recognizer.supportsOnDeviceRecognition {
                recognitionRequest.requiresOnDeviceRecognition = true
            }
            request = recognitionRequest
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.request?.append(buffer)
            }
            engine.prepare()
            try engine.start()
            isRecording = true
            task = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
                Task { @MainActor in
                    guard let self = self else { return }
                    if let result = result {
                        self.transcript = result.bestTranscription.formattedString
                        if result.isFinal { self.stop() }
                    }
                    if error != nil { self.stop() }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            stop()
        }
    }

    func stop() {
        if engine.isRunning {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
