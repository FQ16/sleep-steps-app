import Foundation
import UIKit
import Combine

struct AppSettings: Codable {
    var themeName: String = "أبيض متوهج"
    var customHex: String = "#FFFFFF"
    var appearance: String = "داكن"
    var advancedMode: Bool = true
    var biometricLock: Bool = false
    /// لغة الواجهة: ar أو en، والافتراضي يتبع لغة الجهاز أول مرة
    var language: String = Locale.preferredLanguages.first?.hasPrefix("ar") == true ? "ar" : "en"
    var onboardingDone: Bool = false

    enum CodingKeys: String, CodingKey {
        case themeName, customHex, appearance, advancedMode, biometricLock
        case language, onboardingDone
    }

    init() {}

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        themeName = try box.decodeIfPresent(String.self, forKey: .themeName) ?? "أبيض متوهج"
        customHex = try box.decodeIfPresent(String.self, forKey: .customHex) ?? "#FFFFFF"
        appearance = try box.decodeIfPresent(String.self, forKey: .appearance) ?? "داكن"
        advancedMode = try box.decodeIfPresent(Bool.self, forKey: .advancedMode) ?? true
        biometricLock = try box.decodeIfPresent(Bool.self, forKey: .biometricLock) ?? false
        language = try box.decodeIfPresent(String.self, forKey: .language)
            ?? (Locale.preferredLanguages.first?.hasPrefix("ar") == true ? "ar" : "en")
        onboardingDone = try box.decodeIfPresent(Bool.self, forKey: .onboardingDone) ?? false
    }
}

struct HistoryEntry: Codable, Identifiable {
    var id: String { "\(toolID)-\(date.timeIntervalSince1970)" }
    let toolID: String
    let toolTitle: String
    let date: Date
    let outputNames: [String]
}

struct Recipe: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var toolIDs: [String]
}

struct DownloadRecord: Codable, Identifiable {
    var id: String = UUID().uuidString
    var title: String
    var platform: String
    var fileName: String
    var date: Date
}

struct SignatureItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var fileName: String
}

private struct PersistedState: Codable {
    var settings = AppSettings()
    var favoriteTools: [String] = []
    var recentTools: [String] = []
    var favoriteFiles: [String] = []
    var history: [HistoryEntry] = []
    var recipes: [Recipe] = []
    var downloads: [DownloadRecord] = []
    var signatures: [SignatureItem] = []
}

@MainActor
final class Store: ObservableObject {
    @Published var settings = AppSettings() { didSet { Fmt.language = settings.language; persist() } }
    @Published var favoriteTools: [String] = []
    @Published var recentTools: [String] = []
    @Published var favoriteFiles: [String] = []
    @Published var history: [HistoryEntry] = []
    @Published var recipes: [Recipe] = []
    @Published var downloads: [DownloadRecord] = []
    @Published var signatures: [SignatureItem] = []
    @Published var libraryVersion = 0
    @Published var lastOutputs: [URL] = []
    @Published var pendingImport: URL? = nil
    @Published var pendingDownloadURL: String? = nil
    @Published var toast: String? = nil

    private var stateURL: URL { Files.support.appendingPathComponent("state.json") }
    var signaturesDir: URL { Files.support.appendingPathComponent("Signatures", isDirectory: true) }

    init() {
        Files.ensure(Files.library)
        Files.ensure(Files.trash)
        Files.ensure(Files.support)
        Files.ensure(signaturesDir)
        load()
        Fmt.language = settings.language
    }

    private var loading = false
    private func load() {
        loading = true
        defer { loading = false }
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        settings = state.settings
        favoriteTools = state.favoriteTools
        recentTools = state.recentTools
        favoriteFiles = state.favoriteFiles
        history = state.history
        recipes = state.recipes
        downloads = state.downloads
        signatures = state.signatures
    }

    private var persisting = false
    func persist() {
        if persisting || loading { return }
        persisting = true
        defer { persisting = false }
        let state = PersistedState(settings: settings, favoriteTools: favoriteTools,
                                   recentTools: recentTools, favoriteFiles: favoriteFiles,
                                   history: history, recipes: recipes, downloads: downloads,
                                   signatures: signatures)
        if let data = try? JSONEncoder().encode(state) {
            try? Files.write(data, to: stateURL)
        }
    }

    func refreshLibrary() { libraryVersion += 1 }

    func showToast(_ message: String) {
        toast = message
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            if toast == message { toast = nil }
        }
    }

    // MARK: أدوات

    func toggleFavoriteTool(_ id: String) {
        if favoriteTools.contains(id) { favoriteTools.removeAll { $0 == id } }
        else { favoriteTools.append(id) }
        persist()
    }

    func recordUse(tool: ToolDef, outputs: [URL]) {
        recentTools.removeAll { $0 == tool.id }
        recentTools.insert(tool.id, at: 0)
        recentTools = Array(recentTools.prefix(12))
        history.insert(HistoryEntry(toolID: tool.id, toolTitle: tool.title, date: Date(),
                                    outputNames: outputs.map { $0.lastPathComponent }), at: 0)
        history = Array(history.prefix(80))
        if !outputs.isEmpty { lastOutputs = outputs }
        persist()
        refreshLibrary()
    }

    /// تراجع عن آخر عملية: نقل نواتجها إلى السلة
    func undoLast() -> String {
        let existing = lastOutputs.filter { FileManager.default.fileExists(atPath: $0.path) }
        if existing.isEmpty { return L.pick(settings.language, "لا توجد عملية أخيرة للتراجع عنها", "There is no recent operation to undo.") }
        var moved = 0
        for url in existing {
            let dest = Files.uniqueURL(in: Files.trash, name: url.lastPathComponent)
            if (try? FileManager.default.moveItem(at: url, to: dest)) != nil { moved += 1 }
        }
        lastOutputs = []
        refreshLibrary()
        return L.pick(settings.language, "تراجعنا: نقلنا \(moved) ملف ناتج إلى السلة، ويمكنك استعادتها منها.", "Undone. We moved \(moved) output files to the trash, and you can restore them from there.")
    }

    // MARK: ملفات

    func isFavoriteFile(_ url: URL) -> Bool { favoriteFiles.contains(url.lastPathComponent) }

    func toggleFavoriteFile(_ url: URL) {
        let name = url.lastPathComponent
        if favoriteFiles.contains(name) { favoriteFiles.removeAll { $0 == name } }
        else { favoriteFiles.append(name) }
        persist()
    }

    func moveToTrash(_ url: URL) {
        let dest = Files.uniqueURL(in: Files.trash, name: url.lastPathComponent)
        try? FileManager.default.moveItem(at: url, to: dest)
        refreshLibrary()
        showToast(L.pick(settings.language, "نقلنا الملف إلى السلة", "We moved the file to the trash."))
    }

    func restoreFromTrash(_ url: URL) {
        let dest = Files.uniqueURL(in: Files.library, name: url.lastPathComponent)
        try? FileManager.default.moveItem(at: url, to: dest)
        refreshLibrary()
        showToast(L.pick(settings.language, "استعدنا الملف إلى المكتبة", "We restored the file to the library."))
    }

    func deleteForever(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        refreshLibrary()
        showToast(L.pick(settings.language, "حذفنا الملف نهائيًا", "We deleted the file for good."))
    }

    // MARK: توقيعات

    func saveSignature(image: UIImage, name: String) {
        guard let data = image.pngData() else { return }
        let fileName = "signature-\(UUID().uuidString).png"
        try? Files.write(data, to: signaturesDir.appendingPathComponent(fileName))
        signatures.append(SignatureItem(name: name.isEmpty ? L.pick(settings.language, "توقيع \(signatures.count + 1)", "Signature \(signatures.count + 1)") : name,
                                        fileName: fileName))
        persist()
    }

    func signatureImage(_ item: SignatureItem) -> UIImage? {
        UIImage(contentsOfFile: signaturesDir.appendingPathComponent(item.fileName).path)
    }

    func deleteSignature(_ item: SignatureItem) {
        try? FileManager.default.removeItem(at: signaturesDir.appendingPathComponent(item.fileName))
        signatures.removeAll { $0.id == item.id }
        persist()
    }

    // MARK: وصفات وتحميلات

    func addRecipe(name: String, toolIDs: [String]) {
        recipes.append(Recipe(name: name, toolIDs: toolIDs))
        persist()
    }

    func deleteRecipe(_ recipe: Recipe) {
        recipes.removeAll { $0.id == recipe.id }
        persist()
    }

    func addDownload(title: String, platform: String, file: URL) {
        downloads.insert(DownloadRecord(title: title, platform: platform,
                                        fileName: file.lastPathComponent, date: Date()), at: 0)
        persist()
        refreshLibrary()
    }

    func deleteDownloadRecord(_ record: DownloadRecord) {
        downloads.removeAll { $0.id == record.id }
        persist()
    }

    // MARK: نسخ احتياطي محلي

    func exportBackup() throws -> URL {
        var signatureData: [String: String] = [:]
        for item in signatures {
            let url = signaturesDir.appendingPathComponent(item.fileName)
            if let data = try? Data(contentsOf: url) {
                signatureData[item.name] = data.base64EncodedString()
            }
        }
        let payload: [String: Any] = [
            "app": "ENERGY",
            "version": 1,
            "settings": [
                "themeName": settings.themeName,
                "customHex": settings.customHex,
                "appearance": settings.appearance,
                "advancedMode": settings.advancedMode,
            ],
            "favoriteTools": favoriteTools,
            "favoriteFiles": favoriteFiles,
            "recipes": recipes.map { ["name": $0.name, "toolIDs": $0.toolIDs] },
            "signatures": signatureData,
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
        let dest = Files.outputURL(base: "نسخة-احتياطية", suffix: "إعدادات-وتوقيعات", ext: "json")
        try Files.write(data, to: dest)
        refreshLibrary()
        return dest
    }

    func importBackup(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              ["ENERGY", "ورشة الملفات"].contains(object["app"] as? String ?? "") else {
            throw FWError.msg(L.pick(settings.language, "هذا الملف ليس نسخة احتياطية من هذا التطبيق", "This file is not a backup from this app."))
        }
        if let saved = object["settings"] as? [String: Any] {
            var newSettings = settings
            newSettings.themeName = saved["themeName"] as? String ?? newSettings.themeName
            newSettings.customHex = saved["customHex"] as? String ?? newSettings.customHex
            newSettings.appearance = saved["appearance"] as? String ?? newSettings.appearance
            newSettings.advancedMode = saved["advancedMode"] as? Bool ?? newSettings.advancedMode
            settings = newSettings
        }
        favoriteTools = object["favoriteTools"] as? [String] ?? favoriteTools
        favoriteFiles = object["favoriteFiles"] as? [String] ?? favoriteFiles
        if let savedRecipes = object["recipes"] as? [[String: Any]] {
            recipes = savedRecipes.compactMap { item in
                guard let name = item["name"] as? String,
                      let ids = item["toolIDs"] as? [String] else { return nil }
                return Recipe(name: name, toolIDs: ids)
            }
        }
        var restoredSignatures = 0
        if let savedSignatures = object["signatures"] as? [String: String] {
            for (name, base64) in savedSignatures {
                if let imageData = Data(base64Encoded: base64), let image = UIImage(data: imageData) {
                    saveSignature(image: image, name: name)
                    restoredSignatures += 1
                }
            }
        }
        persist()
        return L.pick(settings.language, "استعدنا الإعدادات والمفضلة والوصفات و\(restoredSignatures) توقيع.", "We restored your settings, favorites, recipes, and \(restoredSignatures) signatures.")
    }
}
