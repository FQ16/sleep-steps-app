import Foundation
import SwiftUI
import AVFoundation
import UIKit

// MARK: - Persistent store (offline only, no accounts, no ads, no purchases)

struct ResumeSave: Codable {
    var level: Int
    var state: PlayState
    var timeLeft: Int
}

final class AppStore: ObservableObject {
    @Published var language: String { didSet { save() } } // "ar" or "en"
    @Published var soundOn: Bool { didSet { save() } }
    @Published var hapticsOn: Bool { didSet { save() } }
    @Published var coins: Int { didSet { save() } }
    @Published var unlockedLevel: Int { didSet { save() } }
    @Published var lastLevel: Int { didSet { save() } }
    @Published var stars: [Int: Int] { didSet { save() } }
    @Published var freezeStock: Int { didSet { save() } }
    @Published var rocketStock: Int { didSet { save() } }
    @Published var ufoStock: Int { didSet { save() } }
    @Published var seenTutorials: Set<Int> { didSet { save() } }

    private let defaults = UserDefaults.standard
    private var loading = true

    init() {
        language = defaults.string(forKey: "language") ?? "ar"
        soundOn = defaults.object(forKey: "soundOn") as? Bool ?? true
        hapticsOn = defaults.object(forKey: "hapticsOn") as? Bool ?? true
        coins = defaults.integer(forKey: "coins")
        unlockedLevel = max(1, defaults.integer(forKey: "unlockedLevel"))
        lastLevel = max(1, defaults.integer(forKey: "lastLevel"))
        freezeStock = max(3, defaults.integer(forKey: "freezeStock"))
        rocketStock = max(2, defaults.integer(forKey: "rocketStock"))
        ufoStock = max(1, defaults.integer(forKey: "ufoStock"))
        if let raw = defaults.dictionary(forKey: "stars") as? [String: Int] {
            var parsed: [Int: Int] = [:]
            for (k, v) in raw { if let n = Int(k) { parsed[n] = v } }
            stars = parsed
        } else {
            stars = [:]
        }
        seenTutorials = Set(defaults.array(forKey: "seenTutorials") as? [Int] ?? [])
        loading = false
    }

    private func save() {
        if loading { return }
        defaults.set(language, forKey: "language")
        defaults.set(soundOn, forKey: "soundOn")
        defaults.set(hapticsOn, forKey: "hapticsOn")
        defaults.set(coins, forKey: "coins")
        defaults.set(unlockedLevel, forKey: "unlockedLevel")
        defaults.set(lastLevel, forKey: "lastLevel")
        defaults.set(freezeStock, forKey: "freezeStock")
        defaults.set(rocketStock, forKey: "rocketStock")
        defaults.set(ufoStock, forKey: "ufoStock")
        var raw: [String: Int] = [:]
        for (k, v) in stars { raw[String(k)] = v }
        defaults.set(raw, forKey: "stars")
        defaults.set(Array(seenTutorials), forKey: "seenTutorials")
    }

    var isArabic: Bool { language == "ar" }
    func L(_ ar: String, _ en: String) -> String { isArabic ? ar : en }

    // Boosters are free: stock is refilled at every level start so play is
    // never gated by grinding or payment.
    func refillBoosters() {
        if freezeStock < 3 { freezeStock = 3 }
        if rocketStock < 2 { rocketStock = 2 }
        if ufoStock < 1 { ufoStock = 1 }
    }

    @discardableResult
    func awardWin(level: Int, earnedStars: Int) -> Int {
        let reward = 20 + earnedStars * 10
        coins += reward
        if earnedStars > (stars[level] ?? 0) { stars[level] = earnedStars }
        if level >= unlockedLevel && level < GameConstants.totalLevels {
            unlockedLevel = level + 1
        }
        switch level % 3 {
        case 0: freezeStock += 1
        case 1: rocketStock += 1
        default: ufoStock += 1
        }
        clearResume()
        return reward
    }

    func saveResume(_ resume: ResumeSave) {
        if let data = try? JSONEncoder().encode(resume) {
            defaults.set(data, forKey: "resumeSave")
        }
    }
    func loadResume() -> ResumeSave? {
        guard let data = defaults.data(forKey: "resumeSave") else { return nil }
        return try? JSONDecoder().decode(ResumeSave.self, from: data)
    }
    func clearResume() { defaults.removeObject(forKey: "resumeSave") }

    func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        if hapticsOn { UIImpactFeedbackGenerator(style: style).impactOccurred() }
    }
    func successHaptic() {
        if hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

// MARK: - Synthesized sound effects (no bundled audio files)

final class SoundPlayer {
    static let shared = SoundPlayer()
    private var players: [String: AVAudioPlayer] = [:]

    func play(_ name: String, enabled: Bool) {
        if !enabled { return }
        if players[name] == nil {
            players[name] = makePlayer(for: name)
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }

    private func makePlayer(for name: String) -> AVAudioPlayer? {
        let notes: [String: [Double]] = [
            "slide": [520],
            "exit": [660, 880, 1320],
            "win": [523, 659, 784, 1047],
            "lose": [392, 330, 262],
            "click": [740],
            "booster": [440, 660, 990],
            "hint": [880, 1175],
            "boom": [140, 90],
        ]
        let freqs = notes[name] ?? [660]
        let sampleRate = 22050.0
        let noteDuration = name == "boom" ? 0.35 : 0.11
        var samples: [Int16] = []
        for freq in freqs {
            let count = Int(sampleRate * noteDuration)
            for i in 0..<count {
                let t = Double(i) / sampleRate
                let envelope = 1.0 - Double(i) / Double(count)
                let value = sin(2 * Double.pi * freq * t) * envelope * 0.45
                samples.append(Int16(value * 32767))
            }
        }
        var data = Data()
        let byteCount = samples.count * 2
        func append32(_ v: UInt32) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 4)) }
        func append16(_ v: UInt16) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 2)) }
        data.append("RIFF".data(using: .ascii)!)
        append32(UInt32(36 + byteCount))
        data.append("WAVEfmt ".data(using: .ascii)!)
        append32(16); append16(1); append16(1)
        append32(UInt32(sampleRate)); append32(UInt32(sampleRate) * 2); append16(2); append16(16)
        data.append("data".data(using: .ascii)!)
        append32(UInt32(byteCount))
        for s in samples { append16(UInt16(bitPattern: s)) }
        let player = try? AVAudioPlayer(data: data)
        player?.prepareToPlay()
        return player
    }
}
