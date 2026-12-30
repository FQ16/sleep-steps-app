import XCTest
import UIKit
import PDFKit

final class MegaWorkshopTests: XCTestCase {

    private var arabicText: String {
        """
        الذكاء الاصطناعي يغيّر طريقة تعلّم الطلاب في الجامعات. يستخدم الطالب أدوات ذكية لتلخيص المحاضرات واستخراج النقاط الرئيسية.
        التعلم العميق فرع من الذكاء الاصطناعي يعتمد على الشبكات العصبية. في عام 2024 انتشرت النماذج اللغوية في التعليم والعمل.
        تساعد الترجمة الآلية الطالب على فهم المراجع الأجنبية بسرعة. الخصوصية مهمة لأن ملفات الطالب تبقى على جهازه.
        """
    }

    private func tool(_ id: String) throws -> ToolDef {
        try XCTUnwrap(ToolRegistry.tool(id), "أداة مفقودة: \(id)")
    }

    private func run(_ id: String, inputs: [URL] = [], params: [String: String] = [:],
                     text: String = "") async throws -> ToolResult {
        try await ToolEngine.run(tool: try tool(id), inputs: inputs, params: params, text: text)
    }

    private func makeImageFile() throws -> URL {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 240))
        let image = renderer.image { ctx in
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 60, y: 60, width: 200, height: 120))
            ("ENERGY" as NSString).draw(at: CGPoint(x: 90, y: 100), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 34),
                .foregroundColor: UIColor.black,
            ])
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mega-\(UUID().uuidString).png")
        try XCTUnwrap(image.pngData()).write(to: url)
        return url
    }

    private func makePDFFile(pages: Int = 3) throws -> URL {
        var urls: [URL] = []
        for i in 1...pages {
            urls.append(try PDFTools.fromText(
                title: "محاضرة \(i)",
                body: "صفحة \(i) عن الذكاء الاصطناعي والتعلم العميق والترجمة والخصوصية في التعليم.",
                fontSize: 18))
        }
        return pages == 1 ? urls[0] : try PDFTools.merge(urls)
    }

    // MARK: كتالوج توليدي على كل مدخل

    func testCatalogCountUniquenessAndExecutors() {
        XCTAssertGreaterThanOrEqual(ToolRegistry.all.count, 8000,
                                    "العدد الفعلي: \(ToolRegistry.all.count)")
        XCTAssertEqual(Set(ToolRegistry.all.map { $0.id }).count, ToolRegistry.all.count,
                       "معرفات مكررة في الكتالوج")
        let familyTotal = ToolRegistry.familyCounts.reduce(0) { $0 + $1.count }
        XCTAssertEqual(familyTotal, ToolRegistry.all.count)
        for tool in ToolRegistry.all {
            XCTAssertFalse(tool.title.isEmpty, tool.id)
            XCTAssertFalse(tool.localizedTitle("en").isEmpty, tool.id)
            XCTAssertFalse(tool.summary.isEmpty, tool.id)
            XCTAssertFalse(tool.localizedSummary("en").isEmpty, tool.id)
            XCTAssertFalse(tool.family.isEmpty, tool.id)
            XCTAssertFalse(tool.familyEN.isEmpty, tool.id)
            XCTAssertFalse(tool.icon.isEmpty, tool.id)
            if tool.id.hasPrefix("mega.") {
                XCTAssertFalse(tool.preset.isEmpty, "بلا إعداد مهيأ: \(tool.id)")
                let kind = tool.preset["kind"] ?? ""
                XCTAssertTrue(MegaEngine.knownKinds.contains(kind),
                              "منفذ غير معروف \(kind) في \(tool.id)")
            }
            if tool.cat == .ai {
                XCTAssertTrue(tool.aiMode == "device" || tool.aiMode == "pc",
                              "أداة ذكاء بلا وسم مصدر: \(tool.id)")
            }
        }
    }

    func testCatalogPresetIndicesInRange() {
        for tool in ToolRegistry.all where tool.id.hasPrefix("mega.") {
            let preset = tool.preset
            switch preset["kind"] ?? "" {
            case "unit":
                let group = MegaEngine.presetInt(preset, "group", -1)
                XCTAssertTrue(MegaCatalog.unitGroups.indices.contains(group), tool.id)
                if MegaCatalog.unitGroups.indices.contains(group) {
                    let units = MegaCatalog.unitGroups[group].units
                    XCTAssertTrue(units.indices.contains(MegaEngine.presetInt(preset, "from", -1)), tool.id)
                    XCTAssertTrue(units.indices.contains(MegaEngine.presetInt(preset, "to", -1)), tool.id)
                    XCTAssertNotEqual(preset["from"], preset["to"], tool.id)
                }
            case "currency":
                XCTAssertTrue(MegaCatalog.currencies.indices.contains(MegaEngine.presetInt(preset, "from", -1)), tool.id)
                XCTAssertTrue(MegaCatalog.currencies.indices.contains(MegaEngine.presetInt(preset, "to", -1)), tool.id)
                XCTAssertNotEqual(preset["from"], preset["to"], tool.id)
            case "base":
                let from = MegaEngine.presetInt(preset, "from", 0)
                let to = MegaEngine.presetInt(preset, "to", 0)
                XCTAssertTrue((2...36).contains(from) && (2...36).contains(to), tool.id)
                XCTAssertNotEqual(from, to, tool.id)
            case "timezone":
                XCTAssertTrue(MegaCatalog.timezones.indices.contains(MegaEngine.presetInt(preset, "from", -1)), tool.id)
                XCTAssertTrue(MegaCatalog.timezones.indices.contains(MegaEngine.presetInt(preset, "to", -1)), tool.id)
            case "calendar":
                XCTAssertTrue(MegaCatalog.calendars.indices.contains(MegaEngine.presetInt(preset, "from", -1)), tool.id)
                XCTAssertTrue(MegaCatalog.calendars.indices.contains(MegaEngine.presetInt(preset, "to", -1)), tool.id)
            default:
                break
            }
        }
    }

    func testSearchFindsArabicAndEnglish() {
        XCTAssertFalse(ToolRegistry.search("اضغط").isEmpty)
        XCTAssertFalse(ToolRegistry.search("compress").isEmpty)
        XCTAssertFalse(ToolRegistry.search("ENE").isEmpty)
        XCTAssertTrue(ToolRegistry.search("كلمة-مستحيلة-جدًا-٩٩٩").isEmpty)
    }

    // MARK: تنفيذ عائلات رخيصة

    func testCheapFamiliesExecute() async throws {
        let unit = try await run("mega.unit.0.0.1", params: ["value": "100"])
        XCTAssertFalse((unit.text ?? "").isEmpty)
        let currency = ToolRegistry.all.first { $0.preset["kind"] == "currency" }
        let currencyTool = try XCTUnwrap(currency)
        let converted = try await ToolEngine.run(tool: currencyTool, inputs: [],
                                                 params: ["amount": "10", "rate": "3.75"], text: "")
        XCTAssertTrue((converted.text ?? "").contains("37"))
        do {
            _ = try await ToolEngine.run(tool: currencyTool, inputs: [],
                                         params: ["amount": "10", "rate": "0"], text: "")
            XCTFail("العملة بلا سعر يجب أن تُرفض")
        } catch {
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
        let base = try await run("mega.base.10.2", text: "255")
        XCTAssertTrue((base.text ?? "").contains("11111111"))
        let zone = ToolRegistry.all.first { $0.preset["kind"] == "timezone" }
        let zoneResult = try await ToolEngine.run(tool: try XCTUnwrap(zone), inputs: [],
                                                  params: ["time": "2026-01-01 12:00"], text: "")
        XCTAssertFalse((zoneResult.text ?? "").isEmpty)
        let calendar = ToolRegistry.all.first { $0.preset["kind"] == "calendar" }
        let calendarResult = try await ToolEngine.run(tool: try XCTUnwrap(calendar), inputs: [],
                                                      params: ["date": "2026-01-01"], text: "")
        XCTAssertFalse((calendarResult.text ?? "").isEmpty)
    }

    func testTextEncodingHashValidateGenerateExecute() async throws {
        let sample = "مرحبًا ENERGY 123 test@example.com https://example.com"
        for kind in ["textOp", "encode", "hashText", "validate"] {
            let tools = ToolRegistry.all.filter { $0.preset["kind"] == kind }
            XCTAssertFalse(tools.isEmpty, kind)
            var successes = 0
            for tool in tools.prefix(40) {
                var params: [String: String] = [:]
                for param in tool.params { params[param.key] = param.def.isEmpty ? "مفتاح" : param.def }
                if let result = try? await ToolEngine.run(tool: tool, inputs: [],
                                                          params: params, text: sample),
                   !(result.text ?? "").isEmpty || !result.files.isEmpty {
                    successes += 1
                }
            }
            XCTAssertGreaterThan(successes, 10, "عائلة \(kind) نجاحاتها قليلة: \(successes)")
        }
        for tool in ToolRegistry.all.filter({ $0.preset["kind"] == "generate" }).prefix(30) {
            let result = try await ToolEngine.run(tool: tool, inputs: [], params: [:], text: "")
            XCTAssertTrue(!(result.text ?? "").isEmpty || !result.files.isEmpty
                          || result.image != nil, tool.id)
        }
    }

    func testCalculatorsExecute() async throws {
        let tools = ToolRegistry.all.filter { $0.preset["kind"] == "calc" }
        XCTAssertGreaterThan(tools.count, 100)
        var successes = 0
        for tool in tools {
            var params: [String: String] = [:]
            for param in tool.params {
                params[param.key] = param.def.isEmpty ? "10" : param.def
            }
            if params["list"] != nil { params["list"] = "1,2,3,4,5" }
            if params["date"] != nil { params["date"] = "2026-01-01" }
            if params["date2"] != nil { params["date2"] = "2026-02-01" }
            if let result = try? await ToolEngine.run(tool: tool, inputs: [],
                                                      params: params, text: "42"),
               !(result.text ?? "").isEmpty {
                successes += 1
            }
        }
        XCTAssertGreaterThan(successes, tools.count / 2,
                             "حاسبات ناجحة \(successes) من \(tools.count)")
    }

    func testColorAndCodeExecute() async throws {
        for kind in ["colorConvert", "colorPalette", "colorContrast", "qr", "code"] {
            let tools = ToolRegistry.all.filter { $0.preset["kind"] == kind }
            XCTAssertFalse(tools.isEmpty, kind)
            let tool = tools[0]
            var params: [String: String] = [:]
            for param in tool.params { params[param.key] = param.def.isEmpty ? "#0E7A6E" : param.def }
            let result = try await ToolEngine.run(tool: tool, inputs: [], params: params,
                                                  text: "ENERGY")
            XCTAssertTrue(!(result.text ?? "").isEmpty || !result.files.isEmpty
                          || result.image != nil, tool.id)
        }
    }

    // MARK: ذكاء على الجهاز

    func testOnDeviceAITextTools() async throws {
        let summary = try await run("mega.ai.summary.30.1", text: arabicText)
        XCTAssertFalse((summary.text ?? "").isEmpty)
        let questions = try await run("mega.ai.questions.4.10", text: arabicText)
        XCTAssertFalse((questions.text ?? "").isEmpty)
        let simplify = try await run("mega.ai.simplify.2", text: arabicText)
        XCTAssertFalse((simplify.text ?? "").isEmpty)
        let tools = ToolRegistry.all.filter { $0.preset["kind"] == "aiText" }
        XCTAssertGreaterThan(tools.count, 50)
        var successes = 0
        for tool in tools.prefix(60) {
            var params: [String: String] = [:]
            for param in tool.params { params[param.key] = param.def.isEmpty ? "الذكاء" : param.def }
            if let result = try? await ToolEngine.run(tool: tool, inputs: [],
                                                      params: params, text: arabicText),
               !(result.text ?? "").isEmpty {
                successes += 1
            }
        }
        XCTAssertGreaterThan(successes, 30, "ذكاء نصي ناجح \(successes)")
    }

    func testOnDeviceAIDocumentAndLibrary() async throws {
        let pdf = try makePDFFile()
        let docSummary = try await run("mega.ai.doc.0", inputs: [pdf])
        XCTAssertFalse((docSummary.text ?? "").isEmpty)
        let library = try await run("mega.ai.library.0", params: ["question": "ذكاء"])
        XCTAssertFalse((library.text ?? "").isEmpty)
    }

    func testPCMockBodyEndpointAndParsing() throws {
        let ollama = AIEngine.pcEndpoint(baseURL: "http://192.168.1.10:11434")
        XCTAssertEqual(ollama?.openAIStyle, false)
        XCTAssertTrue(ollama?.url.absoluteString.hasSuffix("/api/chat") == true)
        let openAI = AIEngine.pcEndpoint(baseURL: "http://192.168.1.10:1234/v1")
        XCTAssertEqual(openAI?.openAIStyle, true)
        XCTAssertNil(AIEngine.pcEndpoint(baseURL: ""))
        let body = try AIEngine.pcRequestBody(model: "model-x", system: "ENE",
                                             prompt: "مرحبًا", openAIStyle: false)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["model"] as? String, "model-x")
        let ollamaReply = Data(#"{"message":{"content":"جاهز"}}"#.utf8)
        XCTAssertEqual(try AIEngine.parsePCResponse(ollamaReply), "جاهز")
        let openAIReply = Data(#"{"choices":[{"message":{"content":"Ready"}}]}"#.utf8)
        XCTAssertEqual(try AIEngine.parsePCResponse(openAIReply), "Ready")
    }

    func testPCToolRefusesWithoutConnection() async throws {
        let tool = try XCTUnwrap(ToolRegistry.all.first { $0.preset["kind"] == "aiPC" })
        do {
            _ = try await ToolEngine.run(tool: tool, inputs: [], params: [:],
                                         text: "ترجم هذا", settings: AppSettings())
            XCTFail("أداة كمبيوتر بلا ربط يجب أن تُرفض")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("كمبيوتر"))
        }
    }

    // MARK: موجه ENE

    func testENERouterArabicEnglishAndConfirmation() throws {
        let session = ENESession()
        let arabic = try XCTUnwrap(ENERouter.plan(request: "اضغط الصورة",
                                                  attachmentExtension: "jpg", session: session))
        XCTAssertNotNil(ToolRegistry.tool(arabic.toolID))
        let english = try XCTUnwrap(ENERouter.plan(request: "compress this photo",
                                                   attachmentExtension: "jpg", session: session))
        XCTAssertNotNil(ToolRegistry.tool(english.toolID))
        let summary = try XCTUnwrap(ENERouter.plan(request: "لخّص المحاضرة",
                                                   attachmentExtension: "pdf", session: session))
        XCTAssertNotNil(ToolRegistry.tool(summary.toolID))
        let delete = try XCTUnwrap(ENERouter.plan(request: "احذف الملف",
                                                  attachmentExtension: "pdf", session: session))
        XCTAssertTrue(delete.needsConfirmation)
        XCTAssertTrue(delete.destructive)
        var followSession = ENESession()
        followSession.lastToolID = "mega.img.compress.60.80"
        let follow = try XCTUnwrap(ENERouter.plan(request: "اضغطه أكثر",
                                                  attachmentExtension: "jpg",
                                                  session: followSession))
        XCTAssertNotNil(ToolRegistry.tool(follow.toolID))
    }

    func testENERouterToolIDsExist() {
        let requests = ["اضغط الصورة", "لخّص المحاضرة", "رقّم الصفحات", "ترجم النص",
                        "أزل الخلفية", "اصنع أسئلة اختبار", "ادمج المستندات",
                        "compress the video", "summarize it", "translate this"]
        for request in requests {
            for ext in ["pdf", "jpg", "mp4", "mp3", nil] as [String?] {
                if let plan = ENERouter.plan(request: request, attachmentExtension: ext,
                                             session: ENESession()),
                   plan.toolID != "eneDeleteAttachment" {
                    XCTAssertNotNil(ToolRegistry.tool(plan.toolID),
                                    "\(request) -> \(plan.toolID)")
                }
            }
        }
    }

    // MARK: ملفات مولدة

    func testImagePresetsExecute() async throws {
        let image = try makeImageFile()
        let ops = ["platformSize", "cropRatio", "filter", "look", "watermarkPos", "textPos",
                   "border", "rounded", "compressPreset", "convertPreset", "rotateAngle",
                   "scalePercent", "splitTiles", "thumbWidth"]
        for op in ops {
            let tool = try XCTUnwrap(ToolRegistry.all.first {
                $0.preset["kind"] == "imgPreset" && $0.preset["op"] == op
            }, op)
            let result = try await ToolEngine.run(tool: tool, inputs: [image],
                                                  params: ["text": "ENERGY"], text: "")
            XCTAssertFalse(result.files.isEmpty, op)
            for file in result.files {
                XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), op)
            }
        }
        let gridTool = try XCTUnwrap(ToolRegistry.all.first { $0.preset["op"] == "gridPreset" })
        let grid = try await ToolEngine.run(tool: gridTool, inputs: [image, image],
                                            params: [:], text: "")
        XCTAssertFalse(grid.files.isEmpty)
    }

    func testPDFPresetsExecute() async throws {
        let pdf = try makePDFFile()
        let ops = ["pageSize", "watermarkPos", "stamp", "stampFirst", "pageNumbersPreset",
                   "rotateScope", "extractPreset", "splitEvery", "cropMarginPreset",
                   "blankPreset", "toImagesPreset", "compressPreset", "headerTemplate"]
        for op in ops {
            let tool = try XCTUnwrap(ToolRegistry.all.first {
                $0.preset["kind"] == "pdfPreset" && $0.preset["op"] == op
            }, op)
            let result = try await ToolEngine.run(tool: tool, inputs: [pdf],
                                                  params: ["text": "خاص", "start": "1"], text: "")
            XCTAssertFalse(result.files.isEmpty, op)
        }
        let image = try makeImageFile()
        let fromImages = try XCTUnwrap(ToolRegistry.all.first { $0.preset["op"] == "fromImagesPreset" })
        let made = try await ToolEngine.run(tool: fromImages, inputs: [image], params: [:], text: "")
        XCTAssertFalse(made.files.isEmpty)
    }

    func testFilePresetsTemplatesRecipesExecute() async throws {
        let textURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("mega-\(UUID().uuidString).txt")
        try Data(arabicText.utf8).write(to: textURL)
        let hash = try XCTUnwrap(ToolRegistry.all.first { $0.preset["op"] == "fileHash" })
        let hashResult = try await ToolEngine.run(tool: hash, inputs: [textURL], params: [:], text: "")
        XCTAssertFalse((hashResult.text ?? "").isEmpty)
        let zip = try XCTUnwrap(ToolRegistry.all.first { $0.preset["op"] == "zipLevel" })
        let zipResult = try await ToolEngine.run(tool: zip, inputs: [textURL],
                                                 params: ["name": "أرشيف-اختبار"], text: "")
        XCTAssertFalse(zipResult.files.isEmpty)
        let convert = try XCTUnwrap(ToolRegistry.all.first {
            $0.preset["op"] == "textConvert" && $0.preset["from"] == "txt" && $0.preset["to"] == "pdf"
        })
        let converted = try await ToolEngine.run(tool: convert, inputs: [textURL], params: [:], text: "")
        XCTAssertFalse(converted.files.isEmpty)
        let template = try XCTUnwrap(ToolRegistry.all.first { $0.preset["kind"] == "template" })
        let templated = try await ToolEngine.run(tool: template, inputs: [], params: [:],
                                                 text: "الاسم\nالمادة")
        XCTAssertFalse(templated.files.isEmpty)
        let report = try XCTUnwrap(ToolRegistry.all.first { $0.preset["op"] == "libraryReport" })
        let reported = try await ToolEngine.run(tool: report, inputs: [], params: [:], text: "")
        XCTAssertFalse((reported.text ?? "").isEmpty)
        let recipe = try XCTUnwrap(ToolRegistry.all.first {
            $0.preset["kind"] == "recipe" && $0.preset["code"] == "imageClean"
        })
        let image = try makeImageFile()
        let cleaned = try await ToolEngine.run(tool: recipe, inputs: [image], params: [:], text: "")
        XCTAssertFalse(cleaned.files.isEmpty)
    }

    func testSettingsMigrationFromOldJSON() throws {
        let old = Data(#"{"themeName":"زمردي","appearance":"داكن"}"#.utf8)
        let settings = try JSONDecoder().decode(AppSettings.self, from: old)
        XCTAssertEqual(settings.appearance, "داكن")
        XCTAssertFalse(settings.onboardingDone)
        XCTAssertTrue(settings.pcAIURL.isEmpty)
        XCTAssertTrue(settings.language == "ar" || settings.language == "en")
    }
}
