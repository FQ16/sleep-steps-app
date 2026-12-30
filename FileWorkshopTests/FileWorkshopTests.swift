import XCTest
import UIKit
import PDFKit

final class FileWorkshopTests: XCTestCase {
    var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("fw-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        Files.ensure(Files.library)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func makeFile(_ name: String, _ content: String) throws -> URL {
        let url = tempDir.appendingPathComponent(name)
        try Data(content.utf8).write(to: url)
        return url
    }

    private func makeImage(width: CGFloat = 400, height: CGFloat = 300, color: UIColor = .systemTeal) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        return renderer.image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 64),
                .foregroundColor: UIColor.white,
            ]
            ("Hello" as NSString).draw(at: CGPoint(x: 40, y: 100), withAttributes: attrs)
        }
    }

    private func makePDF(pages: Int = 3) throws -> URL {
        let body = (1...pages).map { "صفحة رقم \($0) فيها نص للاختبار وكلمة مميزة هدف" }
            .joined(separator: "\n")
        // نبني مستندًا متعدد الصفحات بدمج مستندات أحادية
        var urls: [URL] = []
        for i in 1...pages {
            urls.append(try PDFTools.fromText(title: "اختبار \(i)",
                                              body: "صفحة رقم \(i) فيها نص للاختبار وكلمة مميزة هدف",
                                              fontSize: 18))
        }
        _ = body
        if urls.count == 1 { return urls[0] }
        return try PDFTools.merge(urls)
    }

    // MARK: سجل الأدوات

    func testRegistryCountAndUniqueness() {
        XCTAssertGreaterThanOrEqual(ToolRegistry.all.count, 120)
        XCTAssertEqual(Set(ToolRegistry.all.map { $0.id }).count, ToolRegistry.all.count)
        for category in ToolCategory.allCases {
            XCTAssertFalse(ToolRegistry.tools(in: category).isEmpty, "قسم فارغ: \(category.title)")
        }
    }

    func testSpecialIDsExistInRegistry() {
        for id in ToolEngine.specialIDs {
            XCTAssertNotNil(ToolRegistry.tool(id), "أداة خاصة غير مسجلة: \(id)")
        }
    }

    func testSuggestionsByExtension() {
        XCTAssertFalse(ToolRegistry.suggested(forExtension: "pdf").isEmpty)
        XCTAssertFalse(ToolRegistry.suggested(forExtension: "zip").isEmpty)
        XCTAssertFalse(ToolRegistry.suggested(forExtension: "mp4").isEmpty)
        XCTAssertFalse(ToolRegistry.suggested(forExtension: "unknown").isEmpty)
    }

    // MARK: أرشيف

    func testZipRoundTripDeflate() throws {
        let a = try makeFile("أول.txt", String(repeating: "نص متكرر للضغط ", count: 200))
        let b = try makeFile("ثان.txt", "محتوى قصير")
        let data = try ZipTools.create(files: [a, b], level: 2)
        let archive = tempDir.appendingPathComponent("test.zip")
        try data.write(to: archive)
        let entries = try ZipTools.entries(of: data)
        XCTAssertEqual(entries.count, 2)
        let outDir = tempDir.appendingPathComponent("out", isDirectory: true)
        let written = try ZipTools.extract(archive: archive, to: outDir)
        XCTAssertEqual(written.count, 2)
        let restored = try String(contentsOf: outDir.appendingPathComponent("أول.txt"), encoding: .utf8)
        XCTAssertEqual(restored, String(repeating: "نص متكرر للضغط ", count: 200))
    }

    func testZipStoreAndPreviewAndTest() throws {
        let a = try makeFile("a.txt", "بيانات")
        let data = try ZipTools.create(files: [a], level: 0)
        let archive = tempDir.appendingPathComponent("store.zip")
        try data.write(to: archive)
        XCTAssertTrue(try ZipTools.preview(archive: archive).contains("a.txt"))
        XCTAssertTrue(try ZipTools.test(archive: archive).contains("سليم"))
    }

    func testZipSlipRejected() {
        XCTAssertNil(ZipTools.safeDestination(entryName: "../evil.txt", in: tempDir))
        XCTAssertNil(ZipTools.safeDestination(entryName: "a/../../evil.txt", in: tempDir))
        XCTAssertNotNil(ZipTools.safeDestination(entryName: "folder/ok.txt", in: tempDir))
    }

    func testCorruptZipThrows() throws {
        let bad = try makeFile("bad.zip", "ليس أرشيفًا")
        XCTAssertThrowsError(try ZipTools.preview(archive: bad))
    }

    func testSplitAndJoin() throws {
        let data = Data((0..<5000).map { UInt8($0 % 251) })
        let file = tempDir.appendingPathComponent("big.bin")
        try data.write(to: file)
        let parts = try ZipTools.split(file: file, partBytes: 1024, to: tempDir)
        XCTAssertEqual(parts.count, 5)
        let joined = try ZipTools.join(parts: parts.reversed(), name: "joined.bin", to: tempDir)
        XCTAssertEqual(try Data(contentsOf: joined), data)
    }

    func testTarExtract() throws {
        // بناء أرشيف تار بسيط يدويًا
        var tar = Data()
        let content = Data("محتوى تار".utf8)
        var header = Data(count: 512)
        let name = Data("hello.txt".utf8)
        header.replaceSubrange(0..<name.count, with: name)
        let sizeField = Data(String(format: "%011o", content.count).utf8)
        header.replaceSubrange(124..<(124 + sizeField.count), with: sizeField)
        header[156] = 48 // صفر: ملف عادي
        tar.append(header)
        tar.append(content)
        tar.append(Data(count: 512 - (content.count % 512)))
        tar.append(Data(count: 1024))
        let archive = tempDir.appendingPathComponent("test.tar")
        try tar.write(to: archive)
        let outDir = tempDir.appendingPathComponent("tar-out", isDirectory: true)
        let written = try ZipTools.extractTar(archive: archive, to: outDir)
        XCTAssertEqual(written.count, 1)
        XCTAssertEqual(try String(contentsOf: written[0], encoding: .utf8), "محتوى تار")
    }

    func testCRC32KnownValue() {
        XCTAssertEqual(CRC32.compute(Data("123456789".utf8)), 0xCBF43926)
    }

    // MARK: تشفير وبصمة

    func testCryptoRoundTrip() throws {
        let plain = Data("سر مهم جدًا".utf8)
        let encrypted = try CryptoTools.encrypt(data: plain, password: "كلمة-سر-قوية")
        XCTAssertNotEqual(encrypted, plain)
        XCTAssertEqual(try CryptoTools.decrypt(data: encrypted, password: "كلمة-سر-قوية"), plain)
    }

    func testCryptoWrongPasswordThrows() throws {
        let encrypted = try CryptoTools.encrypt(data: Data("x".utf8), password: "صحيحة1")
        XCTAssertThrowsError(try CryptoTools.decrypt(data: encrypted, password: "خاطئة1"))
        XCTAssertThrowsError(try CryptoTools.decrypt(data: Data("ليس مشفرًا".utf8), password: "صحيحة1"))
    }

    func testSHA256KnownValue() {
        XCTAssertEqual(Files.sha256(data: Data("abc".utf8)),
                       "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    // MARK: صفحات ونصوص ووحدات

    func testParsePages() throws {
        XCTAssertEqual(try parsePages("1,3-5", total: 10), [0, 2, 3, 4])
        XCTAssertEqual(try parsePages("", total: 3), [0, 1, 2])
        XCTAssertEqual(try parsePages("2,2,99", total: 5), [1])
        XCTAssertThrowsError(try parsePages("أبجد", total: 5))
        XCTAssertThrowsError(try parsePages("50", total: 5))
    }

    func testParseRanges() throws {
        XCTAssertEqual(try parseRanges("1-2,4", total: 6), [[0, 1], [3]])
    }

    func testTextTools() {
        XCTAssertTrue(TextTools.count("كلمة كلمة كلمة").contains("3"))
        XCTAssertEqual(TextTools.dedup("أ\nب\nأ", sorted: false), "أ\nب")
        XCTAssertEqual(TextTools.sortLines("ب\nأ", mode: "أبجدي صاعد"), "أ\nب")
        XCTAssertTrue(TextTools.links("زر https://example.com وراسل a@b.com").contains("example.com"))
        XCTAssertTrue(TextTools.compare("أ\nب", "أ\nج").contains("في الأول فقط"))
    }

    func testUnits() throws {
        XCTAssertEqual(try UnitTools.convert(value: 1, from: "كيلومتر", to: "متر"), 1000, accuracy: 0.001)
        XCTAssertEqual(try UnitTools.convert(value: 100, from: "درجة مئوية", to: "درجة فهرنهايت"), 212, accuracy: 0.001)
        XCTAssertThrowsError(try UnitTools.convert(value: 1, from: "كيلومتر", to: "كيلوغرام"))
        XCTAssertEqual(UnitTools.dataConvert(value: 1, from: "جيجابايت", to: "ميجابايت"), 1024, accuracy: 0.001)
    }

    func testColorAndPasswordAndQR() throws {
        XCTAssertTrue(try GenTools.colorReport("#0E7A6E").contains("#0E7A6E"))
        XCTAssertThrowsError(try GenTools.colorReport("ليس لونًا"))
        let passwords = GenTools.passwords(length: 16, count: 3, symbols: true, digits: true)
        XCTAssertEqual(passwords.count, 3)
        XCTAssertTrue(passwords.allSatisfy { $0.count == 16 })
        XCTAssertNotNil(GenTools.qrImage(text: "https://example.com"))
        XCTAssertNotNil(GenTools.barcodeImage(text: "123456789"))
    }

    // MARK: بي دي إف

    func testPDFCreateAndExtractText() throws {
        let url = try makePDF(pages: 2)
        let doc = try PDFTools.open(url)
        XCTAssertEqual(doc.pageCount, 2)
        let text = try PDFTools.extractText(url)
        XCTAssertTrue(text.contains("هدف"))
    }

    func testPDFSplitDeleteReverseRotate() throws {
        let url = try makePDF(pages: 3)
        let parts = try PDFTools.splitEach(url)
        XCTAssertEqual(parts.count, 3)
        let deleted = try PDFTools.deletePages(url, pages: [1])
        XCTAssertEqual(try PDFTools.open(deleted).pageCount, 2)
        let reversed = try PDFTools.subset(url, pages: [2, 1, 0], suffix: "معكوس")
        XCTAssertEqual(try PDFTools.open(reversed).pageCount, 3)
        let rotated = try PDFTools.rotate(url, angle: 90, pagesText: "1")
        XCTAssertEqual(try PDFTools.open(rotated).page(at: 0)?.rotation, 90)
        XCTAssertThrowsError(try PDFTools.deletePages(url, pages: [0, 1, 2]))
    }

    func testPDFSearchAndHighlight() throws {
        let url = try makePDF(pages: 2)
        XCTAssertTrue(try PDFTools.search(url, term: "هدف").contains("موضع"))
        let (highlighted, _) = try PDFTools.highlight(url, term: "هدف")
        XCTAssertTrue(FileManager.default.fileExists(atPath: highlighted.path))
        XCTAssertThrowsError(try PDFTools.highlight(url, term: "كلمة-غير-موجودة-أبدًا"))
    }

    func testPDFOverlays() throws {
        let url = try makePDF(pages: 2)
        let watermarked = try PDFTools.watermarkText(url, text: "نسخة خاصة", opacity: 0.3, fontSize: 48)
        XCTAssertEqual(try PDFTools.open(watermarked).pageCount, 2)
        let numbered = try PDFTools.pageNumbers(url, pos: "أسفل الوسط", start: 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: numbered.path))
        let stamped = try PDFTools.dateStamp(url, allPages: false, label: "التاريخ")
        XCTAssertTrue(FileManager.default.fileExists(atPath: stamped.path))
        let annotated = try PDFTools.annotateText(url, text: "تعليق", pageNumber: 1, pos: "أسفل",
                                                  colorName: "أحمر", fontSize: 18)
        XCTAssertFalse((try PDFTools.open(annotated).page(at: 0)?.annotations ?? []).isEmpty)
        let shaped = try PDFTools.addShape(url, shape: "مستطيل", pageNumber: 1, colorName: "أزرق")
        XCTAssertTrue(FileManager.default.fileExists(atPath: shaped.path))
        let noted = try PDFTools.addNote(url, text: "ملاحظة", pageNumber: 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: noted.path))
    }

    func testPDFProtectUnlock() throws {
        let url = try makePDF(pages: 1)
        let protected = try PDFTools.protect(url, password: "سر1234")
        XCTAssertThrowsError(try PDFTools.open(protected))
        XCTAssertThrowsError(try PDFTools.unlock(protected, password: "خاطئة"))
        let unlocked = try PDFTools.unlock(protected, password: "سر1234")
        XCTAssertEqual(try PDFTools.open(unlocked).pageCount, 1)
    }

    func testPDFMetadata() throws {
        let url = try makePDF(pages: 1)
        let edited = try PDFTools.editMetadata(url, title: "عنواني", author: "أيوب", subject: "موضوع")
        XCTAssertTrue(try PDFTools.metadata(edited).contains("عنواني"))
        let cleaned = try PDFTools.removeMetadata(edited)
        XCTAssertTrue(try PDFTools.metadata(cleaned).contains("العنوان: غير موجود"))
    }

    func testPDFCompressFlattenRepairResizeCropBlank() throws {
        let url = try makePDF(pages: 2)
        let (compressed, note) = try PDFTools.compress(url, level: "متوسط")
        XCTAssertTrue(FileManager.default.fileExists(atPath: compressed.path))
        XCTAssertTrue(note.contains("الحجم"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try PDFTools.flatten(url).path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try PDFTools.repair(url).path))
        let resized = try PDFTools.resizePages(url, sizeName: "أخمسة")
        let size = try PDFTools.open(resized).page(at: 0)?.bounds(for: .mediaBox).size
        XCTAssertEqual(size?.width ?? 0, 420, accuracy: 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: try PDFTools.cropMargins(url, percent: 10).path))
        let withBlank = try PDFTools.addBlankPages(url, count: 2, after: 0)
        XCTAssertEqual(try PDFTools.open(withBlank).pageCount, 4)
    }

    func testPDFToImagesAndFromImages() throws {
        let imageURL = try ImageTools.save(makeImage(), base: "صورة", suffix: "اختبار", quality: 0.9)
        let pdf = try PDFTools.fromImages([imageURL, imageURL], sizeName: "حسب الصورة", quality: 0.9)
        XCTAssertEqual(try PDFTools.open(pdf).pageCount, 2)
        let images = try PDFTools.toImages(pdf, format: "بي إن جي", dpi: "منخفضة")
        XCTAssertEqual(images.count, 2)
        XCTAssertEqual(images[0].pathExtension, "png")
    }

    func testCorruptPDFThrows() throws {
        let bad = try makeFile("bad.pdf", "ليس مستندًا")
        XCTAssertThrowsError(try PDFTools.open(bad))
    }

    func testPDFCompare() throws {
        let a = try makePDF(pages: 1)
        let report = try PDFTools.compare(a, a)
        XCTAssertTrue(report.contains("مشتركة"))
    }

    // MARK: مكتب

    func testWordGenerateAndReadBack() throws {
        let docx = try OfficeTools.makeWord(pageTexts: ["سطر أول", "سطر ثانٍ\nسطر ثالث"], base: "اختبار")
        XCTAssertEqual(docx.pathExtension, "docx")
        let text = try OfficeTools.readWord(docx)
        XCTAssertTrue(text.contains("سطر أول"))
        XCTAssertTrue(text.contains("سطر ثالث"))
    }

    func testExcelGenerateAndReadBack() throws {
        let xlsx = try OfficeTools.makeExcel(pageTexts: ["الاسم   العمر\nأيوب   22"], base: "اختبار")
        XCTAssertEqual(xlsx.pathExtension, "xlsx")
        let text = try OfficeTools.readExcel(xlsx)
        XCTAssertTrue(text.contains("أيوب"))
    }

    func testPPTGenerateAndReadBack() throws {
        let pdf = try makePDF(pages: 2)
        let pptx = try OfficeTools.makePPT(pdf: pdf)
        XCTAssertEqual(pptx.pathExtension, "pptx")
        let slides = try OfficeTools.readPPT(pptx)
        XCTAssertEqual(slides.count, 2)
    }

    func testHTMLGenerate() throws {
        let html = try OfficeTools.makeHTML(pageTexts: ["نص <خطير>"], base: "اختبار")
        let content = try String(contentsOf: html, encoding: .utf8)
        XCTAssertTrue(content.contains("&lt;خطير&gt;"))
        XCTAssertTrue(content.contains("dir=\"rtl\""))
    }

    // MARK: صور

    func testImageOperations() throws {
        let image = makeImage()
        let resized = ImageTools.resized(image, to: CGSize(width: 200, height: 150))
        XCTAssertEqual(resized.size.width, 200, accuracy: 1)
        XCTAssertEqual(ImageTools.cropped(image, ratio: 1).size.width,
                       ImageTools.cropped(image, ratio: 1).size.height, accuracy: 1)
        let rotated = ImageTools.rotated(image, op: "تدوير يمين")
        XCTAssertEqual(rotated.size.width, image.size.height, accuracy: 1)
        let flipped = ImageTools.rotated(image, op: "قلب أفقي")
        XCTAssertEqual(flipped.size.width, image.size.width, accuracy: 1)
        for name in ImageTools.filterNames {
            XCTAssertNotNil(try ImageTools.filtered(image, name: name).cgImage, "فلتر فشل: \(name)")
        }
        let grid = ImageTools.grid(images: [image, image, image, image], cols: 2, gap: 10)
        XCTAssertGreaterThan(grid.size.width, 1000)
        let watermarked = ImageTools.watermark(image, text: "حقوقي", opacity: 0.4)
        XCTAssertNotNil(watermarked.cgImage)
        let withText = ImageTools.textOnImage(image, text: "مرحبا", pos: "أسفل",
                                              colorName: "أبيض", fontSize: 48)
        XCTAssertNotNil(withText.cgImage)
    }

    func testImageEncodeFormats() throws {
        let image = makeImage()
        XCTAssertEqual(try ImageTools.encode(image, format: "جي بي إي جي", quality: 0.8).1, "jpg")
        XCTAssertEqual(try ImageTools.encode(image, format: "بي إن جي", quality: 0.8).1, "png")
        XCTAssertEqual(try ImageTools.encode(image, format: "تيف", quality: 0.8).1, "tiff")
    }

    func testImageTargetSize() throws {
        let big = makeImage(width: 1600, height: 1200, color: .systemPurple)
        let dest = try ImageTools.targetSize(big, kb: 120)
        XCTAssertLessThanOrEqual(Fmt.size(of: dest), 130 * 1024)
    }

    func testImageOCR() throws {
        let image = makeImage(width: 900, height: 400, color: .white)
        // نرسم نصًا أسود كبيرًا واضحًا
        let renderer = UIGraphicsImageRenderer(size: image.size)
        let clear = renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: image.size))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 110),
                .foregroundColor: UIColor.black,
            ]
            ("Hello World" as NSString).draw(at: CGPoint(x: 60, y: 130), withAttributes: attrs)
        }
        let text = try ImageTools.ocrText(image: clear)
        XCTAssertTrue(text.lowercased().contains("hello"))
    }

    // MARK: تحميل (تحليل فقط دون شبكة)

    func testDownloadLinkExtraction() {
        let html = """
        <html><head>
        <meta property="og:title" content="مقطع جميل">
        <meta property="og:video" content="https://cdn.example.com/video.mp4?token=1">
        <meta property="og:image" content="https://cdn.example.com/thumb.jpg">
        </head><body>
        <script>var a = "https:\\/\\/cdn.example.com\\/audio.m4a";</script>
        </body></html>
        """
        let base = URL(string: "https://www.tiktok.com/@user/video/1")!
        let links = DownloadTools.extractLinks(fromHTML: html, base: base)
        XCTAssertTrue(links.contains { $0.kind == "مقطع" })
        XCTAssertTrue(links.contains { $0.kind == "صورة" })
        XCTAssertTrue(links.contains { $0.kind == "صوت" })
        XCTAssertEqual(DownloadTools.platform(for: base), "تيك توك")
        XCTAssertEqual(DownloadTools.pageTitle(fromHTML: html), "مقطع جميل")
        XCTAssertEqual(DownloadTools.isDirectMedia(URL(string: "https://x.com/a.mp4")!), "مقطع")
        XCTAssertNil(DownloadTools.isDirectMedia(URL(string: "https://x.com/page")!))
    }

    // MARK: محرك الأدوات

    func testEngineTextAndQuickTools() async throws {
        let count = try await ToolEngine.run(tool: ToolRegistry.tool("txtCount")!,
                                             inputs: [], params: [:], text: "واحد اثنان ثلاثة")
        XCTAssertTrue((count.text ?? "").contains("3"))
        let unit = try await ToolEngine.run(tool: ToolRegistry.tool("unitConvert")!,
                                            inputs: [],
                                            params: ["value": "2", "from": "كيلومتر", "to": "متر"],
                                            text: "")
        XCTAssertTrue((unit.text ?? "").contains("2000"))
        let qr = try await ToolEngine.run(tool: ToolRegistry.tool("qrCreate")!,
                                          inputs: [], params: [:], text: "https://example.com")
        XCTAssertEqual(qr.files.count, 1)
    }

    func testEngineZipAndEncryptFlow() async throws {
        let file = try makeFile("وثيقة.txt", "محتوى مهم")
        let zipped = try await ToolEngine.run(tool: ToolRegistry.tool("zipCreate")!,
                                              inputs: [file],
                                              params: ["name": "أرشيف-اختبار", "level": "متوسط"],
                                              text: "")
        XCTAssertEqual(zipped.files.count, 1)
        let extracted = try await ToolEngine.run(tool: ToolRegistry.tool("zipExtract")!,
                                                 inputs: zipped.files, params: [:], text: "")
        XCTAssertEqual(extracted.files.count, 1)

        let encrypted = try await ToolEngine.run(tool: ToolRegistry.tool("encryptFile")!,
                                                 inputs: [file],
                                                 params: ["pass": "سر1234", "pass2": "سر1234"],
                                                 text: "")
        XCTAssertEqual(encrypted.files[0].pathExtension, "fwenc")
        let decrypted = try await ToolEngine.run(tool: ToolRegistry.tool("decryptFile")!,
                                                 inputs: encrypted.files,
                                                 params: ["pass": "سر1234"], text: "")
        XCTAssertEqual(try String(contentsOf: decrypted.files[0], encoding: .utf8), "محتوى مهم")
    }

    func testEngineRejectsMismatchedPasswords() async throws {
        let file = try makeFile("x.txt", "x")
        do {
            _ = try await ToolEngine.run(tool: ToolRegistry.tool("encryptFile")!,
                                         inputs: [file],
                                         params: ["pass": "أولى123", "pass2": "ثانية123"],
                                         text: "")
            XCTFail("كان يجب أن يفشل")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("غير متطابقتين"))
        }
    }

    func testMediaInfoRejectsNonMedia() async throws {
        let file = try makeFile("not-media.txt", "نص")
        do {
            _ = try await MediaTools.info(of: file)
            XCTFail("كان يجب أن يفشل")
        } catch {
            // متوقع
        }
    }
}
