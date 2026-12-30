import SwiftUI
import UIKit
import PDFKit
import VisionKit
import AVFoundation
import Speech

// MARK: - لوحة رسم مشتركة

struct DrawingCanvas: View {
    @Binding var strokes: [[CGPoint]]
    var color: Color = .red
    var lineWidth: CGFloat = 4
    var background: UIImage? = nil
    @State private var current: [CGPoint] = []

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let background = background {
                    Image(uiImage: background)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color(white: 0.96)
                }
                Canvas { context, size in
                    for stroke in strokes + (current.isEmpty ? [] : [current]) where stroke.count > 1 {
                        var path = Path()
                        path.move(to: CGPoint(x: stroke[0].x * size.width, y: stroke[0].y * size.height))
                        for point in stroke.dropFirst() {
                            path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                        }
                        context.stroke(path, with: .color(color),
                                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                    }
                }
            }
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let point = CGPoint(x: min(max(value.location.x / geo.size.width, 0), 1),
                                            y: min(max(value.location.y / geo.size.height, 0), 1))
                        current.append(point)
                    }
                    .onEnded { _ in
                        if current.count > 1 { strokes.append(current) }
                        current = []
                    }
            )
        }
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(EnergyPalette.stroke))
    }
}

func renderStrokesToImage(_ strokes: [[CGPoint]], size: CGSize, color: UIColor, lineWidth: CGFloat) -> UIImage {
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { _ in
        color.setStroke()
        for stroke in strokes where stroke.count > 1 {
            let path = UIBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.move(to: CGPoint(x: stroke[0].x * size.width, y: stroke[0].y * size.height))
            for point in stroke.dropFirst() {
                path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
            }
            path.stroke()
        }
    }
}

struct FilePickButtons: View {
    let hint: String
    let onPick: (URL) -> Void
    @State private var showDoc = false
    @State private var showLibrary = false
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var body: some View {
        VStack(spacing: 10) {
            Button {
                showDoc = true
            } label: {
                Label(hint + L.pick(lang, " من الجهاز", " from your device"), systemImage: "folder.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.energyPrimary)
            Button {
                showLibrary = true
            } label: {
                Label(L.pick(lang, "اختر من مكتبة التطبيق", "Choose from app library"), systemImage: "books.vertical.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.energySecondary)
        }
        .sheet(isPresented: $showDoc) {
            DocumentPicker(types: [.data], allowsMultiple: false) { urls in
                if let url = urls.first, let copied = try? Files.copyIntoLibrary(url) {
                    onPick(copied)
                    store.refreshLibrary()
                }
            }
        }
        .sheet(isPresented: $showLibrary) {
            LibraryPickerView(allowsMultiple: false) { urls in
                if let url = urls.first { onPick(url) }
            }
            .environmentObject(store)
        }
    }
}

struct ResultActions: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    let files: [URL]
    let message: String
    @State private var showShare = false
    @State private var showExport = false
    @State private var previewURL: URL? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "checkmark.circle.fill")
                .foregroundStyle(EnergyPalette.success)
                .font(.subheadline.bold())
            ForEach(files, id: \.path) { url in
                HStack {
                    Image(systemName: FileKind.icon(for: url))
                    VStack(alignment: .leading) {
                        Text(url.lastPathComponent).lineLimit(2)
                        Text(Fmt.size(Fmt.size(of: url))).font(.caption).foregroundStyle(EnergyPalette.muted)
                    }
                    Spacer()
                    Button(L.pick(lang, "معاينة", "Preview")) { previewURL = url }.buttonStyle(.energySecondary)
                }
            }
            HStack(spacing: 12) {
                Button { showShare = true } label: {
                    Label(L.pick(lang, "مشاركة", "Share"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.energyPrimary)
                Button { showExport = true } label: {
                    Label(L.pick(lang, "حفظ في الجهاز", "Save to device"), systemImage: "folder.badge.plus")
                }
                .buttonStyle(.energySecondary)
            }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: files) }
        .sheet(isPresented: $showExport) { ExportPicker(urls: files) }
        .sheet(item: Binding(
            get: { previewURL.map { ImportedFile(url: $0) } },
            set: { if $0 == nil { previewURL = nil } }
        )) { item in
            QuickLookPreview(url: item.url).ignoresSafeArea()
        }
    }
}

// MARK: - مسح مستند

struct DocumentScanner: UIViewControllerRepresentable {
    let onFinish: ([UIImage]) -> Void
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([UIImage]) -> Void
        init(onFinish: @escaping ([UIImage]) -> Void) { self.onFinish = onFinish }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            let images = (0..<scan.pageCount).map { scan.imageOfPage(at: $0) }
            controller.dismiss(animated: true)
            onFinish(images)
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            controller.dismiss(animated: true)
            onFinish([])
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            controller.dismiss(animated: true)
            onFinish([])
        }
    }
}

struct ScanView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var showScanner = false
    @State private var scanned: [UIImage] = []
    @State private var result: [URL] = []
    @State private var message: String? = nil
    @State private var errorMessage: String? = nil
    @State private var ocrText: String? = nil
    @State private var working = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L.pick(lang, "صوّر أوراقك واحدة بعد الأخرى، وسيقص التطبيق حدود الورقة ويحسّن وضوحها، ثم يحوّلها مستندًا واحدًا.", "Photograph your pages one after another. The app crops each page, sharpens it, and combines them into one document."))
                    .font(.subheadline)
                    .foregroundStyle(EnergyPalette.muted)
                if VNDocumentCameraViewController.isSupported {
                    Button {
                        showScanner = true
                    } label: {
                        Label(L.pick(lang, "افتح الماسح", "Open scanner"), systemImage: "doc.viewfinder.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.energyPrimary)
                    .controlSize(.large)
                } else {
                    Label(L.pick(lang, "الماسح غير متاح على هذا الجهاز، استخدم صورًا من مكتبتك بأداة صور إلى مستند.", "The scanner is not available on this device. Use photos from your library with the Images to Document tool."),
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.warning)
                }
                if !scanned.isEmpty {
                    Text(L.pick(lang, "صفحات ممسوحة: \(scanned.count)", "Scanned pages: \(scanned.count)")).font(.headline)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(scanned.enumerated()), id: \.offset) { pair in
                                Image(uiImage: pair.element)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 110, height: 150)
                                    .clipped()
                                    .cornerRadius(10)
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        Button {
                            makePDF()
                        } label: {
                            Label(L.pick(lang, "حوّلها مستندًا", "Make a document"), systemImage: "doc.richtext.fill")
                        }
                        .buttonStyle(.energyPrimary)
                        .disabled(working)
                        Button {
                            readText()
                        } label: {
                            Label(L.pick(lang, "اقرأ نصها", "Read the text"), systemImage: "text.viewfinder")
                        }
                        .buttonStyle(.energySecondary)
                        .disabled(working)
                        Button(L.pick(lang, "مسح", "Clear"), role: .destructive) {
                            scanned = []
                            result = []
                            ocrText = nil
                        }
                    }
                    if working { ProgressView { Text(L.pick(lang, "جارٍ العمل", "Working")) } }
                }
                if let ocrText = ocrText {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L.pick(lang, "النص المقروء", "Read text")).font(.headline)
                        Text(ocrText).font(.subheadline).textSelection(.enabled)
                        Button(L.pick(lang, "نسخ النص", "Copy text")) {
                            UIPasteboard.general.string = ocrText
                            store.showToast(L.pick(lang, "نسخنا النص", "We copied the text"))
                        }
                    }
                    .padding(12)
                    .energyGlass(corner: 14)
                }
                if !result.isEmpty, let message = message {
                    ResultActions(files: result, message: message)
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                }
            }
            .padding(16)
        }
        .energyScreen()
        .fullScreenCover(isPresented: $showScanner) {
            DocumentScanner { images in
                showScanner = false
                if !images.isEmpty { scanned += images }
            }
            .ignoresSafeArea()
        }
    }

    private func makePDF() {
        working = true
        errorMessage = nil
        Task {
            do {
                var urls: [URL] = []
                for (index, image) in scanned.enumerated() {
                    urls.append(try ImageTools.save(image, base: L.pick(lang, "مسح", "Clear"), suffix: "صفحة-\(index + 1)",
                                                    quality: 0.9))
                }
                let pdf = try PDFTools.fromImages(urls, sizeName: "أربعة", quality: 0.9)
                result = [pdf]
                message = L.pick(lang, "حوّلنا \(scanned.count) صفحة ممسوحة إلى مستند واحد.", "We turned \(scanned.count) scanned pages into one document.")
                if let tool = ToolRegistry.tool("scanToPDF") {
                    store.recordUse(tool: tool, outputs: [pdf])
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            working = false
        }
    }

    private func readText() {
        working = true
        errorMessage = nil
        Task {
            do {
                var parts: [String] = []
                for image in scanned {
                    parts.append(try ImageTools.ocrText(image: image))
                }
                ocrText = parts.joined(separator: "\n\n")
            } catch {
                errorMessage = error.localizedDescription
            }
            working = false
        }
    }
}

// MARK: - رسم على مستند وصورة

struct DrawOnPDFView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var presetInputs: [URL] = []
    @State private var file: URL? = nil
    @State private var pageNumber = 1
    @State private var pageCount = 1
    @State private var pageImage: UIImage? = nil
    @State private var strokes: [[CGPoint]] = []
    @State private var colorName = "أحمر"
    @State private var result: [URL] = []
    @State private var errorMessage: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if file == nil {
                    Text(L.pick(lang, "اختر مستندًا ثم ارسم فوق صفحته بيدك.", "Choose a document, then draw on its page with your finger."))
                        .foregroundStyle(EnergyPalette.muted)
                    FilePickButtons(hint: L.pick(lang, "اختر مستندًا", "Choose a document")) { url in load(url) }
                } else {
                    HStack {
                        Label(file?.lastPathComponent ?? "", systemImage: "doc.richtext.fill")
                            .lineLimit(1)
                        Spacer()
                        Button(L.pick(lang, "غيّر الملف", "Change file")) { file = nil; strokes = []; result = [] }
                    }
                    Stepper(value: $pageNumber, in: 1...max(1, pageCount)) {
                            Text(L.pick(lang, "الصفحة: \(pageNumber) من \(pageCount)", "Page \(pageNumber) of \(pageCount)"))
                        }
                        .onChange(of: pageNumber) { _ in refreshPageImage() }
                    Picker(L.pick(lang, "لون القلم", "Pen color"), selection: $colorName) {
                        ForEach(["أحمر", "أزرق", "أسود", "أخضر"], id: \.self) { name in Text(ParamOptionsDisplay.map[name]?[lang == "en" ? 1 : 0] ?? name).tag(name) }
                    }
                    .pickerStyle(.segmented)
                    DrawingCanvas(strokes: $strokes,
                                  color: Color(ImageTools.color(named: colorName)),
                                  lineWidth: 4, background: pageImage)
                        .frame(height: 460)
                    HStack(spacing: 12) {
                        Button {
                            save()
                        } label: {
                            Label(L.pick(lang, "احفظ الرسم على المستند", "Save drawing on document"), systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(.energyPrimary)
                        .disabled(strokes.isEmpty)
                        Button(L.pick(lang, "تراجع عن خط", "Undo a stroke")) {
                            if !strokes.isEmpty { strokes.removeLast() }
                        }
                        .disabled(strokes.isEmpty)
                        Button(L.pick(lang, "مسح الكل", "Clear all"), role: .destructive) { strokes = [] }
                            .disabled(strokes.isEmpty)
                    }
                }
                if !result.isEmpty {
                    ResultActions(files: result, message: L.pick(lang, "حفظنا رسمك على المستند.", "We saved your drawing on the document."))
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                }
            }
            .padding(16)
        }
        .energyScreen()
        .onAppear {
            if file == nil, let preset = presetInputs.first { load(preset) }
        }
    }

    private func load(_ url: URL) {
        do {
            let doc = try PDFTools.open(url)
            file = url
            pageCount = doc.pageCount
            pageNumber = 1
            refreshPageImage()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshPageImage() {
        guard let file = file, let doc = try? PDFTools.open(file),
              let page = doc.page(at: pageNumber - 1) else { return }
        pageImage = PDFTools.renderPageImage(page, scale: 1.6)
    }

    private func save() {
        guard let file = file else { return }
        do {
            let dest = try PDFTools.overlayStrokes(file, strokes: strokes, pageNumber: pageNumber,
                                                   color: ImageTools.color(named: colorName),
                                                   lineWidth: 2.5)
            result = [dest]
            if let tool = ToolRegistry.tool("annotateDraw") {
                store.recordUse(tool: tool, outputs: [dest])
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct DrawOnImageView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var presetInputs: [URL] = []
    @State private var file: URL? = nil
    @State private var image: UIImage? = nil
    @State private var strokes: [[CGPoint]] = []
    @State private var colorName = "أحمر"
    @State private var result: [URL] = []
    @State private var errorMessage: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if file == nil {
                    Text(L.pick(lang, "اختر صورة ثم ارسم فوقها بيدك.", "Choose an image, then draw on it with your finger."))
                        .foregroundStyle(EnergyPalette.muted)
                    FilePickButtons(hint: L.pick(lang, "اختر صورة", "Choose an image")) { url in load(url) }
                } else {
                    HStack {
                        Label(file?.lastPathComponent ?? "", systemImage: "photo.fill").lineLimit(1)
                        Spacer()
                        Button(L.pick(lang, "غيّر الصورة", "Change image")) { file = nil; strokes = []; result = [] }
                    }
                    Picker(L.pick(lang, "لون القلم", "Pen color"), selection: $colorName) {
                        ForEach(["أحمر", "أزرق", "أسود", "أخضر", "أبيض"], id: \.self) { name in Text(ParamOptionsDisplay.map[name]?[lang == "en" ? 1 : 0] ?? name).tag(name) }
                    }
                    .pickerStyle(.segmented)
                    DrawingCanvas(strokes: $strokes,
                                  color: Color(ImageTools.color(named: colorName)),
                                  lineWidth: 5, background: image)
                        .frame(height: 440)
                    HStack(spacing: 12) {
                        Button {
                            save()
                        } label: {
                            Label(L.pick(lang, "احفظ الصورة", "Save image"), systemImage: "checkmark.circle.fill")
                        }
                        .buttonStyle(.energyPrimary)
                        .disabled(strokes.isEmpty)
                        Button(L.pick(lang, "تراجع عن خط", "Undo a stroke")) {
                            if !strokes.isEmpty { strokes.removeLast() }
                        }
                        .disabled(strokes.isEmpty)
                        Button(L.pick(lang, "مسح الكل", "Clear all"), role: .destructive) { strokes = [] }
                            .disabled(strokes.isEmpty)
                    }
                }
                if !result.isEmpty {
                    ResultActions(files: result, message: L.pick(lang, "حفظنا الصورة مع رسمك.", "We saved the image with your drawing."))
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                }
            }
            .padding(16)
        }
        .energyScreen()
        .onAppear {
            if file == nil, let preset = presetInputs.first { load(preset) }
        }
    }

    private func load(_ url: URL) {
        do {
            image = try ImageTools.load(url)
            file = url
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        guard let file = file, let image = image else { return }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        let composed = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            let color = ImageTools.color(named: colorName)
            color.setStroke()
            for stroke in strokes where stroke.count > 1 {
                let path = UIBezierPath()
                path.lineWidth = max(3, image.size.width / 160)
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                path.move(to: CGPoint(x: stroke[0].x * image.size.width, y: stroke[0].y * image.size.height))
                for point in stroke.dropFirst() {
                    path.addLine(to: CGPoint(x: point.x * image.size.width, y: point.y * image.size.height))
                }
                path.stroke()
            }
        }
        do {
            let dest = try ImageTools.save(composed, base: file.lastPathComponent, suffix: "مرسومة", quality: 0.95)
            result = [dest]
            if let tool = ToolRegistry.tool("imgDraw") {
                store.recordUse(tool: tool, outputs: [dest])
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - توقيع

struct SignPDFView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    var presetInputs: [URL] = []
    @State private var file: URL? = nil
    @State private var pageNumber = 1
    @State private var pageCount = 1
    @State private var strokes: [[CGPoint]] = []
    @State private var signatureName = ""
    @State private var saveForLater = true
    @State private var chosenSignature: SignatureItem? = nil
    @State private var result: [URL] = []
    @State private var errorMessage: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if file == nil {
                    Text(L.pick(lang, "اختر المستند الذي تريد توقيعه.", "Choose the document you want to sign."))
                        .foregroundStyle(EnergyPalette.muted)
                    FilePickButtons(hint: L.pick(lang, "اختر مستندًا", "Choose a document")) { url in load(url) }
                } else {
                    HStack {
                        Label(file?.lastPathComponent ?? "", systemImage: "doc.richtext.fill").lineLimit(1)
                        Spacer()
                        Button(L.pick(lang, "غيّر الملف", "Change file")) { file = nil; result = [] }
                    }
                    Stepper(value: $pageNumber, in: 1...max(1, pageCount)) {
                        Text(L.pick(lang, "صفحة التوقيع: \(pageNumber) من \(pageCount)", "Signature page: \(pageNumber) of \(pageCount)"))
                    }
                    if !store.signatures.isEmpty {
                        Text(L.pick(lang, "توقيعات محفوظة", "Saved signatures")).font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(store.signatures) { item in
                                    VStack(spacing: 6) {
                                        if let image = store.signatureImage(item) {
                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(width: 130, height: 64)
                                                .background(Color.white)
                                                .cornerRadius(10)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 10)
                                                        .stroke(chosenSignature?.id == item.id
                                                                ? Themes.accent(settings: store.settings)
                                                                : EnergyPalette.stroke,
                                                                lineWidth: chosenSignature?.id == item.id ? 3 : 1)
                                                )
                                        }
                                        HStack {
                                            Text(item.name).font(.caption)
                                            Button(role: .destructive) {
                                                store.deleteSignature(item)
                                                if chosenSignature?.id == item.id { chosenSignature = nil }
                                            } label: { Image(systemName: "trash") }
                                                .font(.caption)
                                        }
                                    }
                                    .onTapGesture {
                                        chosenSignature = item
                                        strokes = []
                                    }
                                }
                            }
                        }
                    }
                    Text(chosenSignature == nil ? L.pick(lang, "أو ارسم توقيعًا جديدًا", "Or draw a new signature") : L.pick(lang, "اخترت توقيعًا محفوظًا، أو ارسم جديدًا لإلغاء الاختيار", "You picked a saved signature. Draw a new one to clear the choice."))
                        .font(.headline)
                    DrawingCanvas(strokes: $strokes, color: .primary, lineWidth: 4)
                        .frame(height: 190)
                        .onChange(of: strokes.count) { _ in
                            if !strokes.isEmpty { chosenSignature = nil }
                        }
                    HStack(spacing: 12) {
                        Button(L.pick(lang, "تراجع عن خط", "Undo a stroke")) {
                            if !strokes.isEmpty { strokes.removeLast() }
                        }
                        .disabled(strokes.isEmpty)
                        Button(L.pick(lang, "مسح", "Clear"), role: .destructive) { strokes = [] }
                            .disabled(strokes.isEmpty)
                    }
                    if !strokes.isEmpty {
                        Toggle(L.pick(lang, "احفظ هذا التوقيع لاستخدامه لاحقًا", "Save this signature for later"), isOn: $saveForLater)
                        if saveForLater {
                            TextField(L.pick(lang, "اسم التوقيع", "Signature name"), text: $signatureName)
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                    Button {
                        sign()
                    } label: {
                        Label(L.pick(lang, "وقّع المستند", "Sign the document"), systemImage: "signature")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.energyPrimary)
                    .controlSize(.large)
                    .disabled(strokes.isEmpty && chosenSignature == nil)
                    Text(L.pick(lang, "يظهر التوقيع أسفل يمين الصفحة المختارة.", "The signature appears at the bottom right of the chosen page."))
                        .font(.caption).foregroundStyle(EnergyPalette.muted)
                }
                if !result.isEmpty {
                    ResultActions(files: result, message: L.pick(lang, "وقّعنا المستند وحفظناه في المكتبة.", "We signed the document and saved it in your library."))
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                }
            }
            .padding(16)
        }
        .energyScreen()
        .onAppear {
            if file == nil, let preset = presetInputs.first { load(preset) }
        }
    }

    private func load(_ url: URL) {
        do {
            let doc = try PDFTools.open(url)
            file = url
            pageCount = doc.pageCount
            pageNumber = doc.pageCount
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func sign() {
        guard let file = file else { return }
        do {
            let image: UIImage
            if let chosen = chosenSignature, let saved = store.signatureImage(chosen) {
                image = saved
            } else {
                image = renderStrokesToImage(strokes, size: CGSize(width: 720, height: 360),
                                             color: .black, lineWidth: 7)
                if saveForLater {
                    store.saveSignature(image: image, name: signatureName)
                }
            }
            let dest = try PDFTools.overlayImage(file, image: image, pageNumber: pageNumber,
                                                 widthFraction: 0.34, suffix: "موقع")
            result = [dest]
            if let tool = ToolRegistry.tool("signPDF") {
                store.recordUse(tool: tool, outputs: [dest])
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - تسجيل صوت

struct RecordView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var recorder: AVAudioRecorder? = nil
    @State private var recordingURL: URL? = nil
    @State private var isRecording = false
    @State private var seconds = 0
    @State private var timer: Timer? = nil
    @State private var transcript: String? = nil
    @State private var transcribing = false
    @State private var errorMessage: String? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(L.pick(lang, "سجّل صوتك، واحفظ التسجيل في مكتبتك، وحوّله إلى نص عربي إن أردت.", "Record your voice, keep the recording in your library, and turn it into text if you like."))
                    .foregroundStyle(EnergyPalette.muted)
                HStack {
                    Spacer()
                    VStack(spacing: 14) {
                        Image(systemName: isRecording ? "waveform.circle.fill" : "mic.circle.fill")
                            .font(.system(size: 84))
                            .foregroundColor(isRecording ? .red : Themes.accent(settings: store.settings))
                        Text(isRecording ? L.pick(lang, "يسجّل الآن: \(seconds) ثانية", "Recording now: \(seconds) seconds") : L.pick(lang, "جاهز للتسجيل", "Ready to record"))
                            .font(.headline)
                        Button {
                            isRecording ? stop() : start()
                        } label: {
                            Label(isRecording ? L.pick(lang, "أوقف التسجيل", "Stop recording") : L.pick(lang, "ابدأ التسجيل", "Start recording"),
                                  systemImage: isRecording ? "stop.circle.fill" : "record.circle.fill")
                                .font(.headline)
                        }
                        .buttonStyle(.energyPrimary)
                        .controlSize(.large)
                        .tint(isRecording ? .red : Themes.accent(settings: store.settings))
                    }
                    Spacer()
                }
                if let url = recordingURL, !isRecording {
                    ResultActions(files: [url], message: L.pick(lang, "حفظنا تسجيلك في المكتبة.", "We saved your recording in your library."))
                    Button {
                        transcribe(url)
                    } label: {
                        if transcribing {
                            HStack { ProgressView(); Text(L.pick(lang, "نحوّل صوتك إلى نص", "Turning your voice into text")) }
                        } else {
                            Label(L.pick(lang, "حوّل التسجيل إلى نص عربي", "Turn the recording into text"), systemImage: "text.bubble.fill")
                        }
                    }
                    .buttonStyle(.energySecondary)
                    .disabled(transcribing)
                }
                if let transcript = transcript {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(L.pick(lang, "النص", "Text")).font(.headline)
                        Text(transcript).textSelection(.enabled)
                        HStack(spacing: 12) {
                            Button(L.pick(lang, "نسخ النص", "Copy text")) {
                                UIPasteboard.general.string = transcript
                                store.showToast(L.pick(lang, "نسخنا النص", "We copied the text"))
                            }
                            Button(L.pick(lang, "احفظه ملفًا نصيًا", "Save it as a text file")) {
                                let dest = Files.outputURL(base: "تسجيل", suffix: "نص", ext: "txt")
                                try? Files.write(Data(transcript.utf8), to: dest)
                                store.refreshLibrary()
                                store.showToast(L.pick(lang, "حفظنا النص في المكتبة", "We saved the text in your library"))
                            }
                        }
                    }
                    .padding(12)
                    .energyGlass(corner: 14)
                }
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                }
            }
            .padding(16)
        }
        .energyScreen()
        .onDisappear {
            timer?.invalidate()
            if isRecording { stop() }
        }
    }

    private func start() {
        errorMessage = nil
        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { granted in
            Task { @MainActor in
                guard granted else {
                    errorMessage = L.pick(lang, "نحتاج إذن الميكروفون للتسجيل، فعّله من إعدادات الجهاز.", "Recording needs microphone permission. Turn it on in your device settings.")
                    return
                }
                do {
                    try session.setCategory(.playAndRecord, mode: .default)
                    try session.setActive(true)
                    let dest = Files.outputURL(base: "تسجيل-صوتي", suffix: "", ext: "m4a")
                    let settings: [String: Any] = [
                        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                        AVSampleRateKey: 44100,
                        AVNumberOfChannelsKey: 1,
                        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
                    ]
                    let newRecorder = try AVAudioRecorder(url: dest, settings: settings)
                    newRecorder.record()
                    recorder = newRecorder
                    recordingURL = dest
                    isRecording = true
                    seconds = 0
                    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                        Task { @MainActor in seconds += 1 }
                    }
                } catch {
                    errorMessage = L.pick(lang, "تعذر بدء التسجيل: \(error.localizedDescription)", "Recording could not start: \(error.localizedDescription)")
                }
            }
        }
    }

    private func stop() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        timer?.invalidate()
        try? AVAudioSession.sharedInstance().setActive(false)
        store.refreshLibrary()
        if let url = recordingURL, let tool = ToolRegistry.tool("recordAudio") {
            store.recordUse(tool: tool, outputs: [url])
        }
    }

    private func transcribe(_ url: URL) {
        transcribing = true
        errorMessage = nil
        SFSpeechRecognizer.requestAuthorization { status in
            Task { @MainActor in
                guard status == .authorized else {
                    transcribing = false
                    errorMessage = L.pick(lang, "نحتاج إذن تحويل الصوت إلى نص، فعّله من إعدادات الجهاز.", "Speech to text needs permission. Turn it on in your device settings.")
                    return
                }
                guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-SA")),
                      recognizer.isAvailable else {
                    transcribing = false
                    errorMessage = L.pick(lang, "تحويل الصوت العربي غير متاح على هذا الجهاز حاليًا، والتسجيل محفوظ في مكتبتك.", "Speech to text is not available on this device right now. Your recording is saved in your library.")
                    return
                }
                let request = SFSpeechURLRecognitionRequest(url: url)
                request.shouldReportPartialResults = false
                recognizer.recognitionTask(with: request) { result, error in
                    Task { @MainActor in
                        transcribing = false
                        if let result = result, result.isFinal {
                            transcript = result.bestTranscription.formattedString
                        } else if let error = error {
                            errorMessage = L.pick(lang, "تعذر تحويل التسجيل إلى نص: \(error.localizedDescription)", "The recording could not be turned into text: \(error.localizedDescription)")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - مسح رمز

struct QRScanner: UIViewControllerRepresentable {
    let onFound: (String) -> Void
    func makeUIViewController(context: Context) -> QRScannerController {
        let controller = QRScannerController()
        controller.onFound = onFound
        return controller
    }
    func updateUIViewController(_ controller: QRScannerController, context: Context) {}
}

final class QRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onFound: ((String) -> Void)?
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var delivered = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr, .ean13, .ean8, .code128, .code39, .upce, .pdf417, .aztec]
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
        DispatchQueue.global(qos: .userInitiated).async { [session] in
            session.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if session.isRunning { session.stopRunning() }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !delivered,
              let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = object.stringValue else { return }
        delivered = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onFound?(value)
    }
}

struct QRScanView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var scanning = false
    @State private var found: String? = nil
    @State private var cameraAllowed: Bool? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(L.pick(lang, "وجّه الكاميرا إلى رمز استجابة سريعة أو باركود، وسنقرأ محتواه فورًا.", "Point the camera at a QR code or barcode and we will read it right away."))
                    .foregroundStyle(EnergyPalette.muted)
                if scanning {
                    QRScanner { value in
                        found = value
                        scanning = false
                    }
                    .frame(height: 420)
                    .cornerRadius(18)
                    Button(L.pick(lang, "أوقف المسح", "Stop scanning"), role: .destructive) { scanning = false }
                } else {
                    Button {
                        requestCamera()
                    } label: {
                        Label(L.pick(lang, "افتح الكاميرا للمسح", "Open the camera to scan"), systemImage: "qrcode.viewfinder")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.energyPrimary)
                    .controlSize(.large)
                }
                if cameraAllowed == false {
                    Label(L.pick(lang, "إذن الكاميرا غير مفعّل، فعّله من إعدادات الجهاز ثم حاول مجددًا.", "Camera permission is off. Turn it on in your device settings, then try again."),
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.warning)
                }
                if let found = found {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L.pick(lang, "محتوى الرمز", "Code content")).font(.headline)
                        Text(found).textSelection(.enabled)
                        HStack(spacing: 12) {
                            Button(L.pick(lang, "نسخ", "Copy")) {
                                UIPasteboard.general.string = found
                                store.showToast(L.pick(lang, "نسخنا محتوى الرمز", "We copied the code content"))
                            }
                            .buttonStyle(.energyPrimary)
                            if let url = URL(string: found),
                               url.scheme == "http" || url.scheme == "https" {
                                Link(L.pick(lang, "افتح الرابط", "Open the link"), destination: url)
                                    .buttonStyle(.energySecondary)
                            }
                            Button(L.pick(lang, "امسح آخر", "Scan another")) {
                                self.found = nil
                                requestCamera()
                            }
                            .buttonStyle(.energySecondary)
                        }
                    }
                    .padding(12)
                    .energyGlass(corner: 14)
                }
            }
            .padding(16)
        }
        .energyScreen()
    }

    private func requestCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAllowed = true
            scanning = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    cameraAllowed = granted
                    scanning = granted
                }
            }
        default:
            cameraAllowed = false
        }
    }
}

// MARK: - ملاحظات آمنة

struct SecureNote: Codable, Identifiable {
    var id: String = UUID().uuidString
    var title: String
    var body: String
    var date: Date = Date()
}

struct SecureNotesView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @State private var password = ""
    @State private var password2 = ""
    @State private var unlocked = false
    @State private var notes: [SecureNote] = []
    @State private var errorMessage: String? = nil
    @State private var editing: SecureNote? = nil
    @State private var showEditor = false

    private var notesURL: URL { Files.support.appendingPathComponent("secure-notes.fwenc") }
    private var hasVault: Bool { FileManager.default.fileExists(atPath: notesURL.path) }

    var body: some View {
        Group {
            if unlocked {
                notesList
            } else {
                unlockForm
            }
        }
    }

    private var unlockForm: some View {
        Form {
            Section {
                Label(hasVault
                      ? L.pick(lang, "ملاحظاتك مشفرة على جهازك، أدخل كلمة مرورك لفتحها.", "Your notes are encrypted on your device. Enter your password to open them.")
                      : L.pick(lang, "أنشئ كلمة مرور لملاحظاتك الآمنة، وستشفر على جهازك فقط.", "Create a password for your secure notes. They are encrypted on your device only."),
                      systemImage: "lock.shield.fill")
                    .font(.subheadline)
                SecureField(L.pick(lang, "كلمة المرور", "Password"), text: $password)
                if !hasVault {
                    SecureField(L.pick(lang, "أعد كتابة كلمة المرور", "Repeat the password"), text: $password2)
                }
                Button(hasVault ? L.pick(lang, "افتح الملاحظات", "Open the notes") : L.pick(lang, "أنشئ الخزنة", "Create the vault")) {
                    hasVault ? unlock() : create()
                }
                .buttonStyle(.energyPrimary)
                .disabled(password.count < 4)
                if let errorMessage = errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(EnergyPalette.danger)
                        .font(.subheadline)
                }
                Text(L.pick(lang, "إن نسيت كلمة المرور فلن يستطيع أحد فتح الملاحظات، ولا حتى نحن.", "If you forget the password, nobody can open the notes, not even us."))
                    .font(.caption).foregroundStyle(EnergyPalette.muted)
            }
        }
        .energyList()
    }

    private var notesList: some View {
        List {
            if notes.isEmpty {
                Text(L.pick(lang, "لا توجد ملاحظات بعد، أضف أول ملاحظة آمنة.", "No notes yet. Add your first secure note."))
                    .foregroundStyle(EnergyPalette.muted)
            }
            ForEach(notes) { note in
                Button {
                    editing = note
                    showEditor = true
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(note.title.isEmpty ? L.pick(lang, "بلا عنوان", "Untitled") : note.title)
                            .font(.headline).foregroundStyle(EnergyPalette.text)
                        Text(note.body).font(.subheadline)
                            .foregroundStyle(EnergyPalette.muted).lineLimit(2)
                        Text(Fmt.date(note.date)).font(.caption).foregroundStyle(EnergyPalette.muted)
                    }
                }
            }
            .onDelete { offsets in
                notes.remove(atOffsets: offsets)
                persist()
            }
            Section {
                Button {
                    editing = SecureNote(title: "", body: "")
                    showEditor = true
                } label: {
                    Label(L.pick(lang, "ملاحظة جديدة", "New note"), systemImage: "note.text.badge.plus")
                }
                Button(role: .destructive) {
                    unlocked = false
                    notes = []
                    password = ""
                } label: {
                    Label(L.pick(lang, "اقفل الخزنة", "Lock the vault"), systemImage: "lock.fill")
                }
            }
        }
        .energyList()
        .sheet(isPresented: $showEditor) {
            if let note = editing {
                NoteEditorView(note: note) { saved in
                    if let index = notes.firstIndex(where: { $0.id == saved.id }) {
                        notes[index] = saved
                    } else {
                        notes.insert(saved, at: 0)
                    }
                    persist()
                }
            }
        }
    }

    private func create() {
        if password != password2 {
            errorMessage = L.pick(lang, "كلمتا المرور غير متطابقتين", "The two passwords do not match")
            return
        }
        notes = []
        unlocked = true
        persist()
        if let tool = ToolRegistry.tool("secureNotes") {
            store.recordUse(tool: tool, outputs: [])
        }
    }

    private func unlock() {
        do {
            let data = try Data(contentsOf: notesURL)
            let plain = try CryptoTools.decrypt(data: data, password: password)
            notes = try JSONDecoder().decode([SecureNote].self, from: plain)
            unlocked = true
            errorMessage = nil
        } catch {
            errorMessage = L.pick(lang, "كلمة المرور غير صحيحة", "The password is incorrect")
        }
    }

    private func persist() {
        do {
            let plain = try JSONEncoder().encode(notes)
            let encrypted = try CryptoTools.encrypt(data: plain, password: password)
            try Files.write(encrypted, to: notesURL)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

struct NoteEditorView: View {
    @EnvironmentObject var store: Store
    private var lang: String { store.settings.language }
    @Environment(\.dismiss) var dismiss
    @State var note: SecureNote
    let onSave: (SecureNote) -> Void
    var body: some View {
        NavigationStack {
            Form {
                TextField(L.pick(lang, "العنوان", "Title"), text: $note.title)
                TextEditor(text: $note.body)
                    .frame(minHeight: 220)
            }
            .energyList()
            .navigationTitle(L.pick(lang, "ملاحظة آمنة", "Secure note"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.pick(lang, "إلغاء", "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.pick(lang, "احفظ", "Save")) {
                        var saved = note
                        saved.date = Date()
                        onSave(saved)
                        dismiss()
                    }
                }
            }
        }
    }
}
