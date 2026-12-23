import AVFoundation
import UIKit

/// Tiny synthesized blips + haptics. No audio files, no network.
final class Feedback {
    static let shared = Feedback()
    private var lastPlay: [String: TimeInterval] = [:]
    private let impact = UIImpactFeedbackGenerator(style: .medium)
    private let light = UIImpactFeedbackGenerator(style: .light)

    func play(_ event: GameEvent, soundOn: Bool, hapticsOn: Bool) {
        let now = Date().timeIntervalSince1970
        let key = "\(event)"
        let throttle: TimeInterval
        let soundID: SystemSoundID
        switch event {
        case .gateGood: throttle = 0.12; soundID = 1103
        case .gateBad: throttle = 0.15; soundID = 1073
        case .clash: throttle = 0.30; soundID = 1104
        case .baseHitRed: throttle = 0.20; soundID = 1105
        case .baseHitBlue: throttle = 0.20; soundID = 1073
        case .champion: throttle = 1.0; soundID = 1025
        case .win: throttle = 0; soundID = 1025
        case .lose: throttle = 0; soundID = 1073
        }
        if soundOn && now - (lastPlay[key] ?? 0) >= throttle {
            lastPlay[key] = now
            AudioServicesPlaySystemSound(soundID)
        }
        if hapticsOn {
            switch event {
            case .win, .lose, .champion: impact.impactOccurred()
            case .baseHitBlue, .gateBad: light.impactOccurred()
            default: break
            }
        }
    }
}
