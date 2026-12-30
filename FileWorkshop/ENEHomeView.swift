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
               "Translate common words", "Remove the background", "Make exam questions"]
            : ["اضغط الصورة", "لخّص المحاضرة", "رقّم الصفحات",
               "ترجم كلمات النص", "أزل الخلفية", "اصنع أسئلة اختبار"]
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                header
                requestBox
                examplesRow
                if let plan = plan { planCard(plan) }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                        .font(.subheadline)
                }
                if let result = result { resultCard(result) }
                quickLinks
                if !store.favoriteTools.isEmpty {
                    toolRow(title: L.t("favorites", lang), ids: store.favoriteTools)
                }
                if !store.recentTools.isEmpty {
                    toolRow(title: L.t("recent", lang), ids: store.recentTools)
                }
                categoriesGrid
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .energyScreen()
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
        VStack(spacing: 6) {
            BrandLogoView(height: 196)
            Text("ENE")
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .foregroundStyle(EnergyPalette.text)
                .shadow(color: .white.opacity(0.45), radius: 18)
            Text(L.t("eneSubtitle", lang))
                .font(.title3.weight(.semibold))
                .foregroundStyle(EnergyPalette.ice)
                .shadow(color: EnergyPalette.ice.opacity(0.35), radius: 12)
            EnergyPill(text: "\(ToolRegistry.all.count) \(L.t("toolsWord", lang))",
                       icon: "sparkles")
                .padding(.top, 8)
            Text(L.t("eneIntro", lang))
                .font(.body)
                .foregroundStyle(EnergyPalette.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Label(L.t("eneEmbedded", lang), systemImage: "bolt.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(EnergyPalette.ice)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    private var requestBox: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("eneAsk", lang)).font(.title3.weight(.bold)).foregroundStyle(EnergyPalette.text)
            TextEditor(text: $request)
                .frame(minHeight: 104)
                .scrollContentBackground(.hidden)
                .padding(10)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.fill(Color.black.opacity(0.22)))
                        .overlay(shape.stroke(
                            LinearGradient(colors: [Color.white.opacity(0.4),
                                                    Color.white.opacity(0.07)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing),
                            lineWidth: 1))
                }
                .foregroundStyle(EnergyPalette.text)
                .accessibilityLabel(L.t("eneAsk", lang))
            Text(L.t("eneHint", lang)).font(.caption).foregroundStyle(EnergyPalette.muted)
            if let attachment = attachment {
                HStack(spacing: 10) {
                    Image(systemName: FileKind.icon(for: attachment)).foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(attachment.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: attachment)))
                            .font(.caption).foregroundStyle(EnergyPalette.muted)
                    }
                    Spacer()
                    Button(role: .destructive) { self.attachment = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(L.t("removeAttachment", lang))
                }
                .padding(10)
                .energyGlass(corner: 12)
            }
            HStack(spacing: 10) {
                Button { showPicker = true } label: {
                    Label(L.t("attach", lang), systemImage: "paperclip")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.energySecondary)
                Button { showLibraryPicker = true } label: {
                    Label(L.t("library", lang), systemImage: "books.vertical.fill")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.energySecondary)
                Button {
                    speech.toggle(language: lang)
                } label: {
                    Label(speech.isRecording ? L.t("stopVoice", lang) : L.t("voice", lang),
                          systemImage: speech.isRecording ? "stop.circle.fill" : "mic.fill")
                        .frame(minHeight: 44)
                }
                .buttonStyle(.energySecondary)
            }
            if let speechError = speech.errorMessage {
                Text(speechError).font(.caption).foregroundStyle(EnergyPalette.danger)
            }
            Button { makePlan() } label: {
                Label(L.t("send", lang), systemImage: "sparkles")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.energyPrimary)
            .controlSize(.large)
            .disabled(request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(18)
        .energyGlass(corner: 26, strong: true)
    }

    private var examplesRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: L.t("examples", lang))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(examples, id: \.self) { example in
                        Button(example) {
                            request = example
                            makePlan()
                        }
                        .buttonStyle(.energySecondary)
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
                if tool.aiMode == "device" {
                    EnergyPill(text: L.t("onDevice", lang), icon: "sparkles")
                }
            }
            let steps = lang == "en" ? plan.guidedStepsEN : plan.guidedStepsAR
            if !steps.isEmpty {
                Text(L.t("guidedSteps", lang)).font(.subheadline.bold())
                ForEach(Array(steps.enumerated()), id: \.offset) { pair in
                    Text(L.pick(lang, "الخطوة \(pair.offset + 1): \(pair.element)", "Step \(pair.offset + 1): \(pair.element)")).font(.subheadline)
                }
            }
            if plan.destructive {
                Button(role: .destructive) { showDeleteConfirm = true } label: {
                    Label(L.t("confirmDelete", lang), systemImage: "trash.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.energyPrimary)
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
                    .buttonStyle(.energyPrimary)
                    .disabled(running)
                    NavigationLink {
                        ToolHostView(tool: tool, presetInputs: attachment.map { [$0] } ?? [])
                    } label: {
                        Label(L.t("guideMe", lang), systemImage: "list.number")
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.energySecondary)
                }
            }
        }
        .padding(18)
        .energyGlass(corner: 26, strong: true)
    }

    @ViewBuilder
    private func resultCard(_ result: ToolResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(result.message, systemImage: "checkmark.circle.fill")
                .foregroundStyle(EnergyPalette.success).font(.subheadline.bold())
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
                .buttonStyle(.energySecondary)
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
            .buttonStyle(.energySecondary)
            if let plan = plan {
                let suggestions = lang == "en" ? plan.nextSuggestionsEN : plan.nextSuggestionsAR
                if !suggestions.isEmpty {
                    Text(L.t("nextStep", lang)).font(.subheadline.bold())
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button(suggestion) {
                            request = suggestion
                            makePlan()
                        }
                        .buttonStyle(.energySecondary)
                        .frame(minHeight: 44)
                    }
                }
            }
        }
        .padding(18)
        .energyGlass(corner: 26, strong: true)
    }

    private var quickLinks: some View {
        HStack(spacing: 12) {
            NavigationLink {
                LibraryView(folder: Files.library, title: L.t("library", lang))
            } label: {
                Label(L.t("library", lang), systemImage: "folder.fill")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.energyPrimary)
            NavigationLink { CatalogView() } label: {
                Label(L.t("catalog", lang), systemImage: "square.grid.2x2.fill")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.energySecondary)
        }
    }

    private func toolRow(title: String, ids: [String]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: title)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(ids.compactMap { ToolRegistry.tool($0) }) { tool in
                        NavigationLink { ToolHostView(tool: tool) } label: {
                            ToolCard(tool: tool, accent: accent).frame(width: 176)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var categoriesGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: L.t("allTools", lang))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(ToolCategory.allCases) { category in
                    NavigationLink { CategoryView(category: category) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: category.icon)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(EnergyPalette.text)
                                .energyGlassCircle(size: 46)
                            Text(category.localizedTitle(lang))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(EnergyPalette.text)
                                .multilineTextAlignment(.leading)
                            Text("\(ToolRegistry.tools(in: category).count) \(L.t("toolsWord", lang))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(EnergyPalette.muted)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, minHeight: 128, alignment: .leading)
                        .padding(16)
                        .energyGlass(corner: 22)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(category.localizedTitle(lang))، \(ToolRegistry.tools(in: category).count) \(L.t("toolsWord", lang))")
                }
            }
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
                ? "I could not understand that yet. Try a shorter request or attach the file."
                : "ما فهمت طلبك بعد. جرّب طلبًا أقصر أو أرفق الملف."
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
