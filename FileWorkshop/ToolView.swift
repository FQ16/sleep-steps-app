import SwiftUI
import UniformTypeIdentifiers

struct ToolHostView: View {
    @EnvironmentObject var store: Store
    let tool: ToolDef
    var presetInputs: [URL] = []

    var body: some View {
        Group {
            switch tool.id {
            case "scanToPDF":
                ScanView()
            case "annotateDraw":
                DrawOnPDFView(presetInputs: presetInputs)
            case "signPDF":
                SignPDFView(presetInputs: presetInputs)
            case "downloadVideo":
                DownloadView(mode: "مقطع", initialURL: "")
            case "downloadAudioOnly":
                DownloadView(mode: "صوت", initialURL: "")
            case "grabThumbnail":
                DownloadView(mode: "صورة", initialURL: "")
            case "downloadHistory":
                DownloadHistoryView()
            case "imgDraw":
                DrawOnImageView(presetInputs: presetInputs)
            case "recordAudio":
                RecordView()
            case "qrScan":
                QRScanView()
            case "secureNotes":
                SecureNotesView()
            default:
                GenericToolView(tool: tool, presetInputs: presetInputs)
            }
        }
        .navigationTitle(tool.localizedTitle(store.settings.language))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GenericToolView: View {
    @EnvironmentObject var store: Store
    let tool: ToolDef
    var presetInputs: [URL] = []

    @State private var inputs: [URL] = []
    @State private var params: [String: String] = [:]
    @State private var textInput = ""
    @State private var running = false
    @State private var result: ToolResult? = nil
    @State private var errorMessage: String? = nil
    @State private var showDocPicker = false
    @State private var showPhotoPicker = false
    @State private var showLibraryPicker = false
    @State private var showShare = false
    @State private var showExport = false
    @State private var previewURL: URL? = nil
    @State private var didSetup = false

    private var accent: Color { Themes.accent(settings: store.settings) }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: tool.icon)
                        .font(.title2)
                        .foregroundColor(accent)
                        .frame(width: 48, height: 48)
                        .background(accent.opacity(0.14))
                        .cornerRadius(14)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tool.localizedSummary(store.settings.language)).font(.subheadline)
                        Text(tool.cat.localizedTitle(store.settings.language)).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        store.toggleFavoriteTool(tool.id)
                    } label: {
                        Image(systemName: store.favoriteTools.contains(tool.id) ? "star.fill" : "star")
                            .foregroundColor(.yellow)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
                if tool.aiMode == "pc" {
                    Label(L.t("viaPC", store.settings.language), systemImage: "desktopcomputer")
                        .font(.caption.bold()).foregroundColor(.orange)
                } else if tool.aiMode == "device" {
                    Label(L.t("onDevice", store.settings.language), systemImage: "iphone")
                        .font(.caption.bold()).foregroundColor(.green)
                }
                if !tool.note.isEmpty {
                    Label(tool.note, systemImage: "info.circle.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if tool.input.needsFiles {
                inputSection
            }
            if tool.input == .text {
                Section(L.t("text", store.settings.language)) {
                    TextEditor(text: $textInput)
                        .frame(minHeight: 150)
                    HStack {
                        Button(L.t("paste", store.settings.language)) {
                            textInput = UIPasteboard.general.string ?? textInput
                        }
                        Spacer()
                        Button(L.t("clear", store.settings.language), role: .destructive) { textInput = "" }
                    }
                    .font(.subheadline)
                }
            }
            if !tool.params.isEmpty {
                Section(L.t("options", store.settings.language)) {
                    ForEach(tool.params) { param in
                        paramRow(param)
                    }
                }
            }
            Section {
                Button {
                    run()
                } label: {
                    if running {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text(L.t("running", store.settings.language))
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        Label(L.t("runNow", store.settings.language), systemImage: "play.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(running || (tool.input.needsFiles && inputs.isEmpty))
            }
            if let errorMessage = errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                        .font(.subheadline)
                }
            }
            if let result = result {
                resultSection(result)
            }
        }
        .onAppear {
            if !didSetup {
                didSetup = true
                inputs = presetInputs
                for param in tool.params { params[param.key] = param.def }
            }
        }
        .sheet(isPresented: $showDocPicker) {
            DocumentPicker(types: pickerTypes, allowsMultiple: tool.input.allowsMultiple) { urls in
                let copied = urls.compactMap { try? Files.copyIntoLibrary($0) }
                if tool.input.allowsMultiple { inputs += copied } else { inputs = copied }
                store.refreshLibrary()
            }
        }
        .sheet(isPresented: $showPhotoPicker) {
            PhotoPicker(allowsMultiple: tool.input.allowsMultiple,
                        videosOnly: tool.input == .oneVideo || tool.input == .manyVideos) { urls in
                if tool.input.allowsMultiple { inputs += urls } else { inputs = urls }
                store.refreshLibrary()
            }
        }
        .sheet(isPresented: $showLibraryPicker) {
            LibraryPickerView(allowsMultiple: tool.input.allowsMultiple) { urls in
                if tool.input.allowsMultiple { inputs += urls } else { inputs = urls }
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showShare) {
            ShareSheet(items: result?.files ?? [])
        }
        .sheet(isPresented: $showExport) {
            ExportPicker(urls: result?.files ?? [])
        }
        .sheet(item: Binding(
            get: { previewURL.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { previewURL = nil } }
        )) { item in
            QuickLookPreview(url: item.url).ignoresSafeArea()
        }
    }

    private var pickerTypes: [UTType] {
        switch tool.input {
        case .onePDF, .manyPDF: return [.pdf]
        case .oneImage, .manyImages: return [.image]
        case .oneVideo, .manyVideos: return [.movie, .video]
        case .oneAudio, .manyAudio: return [.audio]
        default: return [.data]
        }
    }

    private var inputSection: some View {
        Section(tool.input.allowsMultiple ? "الملفات بالترتيب" : "الملف") {
            ForEach(Array(inputs.enumerated()), id: \.offset) { pair in
                HStack(spacing: 10) {
                    Text("\(pair.offset + 1)")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    Image(systemName: FileKind.icon(for: pair.element))
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(pair.element.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: pair.element)))
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    if tool.input.allowsMultiple && inputs.count > 1 {
                        Button {
                            moveInput(from: pair.offset, by: -1)
                        } label: { Image(systemName: "arrow.up.circle") }
                        .disabled(pair.offset == 0)
                        Button {
                            moveInput(from: pair.offset, by: 1)
                        } label: { Image(systemName: "arrow.down.circle") }
                        .disabled(pair.offset == inputs.count - 1)
                    }
                    Button(role: .destructive) {
                        inputs.remove(at: pair.offset)
                    } label: { Image(systemName: "minus.circle.fill") }
                }
            }
            if inputs.isEmpty {
                Text("لم تختر ملفًا بعد.")
                    .foregroundColor(.secondary)
                    .font(.subheadline)
            }
            Button {
                showDocPicker = true
            } label: {
                Label(tool.input.pickerHint + " من الجهاز", systemImage: "folder.badge.plus")
            }
            if tool.input == .oneImage || tool.input == .manyImages ||
               tool.input == .oneVideo || tool.input == .manyVideos || tool.input == .mixedMedia {
                Button {
                    showPhotoPicker = true
                } label: {
                    Label("اختر من الصور والمقاطع", systemImage: "photo.badge.plus")
                }
            }
            Button {
                showLibraryPicker = true
            } label: {
                Label("اختر من مكتبة التطبيق", systemImage: "books.vertical.fill")
            }
            if !inputs.isEmpty {
                Button("مسح الاختيار", role: .destructive) { inputs = [] }
            }
        }
    }

    private func moveInput(from index: Int, by delta: Int) {
        let target = index + delta
        guard inputs.indices.contains(index), inputs.indices.contains(target) else { return }
        inputs.swapAt(index, target)
    }

    @ViewBuilder
    private func paramRow(_ param: ParamDef) -> some View {
        switch param.kind {
        case .text:
            VStack(alignment: .leading, spacing: 4) {
                Text(param.localizedLabel(store.settings.language)).font(.subheadline.bold())
                TextField(param.hint.isEmpty ? param.label : param.hint,
                          text: binding(for: param.key))
                    .textFieldStyle(.roundedBorder)
            }
        case .password:
            VStack(alignment: .leading, spacing: 4) {
                Text(param.localizedLabel(store.settings.language)).font(.subheadline.bold())
                SecureField(param.label, text: binding(for: param.key))
                    .textFieldStyle(.roundedBorder)
            }
        case .number:
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(param.localizedLabel(store.settings.language))
                    if !param.hint.isEmpty {
                        Text(param.hint).font(.caption).foregroundColor(.secondary)
                    }
                }
                Spacer()
                TextField(param.def, text: binding(for: param.key))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .frame(width: 90)
                    .textFieldStyle(.roundedBorder)
            }
        case .picker:
            Picker(param.localizedLabel(store.settings.language), selection: binding(for: param.key)) {
                ForEach(param.options, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        case .toggle:
            Toggle(param.localizedLabel(store.settings.language), isOn: Binding(
                get: { params[param.key] == "1" },
                set: { params[param.key] = $0 ? "1" : "0" }
            ))
        case .slider:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(param.localizedLabel(store.settings.language))
                    Spacer()
                    Text("\(Int(Double(params[param.key] ?? param.def) ?? 0))")
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
                Slider(value: Binding(
                    get: { Double(params[param.key] ?? param.def) ?? param.min },
                    set: { params[param.key] = String($0) }
                ), in: param.min...param.max)
            }
        case .multiline:
            VStack(alignment: .leading, spacing: 4) {
                Text(param.localizedLabel(store.settings.language)).font(.subheadline.bold())
                TextEditor(text: binding(for: param.key))
                    .frame(minHeight: 90)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(.separator)))
            }
        }
    }

    private func binding(for key: String) -> Binding<String> {
        Binding(get: { params[key] ?? "" }, set: { params[key] = $0 })
    }

    @ViewBuilder
    private func resultSection(_ result: ToolResult) -> some View {
        Section(L.t("result", store.settings.language)) {
            Label(result.message, systemImage: "checkmark.circle.fill")
                .foregroundColor(.green)
                .font(.subheadline.bold())
            if let image = result.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 260)
                    .cornerRadius(12)
            }
            if let text = result.text {
                Text(text)
                    .font(.subheadline)
                    .textSelection(.enabled)
                Button {
                    UIPasteboard.general.string = text
                    store.showToast(L.t("copied", store.settings.language))
                } label: {
                    Label(L.t("copyResult", store.settings.language), systemImage: "doc.on.doc.fill")
                }
            }
            ForEach(result.files, id: \.path) { url in
                HStack(spacing: 10) {
                    Image(systemName: FileKind.icon(for: url)).foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(url.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: url))).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(L.t("preview", store.settings.language)) { previewURL = url }
                        .buttonStyle(.bordered)
                }
            }
            if !result.files.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        showShare = true
                    } label: {
                        Label(L.t("share", store.settings.language), systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderedProminent)
                    Button {
                        showExport = true
                    } label: {
                        Label(L.t("saveToDevice", store.settings.language), systemImage: "folder.badge.plus")
                    }
                    .buttonStyle(.bordered)
                }
                Text(L.t("savedInLibrary", store.settings.language))
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func run() {
        running = true
        errorMessage = nil
        result = nil
        let currentInputs = inputs
        let currentParams = params
        let currentText = textInput
        Task {
            do {
                let output = try await ToolEngine.run(tool: tool, inputs: currentInputs,
                                                      params: currentParams, text: currentText,
                                                      settings: store.settings)
                result = output
                store.recordUse(tool: tool, outputs: output.files)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } catch {
                errorMessage = error.localizedDescription
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            running = false
        }
    }
}
