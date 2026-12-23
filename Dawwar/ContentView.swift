import SwiftUI

final class GameModel: ObservableObject {
    @Published var save: SaveData
    @Published var engine: GameEngine
    @Published var paused = false
    @Published var showUpgrades = false
    @Published var showSettings = false
    @Published var coinsEarned = 0.0
    private var awarded = false
    private let saveKey = "mobrush.save.v1"

    init() {
        let loaded = SaveData.decoded(from: UserDefaults.standard.data(forKey: saveKey))
        save = loaded
        engine = GameEngine(level: loaded.level, upgrades: loaded.upgrades)
    }

    var lang: String { save.language }

    private func persist() {
        if let data = save.encoded() {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    private func newEngine(level: Int) {
        engine = GameEngine(level: level, upgrades: save.upgrades)
        awarded = false
        coinsEarned = 0
        paused = false
    }

    func play() {
        if engine.status == .ready { engine.start() }
    }

    func frame() {
        guard engine.status == .playing, !paused, !showUpgrades, !showSettings else { return }
        engine.tick(dt: 1.0 / 60.0)
        for event in engine.events {
            Feedback.shared.play(event, soundOn: save.soundOn, hapticsOn: save.hapticsOn)
        }
        if engine.status == .won && !awarded {
            awarded = true
            coinsEarned = engine.spec.reward
            save.coins += coinsEarned
            save.wins += 1
            save.level = engine.spec.level + 1
            persist()
        } else if engine.status == .lost && !awarded {
            awarded = true
            coinsEarned = (engine.spec.reward * 0.35).rounded()
            save.coins += coinsEarned
            persist()
        }
    }

    func dragCannon(toXFraction x: Double) {
        engine.setCannon(x: x)
        if engine.status == .ready { engine.start() }
    }

    func nextLevel() { newEngine(level: save.level) }
    func retry() { newEngine(level: engine.spec.level) }
    func restart() { newEngine(level: engine.spec.level) }

    func buy(_ kind: UpgradeKind) {
        let cost = save.upgrades.cost(of: kind)
        guard save.coins >= cost else { return }
        save.coins -= cost
        save.upgrades.increment(kind)
        persist()
        if engine.status == .ready {
            newEngine(level: engine.spec.level)
        }
    }

    func setLanguage(_ value: String) { save.language = value; persist() }
    func setSound(_ value: Bool) { save.soundOn = value; persist() }
    func setHaptics(_ value: Bool) { save.hapticsOn = value; persist() }

    func resetProgress() {
        let language = save.language
        save = SaveData()
        save.language = language
        persist()
        newEngine(level: 1)
    }
}

struct ContentView: View {
    @StateObject private var model = GameModel()
    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ArenaView(engine: model.engine)
                VStack {
                    HUDView(lang: model.lang,
                            level: model.engine.spec.level,
                            isBoss: model.engine.spec.isBoss,
                            coins: model.save.coins,
                            onPause: { if model.engine.status == .playing { model.paused = true } },
                            onUpgrades: { model.showUpgrades = true },
                            onSettings: { model.showSettings = true })
                    Spacer()
                }
                overlay
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        model.dragCannon(toXFraction: value.location.x / max(1, geo.size.width))
                    }
            )
        }
        .environment(\.layoutDirection, model.lang == "ar" ? .rightToLeft : .leftToRight)
        .onReceive(timer) { _ in model.frame() }
        .sheet(isPresented: $model.showUpgrades) {
            UpgradesView(lang: model.lang, coins: model.save.coins,
                         upgrades: model.save.upgrades,
                         onBuy: { model.buy($0) },
                         onClose: { model.showUpgrades = false })
                .environment(\.layoutDirection, model.lang == "ar" ? .rightToLeft : .leftToRight)
        }
        .sheet(isPresented: $model.showSettings) {
            SettingsView(lang: model.lang, soundOn: model.save.soundOn,
                         hapticsOn: model.save.hapticsOn, wins: model.save.wins,
                         onLanguage: { model.setLanguage($0) },
                         onSound: { model.setSound($0) },
                         onHaptics: { model.setHaptics($0) },
                         onReset: { model.resetProgress() },
                         onClose: { model.showSettings = false })
                .environment(\.layoutDirection, model.lang == "ar" ? .rightToLeft : .leftToRight)
        }
        .statusBarHidden(false)
    }

    @ViewBuilder
    private var overlay: some View {
        if model.paused && model.engine.status == .playing {
            Color.black.opacity(0.45).ignoresSafeArea()
            PauseOverlay(lang: model.lang,
                         onResume: { model.paused = false },
                         onRestart: { model.restart() },
                         onUpgrades: { model.showUpgrades = true })
        } else if model.engine.status == .ready {
            Color.black.opacity(0.30).ignoresSafeArea()
            StartOverlay(lang: model.lang, level: model.engine.spec.level,
                         onPlay: { model.play() })
        } else if model.engine.status == .won || model.engine.status == .lost {
            Color.black.opacity(0.40).ignoresSafeArea()
            EndOverlay(lang: model.lang, won: model.engine.status == .won,
                       coinsEarned: model.coinsEarned,
                       onPrimary: {
                           if model.engine.status == .won { model.nextLevel() }
                           else { model.retry() }
                       },
                       onUpgrades: { model.showUpgrades = true })
        }
    }
}
