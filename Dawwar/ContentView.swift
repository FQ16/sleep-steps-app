import SwiftUI

// MARK: - Palette (own artwork style inspired by the reference screenshot)

struct BlockPalette {
    var light: Color
    var main: Color
    var dark: Color
}

let palettes: [BlockPalette] = [
    BlockPalette(light: Color(red: 1.0, green: 0.72, blue: 0.35), main: Color(red: 0.98, green: 0.52, blue: 0.10), dark: Color(red: 0.78, green: 0.34, blue: 0.02)), // orange
    BlockPalette(light: Color(red: 0.78, green: 0.55, blue: 1.0), main: Color(red: 0.58, green: 0.30, blue: 0.95), dark: Color(red: 0.40, green: 0.16, blue: 0.75)), // purple
    BlockPalette(light: Color(red: 0.40, green: 0.72, blue: 1.0), main: Color(red: 0.10, green: 0.48, blue: 0.98), dark: Color(red: 0.03, green: 0.30, blue: 0.78)), // blue
    BlockPalette(light: Color(red: 0.45, green: 0.95, blue: 0.65), main: Color(red: 0.08, green: 0.78, blue: 0.45), dark: Color(red: 0.02, green: 0.55, blue: 0.30)), // green
    BlockPalette(light: Color(red: 1.0, green: 0.90, blue: 0.45), main: Color(red: 0.99, green: 0.78, blue: 0.08), dark: Color(red: 0.82, green: 0.58, blue: 0.02)), // yellow
    BlockPalette(light: Color(red: 1.0, green: 0.55, blue: 0.45), main: Color(red: 0.95, green: 0.22, blue: 0.16), dark: Color(red: 0.72, green: 0.08, blue: 0.08)), // red
    BlockPalette(light: Color(red: 0.55, green: 0.95, blue: 1.0), main: Color(red: 0.10, green: 0.80, blue: 0.92), dark: Color(red: 0.02, green: 0.55, blue: 0.70)), // cyan
    BlockPalette(light: Color(red: 1.0, green: 0.65, blue: 0.90), main: Color(red: 0.96, green: 0.35, blue: 0.72), dark: Color(red: 0.75, green: 0.16, blue: 0.52)), // pink
]

func palette(_ color: Int) -> BlockPalette {
    palettes[((color % palettes.count) + palettes.count) % palettes.count]
}

struct GameBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.13, green: 0.10, blue: 0.34),
                                    Color(red: 0.07, green: 0.05, blue: 0.22),
                                    Color(red: 0.04, green: 0.03, blue: 0.14)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                var rng = SplitMix64(state: 12345)
                for _ in 0..<45 {
                    let x = rng.double() * size.width
                    let y = rng.double() * size.height
                    let r = 1.0 + rng.double() * 2.0
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                                 with: .color(.white.opacity(0.10 + rng.double() * 0.18)))
                }
            }
        }
        .ignoresSafeArea()
    }
}

struct CoinPill: View {
    var coins: Int
    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().fill(LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom))
                    .frame(width: 26, height: 26)
                Image(systemName: "star.fill").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
            }
            Text("\(coins)").font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundColor(.white)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(Color.black.opacity(0.35)))
        .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
    }
}

struct RedSquareButton: View {
    var icon: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(colors: [Color(red: 1, green: 0.42, blue: 0.30),
                                                  Color(red: 0.85, green: 0.12, blue: 0.10)],
                                         startPoint: .top, endPoint: .bottom)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.25), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Root

enum Screen {
    case home, levels, settings, howTo, game
}

struct ContentView: View {
    @StateObject private var store = AppStore()
    @State private var screen: Screen = .home
    @State private var currentLevel: Int = 1
    @State private var gameToken: Int = 0

    var body: some View {
        ZStack {
            GameBackground()
            switch screen {
            case .home:
                HomeView(store: store,
                         onPlay: { start(level: store.lastLevel) },
                         onLevels: { screen = .levels },
                         onSettings: { screen = .settings },
                         onHowTo: { screen = .howTo })
            case .levels:
                LevelSelectView(store: store,
                                onPick: { start(level: $0) },
                                onBack: { screen = .home })
            case .settings:
                SettingsView(store: store, onBack: { screen = .home })
            case .howTo:
                HowToView(store: store, onBack: { screen = .home })
            case .game:
                GameView(store: store, levelNumber: currentLevel,
                         onHome: { screen = .home },
                         onNext: { start(level: min(GameConstants.totalLevels, currentLevel + 1)) },
                         onReplay: { gameToken += 1 })
                    .id("\(currentLevel)-\(gameToken)")
            }
        }
        .environment(\.layoutDirection, store.isArabic ? .rightToLeft : .leftToRight)
        .onAppear { currentLevel = store.lastLevel }
    }

    private func start(level: Int) {
        currentLevel = level
        store.lastLevel = level
        store.refillBoosters()
        gameToken += 1
        screen = .game
    }
}

// MARK: - Home

struct HomeView: View {
    @ObservedObject var store: AppStore
    var onPlay: () -> Void
    var onLevels: () -> Void
    var onSettings: () -> Void
    var onHowTo: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                CoinPill(coins: store.coins)
                Spacer()
                HStack(spacing: 5) {
                    Image(systemName: "star.fill").foregroundColor(.yellow)
                    Text("\(store.stars.values.reduce(0, +))")
                        .font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundColor(.white)
                }
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(Capsule().fill(Color.black.opacity(0.35)))
            }
            Spacer()
            DecorativeBlocks()
            Text(store.L("طلّع المكعبات", "Cube Out"))
                .font(.system(size: 46, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.4), radius: 6, y: 4)
            Text(store.L("اسحب كل مكعب لباب لونه وطلّعه قبل ما يخلص الوقت",
                         "Slide every block out through the door of its color"))
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            PlayNowButton(title: store.L("العب على طول", "Play now"),
                          subtitle: store.L("مرحلة \(store.lastLevel)", "Level \(store.lastLevel)"),
                          action: onPlay)
            .padding(.horizontal, 34)
            HStack(spacing: 12) {
                HomeMenuButton(icon: "square.grid.3x3.fill", title: store.L("المراحل", "Levels"), action: onLevels)
                HomeMenuButton(icon: "questionmark.circle.fill", title: store.L("كيف تلعب", "How to play"), action: onHowTo)
                HomeMenuButton(icon: "gearshape.fill", title: store.L("الإعدادات", "Settings"), action: onSettings)
            }
            .padding(.horizontal, 34)
            Text(store.L("بدون إعلانات • بدون شراء • تلميح مجاني • كل مرحلة أصعب",
                         "No ads • No purchases • Free hints • Harder every level"))
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white.opacity(0.65))
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

}

struct PlayNowButton: View {
    var title: String
    var subtitle: String
    var action: () -> Void

    var body: some View {
        let gradient = LinearGradient(colors: [Color(red: 0.35, green: 0.90, blue: 0.35),
                                               Color(red: 0.08, green: 0.68, blue: 0.22)],
                                      startPoint: .top, endPoint: .bottom)
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "play.fill").font(.system(size: 24, weight: .black))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.system(size: 26, weight: .black, design: .rounded))
                    Text(subtitle)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .opacity(0.85)
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: 22).fill(gradient))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.35), lineWidth: 2))
            .shadow(color: .black.opacity(0.4), radius: 8, y: 5)
        }
        .buttonStyle(.plain)
    }
}

struct HomeMenuButton: View {
    var icon: String
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold))
                Text(title).font(.system(size: 14, weight: .heavy, design: .rounded))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.13)))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.18), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct DecorativeBlocks: View {
    var body: some View {
        HStack(spacing: 10) {
            miniBlock(color: 0, shape: GameConstants.shapes[6])
            miniBlock(color: 1, shape: GameConstants.shapes[7])
            miniBlock(color: 3, shape: GameConstants.shapes[4])
            VStack(spacing: 2) {
                Image(systemName: "arrow.left").font(.system(size: 22, weight: .black)).foregroundColor(.yellow)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
    private func miniBlock(color: Int, shape: [Cell]) -> some View {
        BlockShapeView(shape: shape, color: color, cell: 26)
    }
}

// MARK: - Level select

struct LevelSelectView: View {
    @ObservedObject var store: AppStore
    var onPick: (Int) -> Void
    var onBack: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                RedSquareButton(icon: store.isArabic ? "chevron.right" : "chevron.left", action: onBack)
                Spacer()
                Text(store.L("المراحل", "Levels"))
                    .font(.system(size: 28, weight: .black, design: .rounded)).foregroundColor(.white)
                Spacer()
                CoinPill(coins: store.coins)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(1...GameConstants.totalLevels, id: \.self) { n in
                        LevelCellView(number: n,
                                      unlocked: n <= store.unlockedLevel,
                                      stars: store.stars[n] ?? 0,
                                      label: GameConstants.params(for: n).label) {
                            if n <= store.unlockedLevel { onPick(n) }
                        }
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

}

struct LevelCellView: View {
    var number: Int
    var unlocked: Bool
    var stars: Int
    var label: LevelLabel
    var action: () -> Void

    private var borderColor: Color {
        if label == .superHard { return Color.red }
        if label == .hard { return Color.orange }
        return Color.white.opacity(0.14)
    }

    private var borderWidth: CGFloat {
        label == .normal ? 1 : 2.5
    }

    private var fillColor: Color {
        unlocked ? Color.white.opacity(0.16) : Color.black.opacity(0.30)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                if unlocked {
                    Text("\(number)").font(.system(size: 19, weight: .black, design: .rounded))
                    HStack(spacing: 1) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < stars ? "star.fill" : "star")
                                .font(.system(size: 9))
                                .foregroundColor(i < stars ? .yellow : .white.opacity(0.35))
                        }
                    }
                } else {
                    Image(systemName: "lock.fill").font(.system(size: 17, weight: .bold))
                    Text("\(number)").font(.system(size: 12, weight: .bold, design: .rounded)).opacity(0.7)
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 15).fill(fillColor))
            .overlay(RoundedRectangle(cornerRadius: 15)
                .stroke(borderColor, lineWidth: borderWidth))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @ObservedObject var store: AppStore
    var onBack: () -> Void
    @State private var confirmReset = false

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                RedSquareButton(icon: store.isArabic ? "chevron.right" : "chevron.left", action: onBack)
                Spacer()
                Text(store.L("الإعدادات", "Settings"))
                    .font(.system(size: 28, weight: .black, design: .rounded)).foregroundColor(.white)
                Spacer()
                Color.clear.frame(width: 48, height: 48)
            }
            VStack(spacing: 0) {
                HStack {
                    Label(store.L("اللغة", "Language"), systemImage: "globe")
                    Spacer()
                    Picker("", selection: $store.language) {
                        Text("العربية").tag("ar")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }
                .padding(16)
                Divider().background(Color.white.opacity(0.15))
                Toggle(isOn: $store.soundOn) {
                    Label(store.L("الصوت", "Sound"), systemImage: "speaker.wave.2.fill")
                }
                .padding(16)
                Divider().background(Color.white.opacity(0.15))
                Toggle(isOn: $store.hapticsOn) {
                    Label(store.L("الاهتزاز", "Haptics"), systemImage: "iphone.radiowaves.left.and.right")
                }
                .padding(16)
            }
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.12)))
            .tint(.green)

            Button(role: .destructive) { confirmReset = true } label: {
                Label(store.L("تصفير التقدم", "Reset progress"), systemImage: "trash.fill")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color.red.opacity(0.25)))
            }
            .buttonStyle(.plain)
            .foregroundColor(.white)
            .confirmationDialog(store.L("متأكد؟ بينمسح تقدمك ونجومك", "Sure? Progress and stars will be erased"),
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button(store.L("صفّر كل شي", "Reset everything"), role: .destructive) {
                    store.unlockedLevel = 1
                    store.lastLevel = 1
                    store.stars = [:]
                    store.coins = 0
                    store.clearResume()
                }
                Button(store.L("إلغاء", "Cancel"), role: .cancel) {}
            }
            Spacer()
            Text(store.L("طلّع المكعبات • إصدار 2.0.0 • بدون إعلانات وبدون شراء",
                         "Cube Out • Version 2.0.0 • No ads, no purchases"))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }
}

// MARK: - How to play

struct HowToView: View {
    @ObservedObject var store: AppStore
    var onBack: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                RedSquareButton(icon: store.isArabic ? "chevron.right" : "chevron.left", action: onBack)
                Spacer()
                Text(store.L("كيف تلعب", "How to play"))
                    .font(.system(size: 28, weight: .black, design: .rounded)).foregroundColor(.white)
                Spacer()
                Color.clear.frame(width: 48, height: 48)
            }
            ScrollView {
                VStack(spacing: 10) {
                    HowToRowView(store: store, icon: "hand.draw.fill", color: .orange,
                        ar: "اسحب المكعب بأصبعك. يطلع بس من باب نفس لونه على طرف اللوحة، وطلّع الكل قبل ما يخلص الوقت.",
                        en: "Drag a block with your finger. It only exits through a door of its own color. Clear them all before time runs out.")
                    HowToRowView(store: store, icon: "lightbulb.fill", color: .yellow,
                        ar: "زر التلميح مجاني وغير محدود: يعلّم لك على المكعب الصح واتجاه حركته. وإذا صارت اللوحة مستحيلة يقول لك تراجع أو أعد.",
                        en: "The hint button is free and unlimited: it marks the right block and direction. If the board becomes impossible it tells you to undo or restart.")
                    HowToRowView(store: store, icon: "snowflake", color: .cyan,
                        ar: "أبواب الثلج: الرقم عليها يعني كم مكعب لازم يطلع قبل ما تذوب وتفتح.",
                        en: "Ice doors: the number is how many blocks must exit before the ice melts open.")
                    HowToRowView(store: store, icon: "moon.fill", color: .purple,
                        ar: "المنطقة المغطاة البنفسجية: تفتح بعد عدد معين من المكعبات وتطلع مكعبات مخفية.",
                        en: "The purple covered area opens after a set number of exits, revealing hidden blocks.")
                    HowToRowView(store: store, icon: "shippingbox.fill", color: .blue,
                        ar: "آلة المكعبات على الطرف: تنزّل مكعبات جديدة كل ما فضي مكانها. الرقم عليها هو الباقي.",
                        en: "The machine on the edge drops new blocks whenever its spot is free. Its number is what remains.")
                    HowToRowView(store: store, icon: "flame.fill", color: .red,
                        ar: "الديناميت: طلّعه قبل ما يوصل عدّاده صفر، وإلا ينفجر وتخسر المرحلة.",
                        en: "Dynamite: get it out before its counter reaches zero or it blows and you lose.")
                    HowToRowView(store: store, icon: "key.fill", color: .yellow,
                        ar: "المكعب المقفل بالسلسلة ما يتحرك إلا إذا طلّعت مكعب المفتاح أول.",
                        en: "A chained block cannot move until you exit the key block first.")
                    HowToRowView(store: store, icon: "arrow.right.circle.fill", color: .green,
                        ar: "بلاطة السهم: تقدر تدخلها بس باتجاه السهم.",
                        en: "Arrow tiles can only be entered in the arrow's direction.")
                    HowToRowView(store: store, icon: "sparkles", color: .pink,
                        ar: "المساعدات مجانية وتتجدد كل مرحلة: تجميد يوقف الوقت، صاروخ يشيل مكعب، وصحن طائر يشيل كل مكعبات لون واحد.",
                        en: "Boosters are free and refill every level: freeze stops time, rocket removes one block, UFO removes a whole color.")
                }
                .padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
    }

}

struct HowToRowView: View {
    @ObservedObject var store: AppStore
    var icon: String
    var color: Color
    var ar: String
    var en: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.12)))
            Text(store.L(ar, en))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.92))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 17).fill(Color.white.opacity(0.10)))
    }
}

// MARK: - Game screen

enum Phase { case playing, paused, won, lost }
enum TargetMode { case none, rocket, ufo }

struct Ghost: Identifiable {
    var id = UUID()
    var block: BlockSpec
    var fx: Double
    var fy: Double
    var dx: Double
    var dy: Double
    var progress: Double = 0
}

struct Particle: Identifiable {
    var id = UUID()
    var x: Double
    var y: Double
    var dx: Double
    var dy: Double
    var color: Int
    var progress: Double = 0
}

struct GameView: View {
    @ObservedObject var store: AppStore
    var levelNumber: Int
    var onHome: () -> Void
    var onNext: () -> Void
    var onReplay: () -> Void

    @State private var level: LevelSpec
    @State private var state: PlayState
    @State private var timeLeft: Int
    @State private var frozenSeconds: Int = 0
    @State private var phase: Phase = .playing
    @State private var loseByDynamite = false
    @State private var undoStack: [PlayState] = []
    @State private var dragId: Int? = nil
    @State private var dragStartOrigin: Cell = Cell(x: 0, y: 0)
    @State private var dragFloat: CGPoint = .zero
    @State private var dragSnapshot: PlayState? = nil
    @State private var ghosts: [Ghost] = []
    @State private var particles: [Particle] = []
    @State private var hint: HintMove? = nil
    @State private var hintLoading = false
    @State private var hintPulse = false
    @State private var banner: String? = nil
    @State private var showUnsolvable = false
    @State private var targetMode: TargetMode = .none
    @State private var ufoColor: Int? = nil
    @State private var tutorialDismissed = false
    @State private var earnedStars = 0
    @State private var coinReward = 0
    @State private var awarded = false
    @State private var quarterTicks = 0

    private let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    init(store: AppStore, levelNumber: Int, onHome: @escaping () -> Void,
         onNext: @escaping () -> Void, onReplay: @escaping () -> Void) {
        self.store = store
        self.levelNumber = levelNumber
        self.onHome = onHome
        self.onNext = onNext
        self.onReplay = onReplay
        let generated = LevelGenerator.generate(levelNumber)
        _level = State(initialValue: generated)
        if let resume = store.loadResume(), resume.level == levelNumber,
           !resume.state.isWon(level: generated), resume.timeLeft > 0 {
            _state = State(initialValue: resume.state)
            _timeLeft = State(initialValue: resume.timeLeft)
        } else {
            _state = State(initialValue: PlayState(level: generated))
            _timeLeft = State(initialValue: generated.timerSeconds)
        }
    }

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                topBar
                if let banner = banner {
                    bannerView(banner)
                }
                BoardView(level: level, state: state, dragId: dragId, dragFloat: dragFloat,
                          hint: hint, hintPulse: hintPulse, ghosts: ghosts, particles: particles,
                          targetMode: targetMode,
                          onTapBlock: tapBlock,
                          onDragChanged: dragChanged,
                          onDragEnded: dragEnded)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                boosterBar
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if let tutorial = tutorialText, !tutorialDismissed, phase == .playing {
                tutorialCard(tutorial)
            }
            if let color = ufoColor {
                ufoConfirmCard(color: color)
            }
            if phase == .paused { pauseOverlay }
            if phase == .won { winOverlay }
            if phase == .lost { loseOverlay }
        }
        .onReceive(timer) { _ in tick() }
        .onChange(of: hint) { _, newHint in
            if newHint != nil {
                hintPulse = false
                withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                    hintPulse = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.15)) { hintPulse = false }
            }
        }
    }

    // MARK: Top / bottom bars

    private var topBar: AnyView {
        AnyView(
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                CoinPill(coins: store.coins)
                RedSquareButton(icon: "arrow.uturn.backward") { undo() }
                    .opacity(undoStack.isEmpty ? 0.45 : 1)
            }
            Spacer()
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: frozenSeconds > 0 ? "snowflake" : "clock.fill")
                        .foregroundColor(frozenSeconds > 0 ? .cyan : .white.opacity(0.75))
                    Text(timeString)
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundColor(timeLeft <= 10 && frozenSeconds == 0 ? .red : .white)
                        .monospacedDigit()
                }
                .padding(.horizontal, 14).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.40)))
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .stroke(frozenSeconds > 0 ? Color.cyan : Color.white.opacity(0.15), lineWidth: 1.5))
                if level.label == .superHard {
                    Text("Super Hard").font(.system(size: 15, weight: .black, design: .rounded)).foregroundColor(.red)
                } else if level.label == .hard {
                    Text("Hard").font(.system(size: 15, weight: .black, design: .rounded)).foregroundColor(.orange)
                } else {
                    Text(store.L("باقي \(state.remaining(level: level)) مكعب", "\(state.remaining(level: level)) blocks left"))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                Text(store.L("مرحلة \(levelNumber)", "Level \(levelNumber)"))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.35)))
                RedSquareButton(icon: "pause.fill") {
                    if phase == .playing {
                        phase = .paused
                        saveResume()
                        SoundPlayer.shared.play("click", enabled: store.soundOn)
                    }
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        )
    }

    private var timeString: String {
        String(format: "%02d:%02d", timeLeft / 60, timeLeft % 60)
    }

    private var boosterBar: AnyView {
        AnyView(
        HStack(spacing: 14) {
            boosterButton(icon: AnyView(HintIcon(loading: hintLoading)),
                          badge: "∞", active: hint != nil) { requestHint() }
            boosterButton(icon: AnyView(FreezeGunIcon()),
                          badge: "\(store.freezeStock)", active: frozenSeconds > 0) { useFreeze() }
            boosterButton(icon: AnyView(RocketIcon()),
                          badge: "\(store.rocketStock)", active: targetMode == .rocket) {
                targetMode = targetMode == .rocket ? .none : .rocket
                banner = targetMode == .rocket ? store.L("اضغط المكعب اللي تبي الصاروخ يشيله", "Tap the block the rocket should remove") : nil
            }
            boosterButton(icon: AnyView(UFOIcon()),
                          badge: "\(store.ufoStock)", active: targetMode == .ufo) {
                targetMode = targetMode == .ufo ? .none : .ufo
                banner = targetMode == .ufo ? store.L("اضغط أي مكعب، والصحن يشيل كل لونه", "Tap a block and the UFO takes its whole color") : nil
            }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        )
    }

    private func boosterButton(icon: AnyView, badge: String, active: Bool,
                               action: @escaping () -> Void) -> AnyView {
        AnyView(
        Button(action: action) {
            ZStack(alignment: .bottomTrailing) {
                icon
                    .frame(width: 72, height: 68)
                    .background(RoundedRectangle(cornerRadius: 20)
                        .fill(LinearGradient(colors: [Color(red: 0.42, green: 0.92, blue: 0.35),
                                                      Color(red: 0.10, green: 0.72, blue: 0.20)],
                                             startPoint: .top, endPoint: .bottom)))
                    .overlay(RoundedRectangle(cornerRadius: 20)
                        .stroke(active ? Color.yellow : Color.white.opacity(0.35), lineWidth: active ? 3.5 : 1.5))
                Text(badge)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.red))
                    .offset(x: 6, y: 6)
            }
        }
        .buttonStyle(.plain)
        )
    }

    private func bannerView(_ text: String) -> AnyView {
        AnyView(
        HStack(spacing: 10) {
            Text(text)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            if showUnsolvable {
                Button(store.L("تراجع", "Undo")) { undo() }
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                Button(store.L("أعد", "Restart")) { restart() }
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
            }
            Button {
                banner = nil
                showUnsolvable = false
                targetMode = .none
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundColor(.white.opacity(0.8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 13).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 15).fill(Color.black.opacity(0.45)))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.yellow.opacity(0.5), lineWidth: 1.2))
        )
    }

    // MARK: Tutorial

    private var tutorialText: String? {
        if store.seenTutorials.contains(levelNumber) { return nil }
        switch levelNumber {
        case 1:
            return store.L("اسحب المكعب لباب نفس لونه على الطرف عشان يطلع. وزر التلميح مجاني دايمًا!",
                           "Drag each block to a door of its own color. Hints are always free!")
        case GameConstants.iceLevel:
            return store.L("جديد: أبواب الثلج ❄️ الرقم عليها يعني كم مكعب يطلع قبل ما تذوب وتفتح.",
                           "New: ice doors. The number is how many exits melt them open.")
        case GameConstants.panelLevel:
            return store.L("جديد: المنطقة المغطاة 🌙 تفتح بعد عدد من المكعبات وتكشف مكعبات مخفية.",
                           "New: the covered area opens after some exits and reveals hidden blocks.")
        case GameConstants.generatorLevel:
            return store.L("جديد: آلة المكعبات تنزّل مكعبات جديدة كل ما فضي مكانها.",
                           "New: the machine drops new blocks whenever its spot is free.")
        case GameConstants.dynamiteLevel:
            return store.L("جديد: الديناميت 🧨 طلّعه قبل ما يوصل عدّاده صفر!",
                           "New: dynamite! Get it out before its counter hits zero.")
        case GameConstants.lockLevel:
            return store.L("جديد: المكعب المقفل 🔒 ما يتحرك إلا بعد ما تطلّع مكعب المفتاح 🔑",
                           "New: the chained block only moves after the key block exits.")
        case GameConstants.oneWayLevel:
            return store.L("جديد: بلاطة السهم ➡️ تدخلها بس باتجاه السهم.",
                           "New: arrow tiles can only be entered in the arrow direction.")
        default:
            return nil
        }
    }

    private func tutorialCard(_ text: String) -> AnyView {
        AnyView(
        VStack {
            Spacer()
            VStack(spacing: 12) {
                Text(text)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                Button {
                    store.seenTutorials.insert(levelNumber)
                    tutorialDismissed = true
                } label: {
                    Text(store.L("فهمت، يلا نلعب", "Got it, let's play"))
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 26).padding(.vertical, 11)
                        .background(Capsule().fill(Color.green))
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color(red: 0.13, green: 0.10, blue: 0.34).opacity(0.96)))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.25), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
            .padding(.horizontal, 26)
            Spacer().frame(height: 110)
        }
        )
    }

    // MARK: Overlays

    private func overlayCard<Content: View>(@ViewBuilder content: () -> Content) -> AnyView {
        AnyView(ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) { content() }
                .padding(24)
                .frame(maxWidth: 340)
                .background(RoundedRectangle(cornerRadius: 26)
                    .fill(LinearGradient(colors: [Color(red: 0.22, green: 0.17, blue: 0.48),
                                                  Color(red: 0.12, green: 0.09, blue: 0.32)],
                                         startPoint: .top, endPoint: .bottom)))
                .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.white.opacity(0.25), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.55), radius: 16, y: 8)
                .padding(.horizontal, 24)
        })
    }

    private func bigButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 19, weight: .black))
                Text(title).font(.system(size: 19, weight: .black, design: .rounded))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 18).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.3), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        )
    }

    private var pauseOverlay: AnyView {
        AnyView(
        overlayCard {
            Text(store.L("إيقاف مؤقت", "Paused"))
                .font(.system(size: 30, weight: .black, design: .rounded)).foregroundColor(.white)
            bigButton(store.L("كمّل اللعب", "Resume"), icon: "play.fill", color: .green) { phase = .playing }
            bigButton(store.L("أعد المرحلة", "Restart level"), icon: "arrow.counterclockwise", color: .orange) { restart() }
            HStack(spacing: 22) {
                Toggle(isOn: $store.soundOn) {
                    Image(systemName: "speaker.wave.2.fill").foregroundColor(.white)
                }.labelsHidden().tint(.green)
                Toggle(isOn: $store.hapticsOn) {
                    Image(systemName: "iphone.radiowaves.left.and.right").foregroundColor(.white)
                }.labelsHidden().tint(.green)
            }
            bigButton(store.L("الرئيسية", "Home"), icon: "house.fill", color: Color.white.opacity(0.22)) {
                saveResume()
                onHome()
            }
        }
        )
    }

    private var winOverlay: AnyView {
        AnyView(
        overlayCard {
            Text(store.L("أحسنت يا بطل! 🎉", "Well done! 🎉"))
                .font(.system(size: 30, weight: .black, design: .rounded)).foregroundColor(.white)
                .multilineTextAlignment(.center)
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "star.fill")
                        .font(.system(size: i == 1 ? 52 : 40, weight: .black))
                        .foregroundColor(i < earnedStars ? .yellow : .white.opacity(0.25))
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "star.circle.fill").foregroundColor(.yellow)
                Text(store.L("+\(coinReward) عملة • باقي \(timeString)", "+\(coinReward) coins • \(timeString) left"))
                    .font(.system(size: 16, weight: .bold, design: .rounded)).foregroundColor(.white.opacity(0.9))
            }
            if levelNumber < GameConstants.totalLevels {
                bigButton(store.L("المرحلة التالية", "Next level"), icon: "play.fill", color: .green) { onNext() }
            } else {
                Text(store.L("خلصت كل المراحل! 🏆", "You finished every level! 🏆"))
                    .font(.system(size: 18, weight: .black, design: .rounded)).foregroundColor(.yellow)
            }
            HStack(spacing: 12) {
                bigButton(store.L("أعدها", "Replay"), icon: "arrow.counterclockwise", color: .orange) { onReplay() }
                bigButton(store.L("الرئيسية", "Home"), icon: "house.fill", color: Color.white.opacity(0.22)) { onHome() }
            }
        }
        )
    }

    private var loseOverlay: AnyView {
        AnyView(
        overlayCard {
            Text(loseByDynamite ? "💥" : "⏰").font(.system(size: 54))
            Text(loseByDynamite
                 ? store.L("انفجر الديناميت!", "The dynamite blew up!")
                 : store.L("خلص الوقت!", "Time's up!"))
                .font(.system(size: 29, weight: .black, design: .rounded)).foregroundColor(.white)
            Text(store.L("باقي \(state.remaining(level: level)) مكعب بس. كمّل مجانًا بدون أي انتظار.",
                         "Only \(state.remaining(level: level)) blocks left. Continue free, no waiting."))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .multilineTextAlignment(.center)
            bigButton(store.L("كمّل +٣٠ ثانية مجانًا", "Continue +30s free"), icon: "clock.badge.checkmark.fill", color: .green) {
                continueFree()
            }
            HStack(spacing: 12) {
                bigButton(store.L("أعد المرحلة", "Restart"), icon: "arrow.counterclockwise", color: .orange) { restart() }
                bigButton(store.L("الرئيسية", "Home"), icon: "house.fill", color: Color.white.opacity(0.22)) { onHome() }
            }
        }
        )
    }

    private func ufoConfirmCard(color: Int) -> AnyView {
        let count = level.blocks.filter { $0.color == color && state.positions[$0.id] != nil }.count
        return overlayCard {
            Text("🛸").font(.system(size: 50))
            Text(store.L("الصحن يشيل \(count) مكعب من هذا اللون؟",
                         "UFO removes \(count) blocks of this color?"))
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            bigButton(store.L("إيه، شيلهم", "Yes, take them"), icon: "checkmark", color: .green) {
                useUFO(color: color)
            }
            bigButton(store.L("إلغاء", "Cancel"), icon: "xmark", color: Color.white.opacity(0.22)) {
                ufoColor = nil
                targetMode = .none
                banner = nil
            }
        }
    }

    // MARK: Game flow

    private func tick() {
        if phase != .playing { return }
        if state.isWon(level: level) { return }
        if tutorialText != nil && !tutorialDismissed { return }
        if ufoColor != nil { return }
        quarterTicks += 1
        if quarterTicks < 4 { return }
        quarterTicks = 0
        if frozenSeconds > 0 {
            frozenSeconds -= 1
            return
        }
        timeLeft -= 1
        if timeLeft == 10 {
            store.haptic(.medium)
        }
        if timeLeft <= 0 {
            timeLeft = 0
            phase = .lost
            loseByDynamite = false
            SoundPlayer.shared.play("lose", enabled: store.soundOn)
            store.haptic(.heavy)
        }
    }

    private func saveResume() {
        if phase == .won { return }
        store.saveResume(ResumeSave(level: levelNumber, state: state, timeLeft: max(1, timeLeft)))
    }

    private func restart() {
        state = PlayState(level: level)
        timeLeft = level.timerSeconds
        frozenSeconds = 0
        phase = .playing
        undoStack = []
        hint = nil
        banner = nil
        showUnsolvable = false
        targetMode = .none
        ufoColor = nil
        ghosts = []
        particles = []
        awarded = false
        store.refillBoosters()
        store.clearResume()
        SoundPlayer.shared.play("click", enabled: store.soundOn)
    }

    private func continueFree() {
        if loseByDynamite {
            // Clear the exploded dynamite so play can continue.
            for b in level.blocks where b.kind == .dynamite && state.positions[b.id] != nil {
                state.positions[b.id] = nil
                state.exited.insert(b.id)
            }
            if state.isWon(level: level) {
                handleWin()
                return
            }
        }
        timeLeft += 30
        phase = .playing
        SoundPlayer.shared.play("booster", enabled: store.soundOn)
    }

    private func undo() {
        guard phase == .playing || phase == .paused, let previous = undoStack.popLast() else { return }
        state = previous
        hint = nil
        banner = nil
        showUnsolvable = false
        phase = .playing
        SoundPlayer.shared.play("click", enabled: store.soundOn)
        store.haptic(.light)
    }

    private func pushUndo() {
        undoStack.append(state)
        if undoStack.count > 60 { undoStack.removeFirst() }
    }

    private func handleWin() {
        if awarded { return }
        awarded = true
        let ratio = Double(timeLeft) / Double(max(1, level.timerSeconds))
        earnedStars = ratio >= 0.5 ? 3 : (ratio >= 0.25 ? 2 : 1)
        coinReward = store.awardWin(level: levelNumber, earnedStars: earnedStars)
        phase = .won
        SoundPlayer.shared.play("win", enabled: store.soundOn)
        store.successHaptic()
    }

    private func afterRemoval(events: ExitEvents) {
        hint = nil
        saveResume()
        if events.panelOpened {
            banner = store.L("انفتحت المنطقة المغطاة! 🌙", "The covered area opened! 🌙")
        }
        if events.spawnedId != nil {
            SoundPlayer.shared.play("click", enabled: store.soundOn)
        }
        if events.won {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { handleWin() }
        } else if events.exploded {
            loseByDynamite = true
            phase = .lost
            SoundPlayer.shared.play("boom", enabled: store.soundOn)
            store.haptic(.heavy)
        }
    }

    private func spawnParticles(at origin: Cell, block: BlockSpec) {
        let cx = Double(origin.x) + Double(block.width) / 2
        let cy = Double(origin.y) + Double(block.height) / 2
        var rng = SplitMix64(state: UInt64(block.id &* 977 &+ state.exits &* 131 &+ 7))
        for _ in 0..<8 {
            let angle = rng.double() * 2 * Double.pi
            let dist = 0.7 + rng.double() * 1.1
            particles.append(Particle(x: cx, y: cy, dx: cos(angle) * dist, dy: sin(angle) * dist, color: block.color))
        }
        let ids = particles.suffix(8).map { $0.id }
        withAnimation(.easeOut(duration: 0.55)) {
            for i in particles.indices where ids.contains(particles[i].id) {
                particles[i].progress = 1
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
            particles.removeAll { ids.contains($0.id) }
        }
    }

    private func addGhost(block: BlockSpec, origin: Cell, dx: Double, dy: Double) {
        addGhost(block: block, fx: Double(origin.x), fy: Double(origin.y), dx: dx, dy: dy)
    }

    private func addGhost(block: BlockSpec, fx: Double, fy: Double, dx: Double, dy: Double) {
        let ghost = Ghost(block: block, fx: fx, fy: fy, dx: dx, dy: dy)
        ghosts.append(ghost)
        withAnimation(.easeOut(duration: 0.32)) {
            if let i = ghosts.firstIndex(where: { $0.id == ghost.id }) {
                ghosts[i].progress = 1
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            ghosts.removeAll { $0.id == ghost.id }
        }
    }

    private func doExit(block: BlockSpec) {
        guard phase == .playing, let pos = state.positions[block.id],
              let door = Rules.exitDoor(block: block, at: pos, level: level, exits: state.exits) else { return }
        doExit(block: block, door: door, fx: Double(pos.x), fy: Double(pos.y))
    }

    private func doExit(block: BlockSpec, door: DoorSpec, fx: Double, fy: Double) {
        guard phase == .playing, let pos = state.positions[block.id] else { return }
        pushUndo()
        let d = HintSolver.direction(for: door.edge)
        addGhost(block: block, fx: fx, fy: fy, dx: Double(d.x) * 1.6, dy: Double(d.y) * 1.6)
        spawnParticles(at: pos, block: block)
        let events = state.removeBlock(id: block.id, level: level)
        SoundPlayer.shared.play("exit", enabled: store.soundOn)
        store.haptic(.medium)
        afterRemoval(events: events)
    }

    private func tapBlock(_ block: BlockSpec) {
        if phase != .playing { return }
        switch targetMode {
        case .rocket:
            useRocket(block: block)
        case .ufo:
            ufoColor = block.color
        case .none:
            if Rules.isMovable(block: block, level: level, state: state),
               let pos = state.positions[block.id] {
                if Rules.exitDoor(block: block, at: pos, level: level, exits: state.exits) != nil {
                    doExit(block: block)
                } else if let path = Rules.pathToExit(block: block, from: pos, level: level, state: state),
                          path.count <= 3, let exitOrigin = path.last {
                    // Tapped near its door: slide in and get sucked out.
                    let snapshot = state
                    state.positions[block.id] = exitOrigin
                    doExit(block: block)
                    if !undoStack.isEmpty { undoStack[undoStack.count - 1] = snapshot }
                } else {
                    store.haptic(.light)
                }
            } else {
                store.haptic(.light)
            }
        }
    }

    // MARK: Boosters (all free)

    private func useFreeze() {
        if phase != .playing { return }
        if store.freezeStock <= 0 {
            banner = store.L("خلص التجميد، يتجدد مجانًا المرحلة الجاية أو إذا أعدت المرحلة",
                             "Freeze is out; it refills free next level or on restart")
            return
        }
        store.freezeStock -= 1
        frozenSeconds += 15
        SoundPlayer.shared.play("booster", enabled: store.soundOn)
        store.haptic(.medium)
    }

    private func useRocket(block: BlockSpec) {
        if store.rocketStock <= 0 {
            banner = store.L("خلصت الصواريخ، تتجدد مجانًا المرحلة الجاية أو إذا أعدت المرحلة",
                             "Rockets are out; they refill free next level or on restart")
            targetMode = .none
            return
        }
        guard let pos = state.positions[block.id] else { return }
        store.rocketStock -= 1
        targetMode = .none
        banner = nil
        pushUndo()
        addGhost(block: block, origin: pos, dx: 0, dy: -1)
        spawnParticles(at: pos, block: block)
        let events = state.removeBlock(id: block.id, level: level)
        SoundPlayer.shared.play("booster", enabled: store.soundOn)
        store.haptic(.heavy)
        afterRemoval(events: events)
    }

    private func useUFO(color: Int) {
        ufoColor = nil
        targetMode = .none
        banner = nil
        if store.ufoStock <= 0 {
            banner = store.L("خلص الصحن الطائر، يتجدد مجانًا المرحلة الجاية أو إذا أعدت المرحلة",
                             "UFO is out; it refills free next level or on restart")
            return
        }
        let targets = level.blocks.filter { $0.color == color && state.positions[$0.id] != nil }
        if targets.isEmpty { return }
        store.ufoStock -= 1
        pushUndo()
        var lastEvents = ExitEvents()
        for block in targets {
            if let pos = state.positions[block.id] {
                addGhost(block: block, origin: pos, dx: 0, dy: -1.4)
                spawnParticles(at: pos, block: block)
                lastEvents = state.removeBlock(id: block.id, level: level)
            }
        }
        SoundPlayer.shared.play("booster", enabled: store.soundOn)
        store.haptic(.heavy)
        afterRemoval(events: lastEvents)
    }

    // MARK: Hint (free, unlimited)

    private func requestHint() {
        if phase != .playing || hintLoading { return }
        hintLoading = true
        banner = nil
        showUnsolvable = false
        let levelCopy = level
        let stateCopy = state
        DispatchQueue.global(qos: .userInitiated).async {
            let result = HintSolver.hint(level: levelCopy, state: stateCopy)
            DispatchQueue.main.async {
                hintLoading = false
                switch result {
                case .move(let move):
                    hint = move
                    SoundPlayer.shared.play("hint", enabled: store.soundOn)
                    store.haptic(.light)
                case .unsolvable:
                    hint = nil
                    banner = store.L("اللوحة صارت مستحيلة من هنا 😅 تراجع خطوة أو أعد المرحلة",
                                     "This board is impossible from here. Undo a step or restart")
                    showUnsolvable = true
                case .unknown:
                    banner = store.L("ما لقيت تلميح أكيد، جرّب تطلّع أي مكعب جاهز عند بابه أو تراجع",
                                     "No certain hint found; exit a ready block or undo")
                }
            }
        }
    }

    // MARK: Dragging

    private func dragChanged(block: BlockSpec, translationCells: CGSize) {
        if phase != .playing || targetMode != .none { return }
        if dragId != block.id {
            guard Rules.isMovable(block: block, level: level, state: state),
                  let pos = state.positions[block.id] else { return }
            dragId = block.id
            dragStartOrigin = pos
            dragFloat = CGPoint(x: Double(pos.x), y: Double(pos.y))
            dragSnapshot = state
        }
        guard state.positions[block.id] != nil else { return }
        let proposed = CGPoint(x: Double(dragStartOrigin.x) + Double(translationCells.width),
                               y: Double(dragStartOrigin.y) + Double(translationCells.height))
        dragFloat = clampedFloat(block: block, from: dragFloat, proposed: proposed)

        // Magnetic exit: brought near its matching door, the block is
        // sucked out immediately. Generous radius, no precise placement.
        if let door = Rules.magneticExitDoor(block: block,
                                             floatX: Double(dragFloat.x),
                                             floatY: Double(dragFloat.y),
                                             level: level, exits: state.exits) {
            let d = HintSolver.direction(for: door.edge)
            let outward = Double(translationCells.width) * Double(d.x)
                + Double(translationCells.height) * Double(d.y)
            let atDoor = state.positions[block.id].map {
                Rules.exitDoor(block: block, at: $0, level: level, exits: state.exits) != nil
            } ?? false
            if outward > 0.10 || atDoor {
                let fx = Double(dragFloat.x)
                let fy = Double(dragFloat.y)
                dragId = nil
                dragSnapshot = nil
                doExit(block: block, door: door, fx: fx, fy: fy)
                return
            }
        }

        // Live cell updates: the block's real position follows the drag,
        // so wherever it is released, it stays there. It never springs
        // back to where the drag started.
        if let pos = state.positions[block.id] {
            let target = Cell(x: Int(Double(dragFloat.x).rounded()),
                              y: Int(Double(dragFloat.y).rounded()))
            if target != pos {
                if target.x != pos.x {
                    _ = state.moveBlock(id: block.id, to: Cell(x: target.x, y: pos.y), level: level)
                }
                if let now = state.positions[block.id], target.y != now.y {
                    _ = state.moveBlock(id: block.id, to: Cell(x: now.x, y: target.y), level: level)
                }
            }
        }
    }

    private func dragEnded(block: BlockSpec) {
        if dragId != block.id { return }
        dragId = nil
        // Released near its door: sucked out even on a slow release.
        if let door = Rules.magneticExitDoor(block: block,
                                             floatX: Double(dragFloat.x),
                                             floatY: Double(dragFloat.y),
                                             level: level, exits: state.exits) {
            let fx = Double(dragFloat.x)
            let fy = Double(dragFloat.y)
            dragSnapshot = nil
            doExit(block: block, door: door, fx: fx, fy: fy)
            return
        }
        // Stays exactly where dropped (live position already updated).
        if let pos = state.positions[block.id], pos != dragStartOrigin {
            if let snapshot = dragSnapshot {
                undoStack.append(snapshot)
                if undoStack.count > 60 { undoStack.removeFirst() }
            }
            hint = nil
            saveResume()
            SoundPlayer.shared.play("slide", enabled: store.soundOn)
            store.haptic(.light)
        }
        dragSnapshot = nil
    }

    private func floatCollides(block: BlockSpec, atFloat origin: CGPoint) -> Bool {
        let eps = 0.03
        var obstacles: [Cell] = level.voidCells
        for panel in level.panels where state.exits < panel.counter {
            obstacles += panel.cells
        }
        for other in level.blocks where other.id != block.id {
            if let pos = state.positions[other.id] {
                obstacles += other.cells(at: pos)
            }
        }
        for c in block.shape {
            let bx = Double(origin.x) + Double(c.x)
            let by = Double(origin.y) + Double(c.y)
            for o in obstacles {
                if bx + 1 - eps > Double(o.x) && bx + eps < Double(o.x) + 1 &&
                    by + 1 - eps > Double(o.y) && by + eps < Double(o.y) + 1 {
                    return true
                }
            }
        }
        return false
    }

    private func clampedFloat(block: BlockSpec, from: CGPoint, proposed: CGPoint) -> CGPoint {
        var minX = 0.0, minY = 0.0
        var maxX = Double(level.width - block.width)
        var maxY = Double(level.height - block.height)
        // Allow overshoot only toward this block's own open doors, so
        // the magnetic pull can take it out; other edges stay walled.
        for door in level.doors where door.color == block.color && state.exits >= door.ice {
            switch door.edge {
            case .left: minX = -0.95
            case .right: maxX += 0.95
            case .top: minY = -0.95
            case .bottom: maxY += 0.95
            }
        }
        var cur = from
        // X axis, in small steps so we slide along walls instead of sticking.
        let targetX = min(max(proposed.x, minX), maxX)
        cur.x = stepAxis(block: block, cur: cur, target: targetX, isX: true)
        let targetY = min(max(proposed.y, minY), maxY)
        cur.y = stepAxis(block: block, cur: cur, target: targetY, isX: false)
        return cur
    }

    private func stepAxis(block: BlockSpec, cur: CGPoint, target: Double, isX: Bool) -> Double {
        var value = isX ? Double(cur.x) : Double(cur.y)
        let direction = target > value ? 1.0 : -1.0
        if abs(target - value) < 0.001 { return value }
        while abs(target - value) > 0.001 {
            let step = min(0.05, abs(target - value)) * direction
            let candidate = value + step
            var point = cur
            if isX { point.x = candidate } else { point.y = candidate }
            if floatCollides(block: block, atFloat: point) { break }
            // One-way tiles: validate when the rounded origin changes cell.
            let oldRounded = Cell(x: Int(Double(cur.x).rounded()), y: Int(Double(cur.y).rounded()))
            let newRounded = Cell(x: Int(Double(point.x).rounded()), y: Int(Double(point.y).rounded()))
            if newRounded != oldRounded {
                let dx = newRounded.x - oldRounded.x
                let dy = newRounded.y - oldRounded.y
                if abs(dx) + abs(dy) == 1 &&
                    !Rules.oneWayOK(block: block, from: oldRounded, dx: dx, dy: dy, level: level) {
                    break
                }
            }
            value = candidate
            if isX { /* cur updated by caller via return */ }
        }
        return value
    }
}


// MARK: - Drawn booster icons (original-style, no emoji)

struct HintIcon: View {
    var loading: Bool
    var body: some View {
        ZStack {
            if loading {
                ProgressView().tint(.white)
            } else {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 36, weight: .black))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.92, blue: 0.45),
                                                             Color(red: 1, green: 0.68, blue: 0.10)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .black.opacity(0.30), radius: 2, y: 2)
            }
        }
    }
}

struct FreezeGunIcon: View {
    var body: some View {
        ZStack {
            Canvas { context, size in
                let w = size.width, h = size.height
                // Tank on top
                context.fill(Path(roundedRect: CGRect(x: w * 0.38, y: h * 0.08, width: w * 0.42, height: h * 0.24),
                                  cornerRadius: h * 0.12),
                             with: .linearGradient(Gradient(colors: [Color(red: 0.55, green: 0.92, blue: 1),
                                                                    Color(red: 0.10, green: 0.62, blue: 0.95)]),
                                                   startPoint: CGPoint(x: w / 2, y: 0),
                                                   endPoint: CGPoint(x: w / 2, y: h * 0.35)))
                // Body
                context.fill(Path(roundedRect: CGRect(x: w * 0.30, y: h * 0.34, width: w * 0.46, height: h * 0.34),
                                  cornerRadius: h * 0.12),
                             with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.45, blue: 0.55),
                                                                    Color(red: 0.88, green: 0.16, blue: 0.30)]),
                                                   startPoint: CGPoint(x: w / 2, y: h * 0.3),
                                                   endPoint: CGPoint(x: w / 2, y: h * 0.7)))
                // Barrel
                var barrel = Path()
                barrel.move(to: CGPoint(x: w * 0.30, y: h * 0.40))
                barrel.addLine(to: CGPoint(x: w * 0.10, y: h * 0.46))
                barrel.addLine(to: CGPoint(x: w * 0.10, y: h * 0.62))
                barrel.addLine(to: CGPoint(x: w * 0.30, y: h * 0.64))
                barrel.closeSubpath()
                context.fill(barrel, with: .color(Color(red: 0.98, green: 0.62, blue: 0.10)))
                context.fill(Path(ellipseIn: CGRect(x: w * 0.04, y: h * 0.43, width: w * 0.13, height: h * 0.22)),
                             with: .color(Color(red: 0.72, green: 0.38, blue: 0.04)))
                // Grip
                context.fill(Path(roundedRect: CGRect(x: w * 0.52, y: h * 0.64, width: w * 0.18, height: h * 0.28),
                                  cornerRadius: h * 0.07),
                             with: .color(Color(red: 0.88, green: 0.16, blue: 0.30)))
                // Hose
                var hose = Path()
                hose.move(to: CGPoint(x: w * 0.78, y: h * 0.22))
                hose.addQuadCurve(to: CGPoint(x: w * 0.74, y: h * 0.52),
                                  control: CGPoint(x: w * 0.98, y: h * 0.38))
                context.stroke(hose, with: .color(Color(red: 0.25, green: 0.45, blue: 0.95)),
                               style: StrokeStyle(lineWidth: w * 0.09, lineCap: .round))
            }
            Image(systemName: "snowflake")
                .font(.system(size: 17, weight: .black))
                .foregroundColor(.white)
                .offset(x: -3, y: 2)
        }
        .frame(width: 54, height: 54)
    }
}

struct RocketIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.translateBy(x: w / 2, y: h / 2)
            context.rotate(by: .degrees(38))
            // Flame
            var flame = Path()
            flame.move(to: CGPoint(x: -w * 0.10, y: h * 0.34))
            flame.addQuadCurve(to: CGPoint(x: 0, y: h * 0.52), control: CGPoint(x: -w * 0.04, y: h * 0.44))
            flame.addQuadCurve(to: CGPoint(x: w * 0.10, y: h * 0.34), control: CGPoint(x: w * 0.04, y: h * 0.44))
            flame.closeSubpath()
            context.fill(flame, with: .linearGradient(Gradient(colors: [.yellow, .orange, .red]),
                                                      startPoint: CGPoint(x: 0, y: h * 0.3),
                                                      endPoint: CGPoint(x: 0, y: h * 0.52)))
            // Fins
            for side in [-1.0, 1.0] {
                var fin = Path()
                fin.move(to: CGPoint(x: side * w * 0.14, y: h * 0.08))
                fin.addQuadCurve(to: CGPoint(x: side * w * 0.34, y: h * 0.38),
                                 control: CGPoint(x: side * w * 0.30, y: h * 0.16))
                fin.addLine(to: CGPoint(x: side * w * 0.13, y: h * 0.36))
                fin.closeSubpath()
                context.fill(fin, with: .color(Color(red: 0.92, green: 0.20, blue: 0.18)))
            }
            // Body
            var body = Path()
            body.move(to: CGPoint(x: 0, y: -h * 0.48))
            body.addQuadCurve(to: CGPoint(x: w * 0.17, y: h * 0.10), control: CGPoint(x: w * 0.18, y: -h * 0.22))
            body.addLine(to: CGPoint(x: w * 0.15, y: h * 0.36))
            body.addLine(to: CGPoint(x: -w * 0.15, y: h * 0.36))
            body.addLine(to: CGPoint(x: -w * 0.17, y: h * 0.10))
            body.addQuadCurve(to: CGPoint(x: 0, y: -h * 0.48), control: CGPoint(x: -w * 0.18, y: -h * 0.22))
            context.fill(body, with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.85, blue: 0.35),
                                                                        Color(red: 0.98, green: 0.58, blue: 0.10)]),
                                                     startPoint: CGPoint(x: -w * 0.2, y: 0),
                                                     endPoint: CGPoint(x: w * 0.2, y: 0)))
            // Nose + window + stripe
            context.fill(Path(ellipseIn: CGRect(x: -w * 0.10, y: -h * 0.30, width: w * 0.20, height: h * 0.20)),
                         with: .color(Color(red: 0.92, green: 0.20, blue: 0.18)))
            context.fill(Path(ellipseIn: CGRect(x: -w * 0.095, y: -h * 0.10, width: w * 0.19, height: h * 0.19)),
                         with: .color(Color(red: 0.10, green: 0.45, blue: 0.95)))
            context.stroke(Path(ellipseIn: CGRect(x: -w * 0.095, y: -h * 0.10, width: w * 0.19, height: h * 0.19)),
                           with: .color(.white), lineWidth: 2.5)
            context.fill(Path(CGRect(x: -w * 0.15, y: h * 0.24, width: w * 0.30, height: h * 0.09)),
                         with: .color(Color(red: 0.10, green: 0.45, blue: 0.95)))
        }
        .frame(width: 54, height: 54)
    }
}

struct UFOIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            // Beam glow
            var beam = Path()
            beam.move(to: CGPoint(x: w * 0.36, y: h * 0.66))
            beam.addLine(to: CGPoint(x: w * 0.64, y: h * 0.66))
            beam.addLine(to: CGPoint(x: w * 0.78, y: h * 0.94))
            beam.addLine(to: CGPoint(x: w * 0.22, y: h * 0.94))
            beam.closeSubpath()
            context.fill(beam, with: .color(Color.cyan.opacity(0.28)))
            // Dome
            var dome = Path()
            dome.move(to: CGPoint(x: w * 0.28, y: h * 0.52))
            dome.addQuadCurve(to: CGPoint(x: w * 0.72, y: h * 0.52),
                              control: CGPoint(x: w * 0.50, y: h * 0.02))
            dome.closeSubpath()
            context.fill(dome, with: .linearGradient(Gradient(colors: [Color(red: 0.55, green: 0.92, blue: 1),
                                                                       Color(red: 0.08, green: 0.45, blue: 0.95)]),
                                                     startPoint: CGPoint(x: w * 0.35, y: h * 0.1),
                                                     endPoint: CGPoint(x: w * 0.65, y: h * 0.52)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.40, y: h * 0.20, width: w * 0.16, height: h * 0.10)),
                         with: .color(.white.opacity(0.75)))
            // Disc
            context.fill(Path(ellipseIn: CGRect(x: w * 0.06, y: h * 0.46, width: w * 0.88, height: h * 0.30)),
                         with: .linearGradient(Gradient(colors: [Color(red: 0.85, green: 0.45, blue: 0.98),
                                                                 Color(red: 0.55, green: 0.22, blue: 0.85)]),
                                               startPoint: CGPoint(x: w / 2, y: h * 0.46),
                                               endPoint: CGPoint(x: w / 2, y: h * 0.76)))
            context.stroke(Path(ellipseIn: CGRect(x: w * 0.06, y: h * 0.46, width: w * 0.88, height: h * 0.30)),
                           with: .color(Color(red: 1, green: 0.72, blue: 0.20)), lineWidth: 2.5)
            // Lights
            for fx in [0.24, 0.50, 0.76] {
                context.fill(Path(ellipseIn: CGRect(x: w * fx - 4, y: h * 0.60, width: 8, height: 8)),
                             with: .color(.yellow))
            }
        }
        .frame(width: 56, height: 54)
    }
}

// MARK: - Board rendering
//
// Every layer/cell below is its own View struct with explicit typed
// properties. This is deliberate: combining nine huge opaque layer
// expressions inside BoardView.body made the Swift compiler unable to
// type-check the expression in reasonable time (build run 57). Keeping
// each piece in a separate struct bounds every type-checking problem.

struct BlockShapeView: View {
    var shape: [Cell]
    var color: Int
    var cell: CGFloat
    var dimmed: Bool = false

    var body: some View {
        let w: Int = (shape.map { $0.x }.max() ?? 0) + 1
        let h: Int = (shape.map { $0.y }.max() ?? 0) + 1
        let pal: BlockPalette = palette(color)
        let cells: Set<Cell> = Set(shape)
        Canvas { context, size in
            let inset: CGFloat = 2
            // One connected union outline: each cell rect extends to the
            // shared edge where a neighbour cell exists, so the piece
            // reads as a single connected block, not separate squares.
            var union = Path()
            for c in shape {
                let left: CGFloat = CGFloat(c.x) * cell + (cells.contains(Cell(x: c.x - 1, y: c.y)) ? 0 : inset)
                let right: CGFloat = CGFloat(c.x + 1) * cell - (cells.contains(Cell(x: c.x + 1, y: c.y)) ? 0 : inset)
                let top: CGFloat = CGFloat(c.y) * cell + (cells.contains(Cell(x: c.x, y: c.y - 1)) ? 0 : inset)
                let bottom: CGFloat = CGFloat(c.y + 1) * cell - (cells.contains(Cell(x: c.x, y: c.y + 1)) ? 0 : inset)
                union.addRect(CGRect(x: left, y: top, width: right - left, height: bottom - top))
            }
            context.fill(union, with: .linearGradient(
                Gradient(colors: [pal.light, pal.main, pal.dark]),
                startPoint: CGPoint(x: size.width / 2, y: 0),
                endPoint: CGPoint(x: size.width / 2, y: size.height)))
            // Gloss over the top half, clipped to the piece.
            var glossContext = context
            glossContext.clip(to: union)
            glossContext.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.48)),
                              with: .linearGradient(
                                Gradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.0)]),
                                startPoint: CGPoint(x: size.width / 2, y: 0),
                                endPoint: CGPoint(x: size.width / 2, y: size.height * 0.48)))
            // 2x2 small studs per cell, lego-style like the original.
            let stud: CGFloat = cell * 0.27
            let off: CGFloat = cell * 0.225
            for c in shape {
                let cx: CGFloat = (CGFloat(c.x) + 0.5) * cell
                let cy: CGFloat = (CGFloat(c.y) + 0.5) * cell
                for dx in [-off, off] {
                    for dy in [-off, off] {
                        let rect = CGRect(x: cx + dx - stud / 2, y: cy + dy - stud / 2,
                                          width: stud, height: stud)
                        context.fill(Path(ellipseIn: rect), with: .linearGradient(
                            Gradient(colors: [pal.light, pal.main]),
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                        context.stroke(Path(ellipseIn: rect),
                                       with: .color(pal.dark.opacity(0.40)),
                                       style: StrokeStyle(lineWidth: 1))
                    }
                }
            }
            // Outline only on exposed sides, round caps soften corners.
            var outline = Path()
            for c in shape {
                let x0: CGFloat = CGFloat(c.x) * cell
                let x1: CGFloat = CGFloat(c.x + 1) * cell
                let y0: CGFloat = CGFloat(c.y) * cell
                let y1: CGFloat = CGFloat(c.y + 1) * cell
                if !cells.contains(Cell(x: c.x, y: c.y - 1)) {
                    outline.move(to: CGPoint(x: x0 + inset, y: y0 + inset))
                    outline.addLine(to: CGPoint(x: x1 - inset, y: y0 + inset))
                }
                if !cells.contains(Cell(x: c.x, y: c.y + 1)) {
                    outline.move(to: CGPoint(x: x0 + inset, y: y1 - inset))
                    outline.addLine(to: CGPoint(x: x1 - inset, y: y1 - inset))
                }
                if !cells.contains(Cell(x: c.x - 1, y: c.y)) {
                    outline.move(to: CGPoint(x: x0 + inset, y: y0 + inset))
                    outline.addLine(to: CGPoint(x: x0 + inset, y: y1 - inset))
                }
                if !cells.contains(Cell(x: c.x + 1, y: c.y)) {
                    outline.move(to: CGPoint(x: x1 - inset, y: y0 + inset))
                    outline.addLine(to: CGPoint(x: x1 - inset, y: y1 - inset))
                }
            }
            context.stroke(outline, with: .color(pal.dark.opacity(0.85)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .frame(width: CGFloat(w) * cell, height: CGFloat(h) * cell)
        .opacity(dimmed ? 0.55 : 1)
    }
}

struct BoardBackingView: View, Equatable {
    var level: LevelSpec
    var cell: CGFloat
    var thick: CGFloat
    var ox: CGFloat
    var oy: CGFloat
    var boardW: CGFloat
    var boardH: CGFloat

    var body: some View {
        Canvas { context, _ in
            let voidSet = Set(level.voidCells)
            // Shaped frame: union of expanded cell rects, void cells cut
            // out, so notched boards look like the original U/staircase.
            var frame = Path()
            var interior = Path()
            for y in 0..<level.height {
                for x in 0..<level.width where !voidSet.contains(Cell(x: x, y: y)) {
                    frame.addRect(CGRect(x: ox + CGFloat(x) * cell - thick,
                                         y: oy + CGFloat(y) * cell - thick,
                                         width: cell + thick * 2,
                                         height: cell + thick * 2))
                    interior.addRect(CGRect(x: ox + CGFloat(x) * cell,
                                            y: oy + CGFloat(y) * cell,
                                            width: cell, height: cell))
                }
            }
            context.fill(frame, with: .linearGradient(
                Gradient(colors: [Color(red: 0.30, green: 0.24, blue: 0.62),
                                  Color(red: 0.19, green: 0.14, blue: 0.46)]),
                startPoint: CGPoint(x: ox, y: oy - thick),
                endPoint: CGPoint(x: ox, y: oy + boardH + thick)))
            context.fill(interior, with: .linearGradient(
                Gradient(colors: [Color(red: 0.24, green: 0.17, blue: 0.58),
                                  Color(red: 0.17, green: 0.11, blue: 0.45)]),
                startPoint: CGPoint(x: ox, y: oy),
                endPoint: CGPoint(x: ox, y: oy + boardH)))
            // Faint moon pattern + horizontal lines inside, like the
            // covered panels in the original.
            var inner = context
            inner.clip(to: interior)
            var rng = SplitMix64(state: 4242)
            for _ in 0..<70 {
                let x = ox + rng.double() * boardW
                let y = oy + rng.double() * boardH
                let r = 4.0 + rng.double() * 7.0
                inner.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                           with: .color(.white.opacity(0.10)))
                inner.fill(Path(ellipseIn: CGRect(x: x + r * 0.38, y: y - r * 0.18, width: r, height: r)),
                           with: .color(Color(red: 0.20, green: 0.14, blue: 0.52).opacity(0.9)))
            }
            var lines = Path()
            var ly = oy + cell * 0.5
            while ly < oy + boardH {
                lines.move(to: CGPoint(x: ox, y: ly))
                lines.addLine(to: CGPoint(x: ox + boardW, y: ly))
                ly += cell * 0.5
            }
            inner.stroke(lines, with: .color(.black.opacity(0.10)), lineWidth: 1)
            // Frame edge highlight on exposed sides.
            var edge = Path()
            for y in 0..<level.height {
                for x in 0..<level.width where !voidSet.contains(Cell(x: x, y: y)) {
                    let x0 = ox + CGFloat(x) * cell - thick
                    let x1 = ox + CGFloat(x + 1) * cell + thick
                    let y0 = oy + CGFloat(y) * cell - thick
                    let y1 = oy + CGFloat(y + 1) * cell + thick
                    if voidSet.contains(Cell(x: x, y: y - 1)) || y == 0 {
                        edge.move(to: CGPoint(x: x0, y: y0)); edge.addLine(to: CGPoint(x: x1, y: y0))
                    }
                    if voidSet.contains(Cell(x: x, y: y + 1)) || y == level.height - 1 {
                        edge.move(to: CGPoint(x: x0, y: y1)); edge.addLine(to: CGPoint(x: x1, y: y1))
                    }
                    if voidSet.contains(Cell(x: x - 1, y: y)) || x == 0 {
                        edge.move(to: CGPoint(x: x0, y: y0)); edge.addLine(to: CGPoint(x: x0, y: y1))
                    }
                    if voidSet.contains(Cell(x: x + 1, y: y)) || x == level.width - 1 {
                        edge.move(to: CGPoint(x: x1, y: y0)); edge.addLine(to: CGPoint(x: x1, y: y1))
                    }
                }
            }
            context.stroke(edge, with: .color(.white.opacity(0.14)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .allowsHitTesting(false)
    }
}

struct GridCellView: View {
    var isVoid: Bool
    var isLight: Bool
    var oneWay: Cell?
    var cell: CGFloat
    var cx: CGFloat
    var cy: CGFloat

    var body: some View {
        ZStack {
            if !isVoid {
                Rectangle()
                    .fill(Color.white.opacity(isLight ? 0.030 : 0.0))
                    .frame(width: cell, height: cell)
                    .position(x: cx, y: cy)
                if let ow = oneWay {
                    OneWayArrowView(direction: ow, cell: cell, cx: cx, cy: cy)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct OneWayArrowView: View {
    var direction: Cell
    var cell: CGFloat
    var cx: CGFloat
    var cy: CGFloat

    private var degrees: Double {
        if direction.x == 1 { return 0 }
        if direction.x == -1 { return 180 }
        if direction.y == 1 { return 90 }
        return -90
    }

    var body: some View {
        Image(systemName: "arrow.right")
            .font(.system(size: cell * 0.42, weight: .black))
            .foregroundColor(.green.opacity(0.85))
            .rotationEffect(.degrees(degrees))
            .position(x: cx, y: cy)
    }
}

struct GridLayerView: View, Equatable {
    var level: LevelSpec
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<level.height, id: \.self) { y in
                ForEach(0..<level.width, id: \.self) { x in
                    GridCellView(isVoid: level.voidCells.contains(Cell(x: x, y: y)),
                                 isLight: (x + y) % 2 == 0,
                                 oneWay: level.oneWay(at: Cell(x: x, y: y)),
                                 cell: cell,
                                 cx: ox + (CGFloat(x) + 0.5) * cell,
                                 cy: oy + (CGFloat(y) + 0.5) * cell)
                }
            }
        }
    }
}

struct DoorView: View {
    var door: DoorSpec
    var exits: Int
    var isHintDoor: Bool
    var levelWidth: Int
    var levelHeight: Int
    var cell: CGFloat
    var thick: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    private var frozen: Bool { exits < door.ice }
    private var horizontal: Bool { door.edge == .top || door.edge == .bottom }

    private var geometry: (CGFloat, CGFloat, CGFloat, CGFloat) {
        let length: CGFloat = CGFloat(door.length) * cell
        let mid: CGFloat = (CGFloat(door.start) + CGFloat(door.length) / 2) * cell
        switch door.edge {
        case .left: return (thick, length, ox - thick / 2, oy + mid)
        case .right: return (thick, length, ox + CGFloat(levelWidth) * cell + thick / 2, oy + mid)
        case .top: return (length, thick, ox + mid, oy - thick / 2)
        case .bottom: return (length, thick, ox + mid, oy + CGFloat(levelHeight) * cell + thick / 2)
        }
    }

    private var chevronDegrees: Double {
        switch door.edge {
        case .right: return 0
        case .left: return 180
        case .bottom: return 90
        case .top: return -90
        }
    }

    var body: some View {
        let g: (CGFloat, CGFloat, CGFloat, CGFloat) = geometry
        ZStack {
            Canvas { context, size in
                // Segmented strip, one segment per cell, like the
                // original ice doors around the frame.
                let seg: CGFloat = (horizontal ? size.width : size.height) / CGFloat(door.length)
                for i in 0..<door.length {
                    let rect: CGRect = horizontal
                        ? CGRect(x: CGFloat(i) * seg + 1, y: 1, width: seg - 2, height: size.height - 2)
                        : CGRect(x: 1, y: CGFloat(i) * seg + 1, width: size.width - 2, height: seg - 2)
                    let path = Path(roundedRect: rect, cornerRadius: thick * 0.22)
                    if frozen {
                        context.fill(path, with: .linearGradient(
                            Gradient(colors: [Color(red: 0.90, green: 0.98, blue: 1),
                                              Color(red: 0.62, green: 0.88, blue: 0.99),
                                              Color(red: 0.42, green: 0.74, blue: 0.96)]),
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                        // Ice cracks.
                        var crack = Path()
                        crack.move(to: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.maxY - 3))
                        crack.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
                        crack.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.minY + 4))
                        context.stroke(crack, with: .color(.white.opacity(0.65)), lineWidth: 1.2)
                    } else {
                        let pal: BlockPalette = palette(door.color)
                        context.fill(path, with: .linearGradient(
                            Gradient(colors: [pal.light, pal.main, pal.dark]),
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                    }
                    context.stroke(path, with: .color(isHintDoor ? Color.yellow : Color.white.opacity(0.35)),
                                   lineWidth: isHintDoor ? 3 : 1)
                }
            }
            if frozen {
                Text("\(door.ice - exits)")
                    .font(.system(size: thick * 0.58, weight: .black, design: .rounded))
                    .foregroundColor(Color(red: 0.98, green: 0.80, blue: 0.35))
                    .shadow(color: Color(red: 0.45, green: 0.28, blue: 0.02), radius: 0, x: 1, y: 1.5)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: thick * 0.46, weight: .black))
                    .foregroundColor(.white.opacity(0.95))
                    .rotationEffect(.degrees(chevronDegrees))
            }
        }
        .frame(width: g.0, height: g.1)
        .position(x: g.2, y: g.3)
        .allowsHitTesting(false)
    }
}

struct DoorsLayerView: View, Equatable {
    var level: LevelSpec
    var exits: Int
    var hint: HintMove?
    var cell: CGFloat
    var thick: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    private func isHintDoor(_ door: DoorSpec) -> Bool {
        guard let h = hint, h.isExit else { return false }
        guard level.block(h.blockId)?.color == door.color else { return false }
        return HintSolver.direction(for: door.edge) == Cell(x: h.dx, y: h.dy)
    }

    var body: some View {
        ZStack {
            ForEach(Array(level.doors.enumerated()), id: \.offset) { _, door in
                DoorView(door: door, exits: exits, isHintDoor: isHintDoor(door),
                         levelWidth: level.width, levelHeight: level.height,
                         cell: cell, thick: thick, ox: ox, oy: oy)
            }
        }
    }
}

struct PanelCoverView: View {
    var panel: PanelSpec
    var exits: Int
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        let w: CGFloat = CGFloat(panel.w) * cell
        let h: CGFloat = CGFloat(panel.h) * cell
        let cx: CGFloat = ox + (CGFloat(panel.x) + CGFloat(panel.w) / 2) * cell
        let cy: CGFloat = oy + (CGFloat(panel.y) + CGFloat(panel.h) / 2) * cell
        let radius: CGFloat = cell * 0.16
        ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(LinearGradient(colors: [Color(red: 0.36, green: 0.26, blue: 0.90),
                                              Color(red: 0.25, green: 0.16, blue: 0.70)],
                                     startPoint: .top, endPoint: .bottom))
            PanelMoonCanvas(radius: radius)
            // Double gold frame like the original covered sections.
            RoundedRectangle(cornerRadius: radius)
                .stroke(LinearGradient(colors: [Color(red: 1, green: 0.82, blue: 0.15),
                                               Color(red: 0.95, green: 0.55, blue: 0.05)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: cell * 0.14)
            RoundedRectangle(cornerRadius: radius)
                .stroke(Color(red: 0.85, green: 0.25, blue: 0.10), lineWidth: 1.5)
                .padding(cell * 0.09)
            PanelCounterBadge(remaining: panel.counter - exits, cell: cell)
        }
        .frame(width: w - 3, height: h - 3)
        .position(x: cx, y: cy)
        .allowsHitTesting(false)
    }
}

struct PanelMoonCanvas: View {
    var radius: CGFloat

    var body: some View {
        Canvas { context, size in
            var rng = SplitMix64(state: 777)
            // Horizontal shutter lines.
            var lines = Path()
            var ly: CGFloat = 6
            while ly < size.height {
                lines.move(to: CGPoint(x: 0, y: ly))
                lines.addLine(to: CGPoint(x: size.width, y: ly))
                ly += 9
            }
            context.stroke(lines, with: .color(.black.opacity(0.13)), lineWidth: 1)
            for _ in 0..<42 {
                let x = rng.double() * size.width
                let y = rng.double() * size.height
                let r = 4.0 + rng.double() * 7.0
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                             with: .color(.white.opacity(0.18)))
                context.fill(Path(ellipseIn: CGRect(x: x + r * 0.38, y: y - r * 0.18, width: r, height: r)),
                             with: .color(Color(red: 0.30, green: 0.21, blue: 0.80).opacity(0.92)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

struct PanelCounterBadge: View {
    var remaining: Int
    var cell: CGFloat

    var body: some View {
        let radius: CGFloat = cell * 0.20
        Text("\(remaining)")
            .font(.system(size: cell * 0.50, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, cell * 0.20)
            .padding(.vertical, cell * 0.05)
            .background(RoundedRectangle(cornerRadius: radius)
                .fill(LinearGradient(colors: [Color(red: 0.85, green: 0.16, blue: 0.12),
                                              Color(red: 0.62, green: 0.06, blue: 0.08)],
                                     startPoint: .top, endPoint: .bottom)))
            .overlay(RoundedRectangle(cornerRadius: radius)
                .stroke(Color(red: 1, green: 0.72, blue: 0.20), lineWidth: 2.5))
    }
}

struct PanelLayerView: View, Equatable {
    var panels: [PanelSpec]
    var exits: Int
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        ZStack {
            ForEach(Array(panels.enumerated()), id: \.offset) { _, panel in
                if exits < panel.counter {
                    PanelCoverView(panel: panel, exits: exits, cell: cell, ox: ox, oy: oy)
                } else {
                    PanelOpenOutlineView(panel: panel, cell: cell, ox: ox, oy: oy)
                }
            }
        }
    }
}

struct PanelOpenOutlineView: View {
    var panel: PanelSpec
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        let w: CGFloat = CGFloat(panel.w) * cell
        let h: CGFloat = CGFloat(panel.h) * cell
        let cx: CGFloat = ox + (CGFloat(panel.x) + CGFloat(panel.w) / 2) * cell
        let cy: CGFloat = oy + (CGFloat(panel.y) + CGFloat(panel.h) / 2) * cell
        RoundedRectangle(cornerRadius: cell * 0.16)
            .stroke(Color.yellow.opacity(0.35), lineWidth: 2)
            .frame(width: w - 3, height: h - 3)
            .position(x: cx, y: cy)
            .allowsHitTesting(false)
    }
}

struct GeneratorMachineView: View {
    var remaining: Int
    var nextBlock: BlockSpec?
    var cell: CGFloat
    var horizontal: Bool
    var mx: CGFloat
    var my: CGFloat

    var body: some View {
        let w: CGFloat = horizontal ? cell * 1.90 : cell * 1.00
        let h: CGFloat = horizontal ? cell * 1.00 : cell * 1.90
        ZStack {
            RoundedRectangle(cornerRadius: cell * 0.28)
                .fill(LinearGradient(colors: [Color(red: 0.55, green: 0.62, blue: 0.98),
                                              Color(red: 0.30, green: 0.36, blue: 0.82),
                                              Color(red: 0.18, green: 0.22, blue: 0.62)],
                                     startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: cell * 0.28)
                .stroke(Color.white.opacity(0.45), lineWidth: 1.5)
            // Dark screen with grid, counter and next shape preview.
            RoundedRectangle(cornerRadius: cell * 0.18)
                .fill(Color(red: 0.10, green: 0.08, blue: 0.34))
                .padding(cell * 0.16)
            VStack(spacing: 2) {
                Text("\(remaining)")
                    .font(.system(size: cell * 0.44, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .background(RoundedRectangle(cornerRadius: 7)
                        .stroke(Color.cyan.opacity(0.8), lineWidth: 1.5))
                if let next = nextBlock {
                    BlockShapeView(shape: next.shape, color: next.color, cell: cell * 0.26)
                }
            }
            // Red side lights like the original machine.
            VStack {
                HStack {
                    Circle().fill(Color.red).frame(width: cell * 0.16, height: cell * 0.16)
                    Spacer()
                    Circle().fill(Color.red).frame(width: cell * 0.16, height: cell * 0.16)
                }
                Spacer()
                RoundedRectangle(cornerRadius: 4).fill(Color.red)
                    .frame(width: cell * 0.5, height: cell * 0.16)
            }
            .padding(cell * 0.14)
        }
        .frame(width: w, height: h)
        .position(x: mx, y: my)
        .allowsHitTesting(false)
    }
}

struct GeneratorLayerView: View, Equatable {
    var level: LevelSpec
    var state: PlayState
    var cell: CGFloat
    var thick: CGFloat
    var ox: CGFloat
    var oy: CGFloat
    var boardW: CGFloat
    var boardH: CGFloat

    var body: some View {
        ZStack {
            ForEach(Array(level.generators.enumerated()), id: \.offset) { index, gen in
                let remaining: Int = gen.queue.filter { !state.exited.contains($0) }.count
                if remaining > 0 {
                    GeneratorMachineView(remaining: remaining,
                                         nextBlock: nextBlock(gen: gen, index: index),
                                         cell: cell,
                                         horizontal: !isHorizontal(gen: gen),
                                         mx: badgeX(gen: gen),
                                         my: badgeY(gen: gen))
                }
            }
        }
    }

    private func nextBlock(gen: GeneratorSpec, index: Int) -> BlockSpec? {
        let spawned = index < state.genSpawned.count ? state.genSpawned[index] : 1
        if spawned < gen.queue.count {
            return level.block(gen.queue[spawned])
        }
        return nil
    }

    private func entryCenterX(gen: GeneratorSpec) -> CGFloat {
        ox + (CGFloat(gen.entryX) + 1) * cell
    }

    private func entryCenterY(gen: GeneratorSpec) -> CGFloat {
        oy + (CGFloat(gen.entryY) + 1) * cell
    }

    private func nearestEdge(gen: GeneratorSpec) -> Edge {
        let dl = entryCenterX(gen: gen) - ox
        let dr = ox + boardW - entryCenterX(gen: gen)
        let dt = entryCenterY(gen: gen) - oy
        let db = oy + boardH - entryCenterY(gen: gen)
        let m = min(dl, dr, dt, db)
        if m == dl { return .left }
        if m == dr { return .right }
        if m == dt { return .top }
        return .bottom
    }

    private func isHorizontal(gen: GeneratorSpec) -> Bool {
        let e = nearestEdge(gen: gen)
        return e == .left || e == .right
    }

    private func badgeX(gen: GeneratorSpec) -> CGFloat {
        switch nearestEdge(gen: gen) {
        case .left: return ox - thick * 0.75
        case .right: return ox + boardW + thick * 0.75
        case .top, .bottom: return entryCenterX(gen: gen)
        }
    }

    private func badgeY(gen: GeneratorSpec) -> CGFloat {
        switch nearestEdge(gen: gen) {
        case .top: return oy - thick * 0.75
        case .bottom: return oy + boardH + thick * 0.75
        case .left, .right: return entryCenterY(gen: gen)
        }
    }
}

struct BlockBadgeView: View {
    var block: BlockSpec
    var exits: Int
    var keyExited: Bool
    var cell: CGFloat

    var body: some View {
        Group {
            if block.kind == .dynamite {
                VStack(spacing: 1) {
                    ZStack {
                        HStack(spacing: cell * 0.05) {
                            ForEach(0..<3, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: cell * 0.07)
                                    .fill(LinearGradient(colors: [Color(red: 1, green: 0.45, blue: 0.35),
                                                                  Color(red: 0.85, green: 0.12, blue: 0.10)],
                                                         startPoint: .top, endPoint: .bottom))
                                    .frame(width: cell * 0.20, height: cell * 0.52)
                            }
                        }
                        Rectangle().fill(Color.yellow)
                            .frame(width: cell * 0.72, height: cell * 0.13)
                    }
                    Text("\(max(0, block.dynamiteCounter - exits))")
                        .font(.system(size: cell * 0.38, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .background(Capsule().fill(Color.red))
                        .overlay(Capsule().stroke(Color.orange, lineWidth: 1.5))
                }
            }
            if block.kind == .key {
                Image(systemName: "key.fill")
                    .font(.system(size: cell * 0.55, weight: .black))
                    .foregroundColor(.yellow)
                    .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
            }
            if block.kind == .locked && !keyExited {
                ZStack {
                    Image(systemName: "lock.fill")
                        .font(.system(size: cell * 0.58, weight: .black))
                        .foregroundColor(Color(red: 0.85, green: 0.88, blue: 0.95))
                    Image(systemName: "link")
                        .font(.system(size: cell * 0.34, weight: .black))
                        .foregroundColor(.white.opacity(0.85))
                        .offset(y: -cell * 0.42)
                }
                .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
            }
        }
        .allowsHitTesting(false)
    }
}

struct BlockOnBoardView: View {
    var block: BlockSpec
    var pos: Cell
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat
    var isDragging: Bool
    var dragFloat: CGPoint
    var movable: Bool
    var exits: Int
    var keyExited: Bool
    var targetMode: TargetMode
    var onTapBlock: (BlockSpec) -> Void
    var onDragChanged: (BlockSpec, CGSize) -> Void
    var onDragEnded: (BlockSpec) -> Void

    private var cx: CGFloat {
        let originX: Double = isDragging ? Double(dragFloat.x) : Double(pos.x)
        return ox + (CGFloat(originX) + CGFloat(block.width) / 2) * cell
    }

    private var cy: CGFloat {
        let originY: Double = isDragging ? Double(dragFloat.y) : Double(pos.y)
        return oy + (CGFloat(originY) + CGFloat(block.height) / 2) * cell
    }

    var body: some View {
        let dimmed: Bool = !movable && block.kind != .locked
        let frameW: CGFloat = CGFloat(block.width) * cell
        let frameH: CGFloat = CGFloat(block.height) * cell
        ZStack {
            BlockShapeView(shape: block.shape, color: block.color, cell: cell, dimmed: dimmed)
            BlockBadgeView(block: block, exits: exits, keyExited: keyExited, cell: cell)
            if targetMode != .none {
                RoundedRectangle(cornerRadius: cell * 0.25)
                    .stroke(Color.yellow.opacity(0.85), lineWidth: 2.5)
                    .frame(width: frameW - 2, height: frameH - 2)
            }
        }
        .frame(width: frameW, height: frameH)
        .position(x: cx, y: cy)
        .zIndex(isDragging ? 10 : 1)
        .onTapGesture { onTapBlock(block) }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    onDragChanged(block, CGSize(width: value.translation.width / cell,
                                                height: value.translation.height / cell))
                }
                .onEnded { _ in onDragEnded(block) }
        )
    }
}

struct BlocksLayerView: View {
    var level: LevelSpec
    var state: PlayState
    var dragId: Int?
    var dragFloat: CGPoint
    var targetMode: TargetMode
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat
    var onTapBlock: (BlockSpec) -> Void
    var onDragChanged: (BlockSpec, CGSize) -> Void
    var onDragEnded: (BlockSpec) -> Void

    private func isHidden(_ block: BlockSpec) -> Bool {
        if block.kind != .panel { return false }
        guard block.panelIndex >= 0, block.panelIndex < level.panels.count else { return false }
        return state.exits < level.panels[block.panelIndex].counter
    }

    var body: some View {
        ZStack {
            ForEach(level.blocks) { block in
                if let pos = state.positions[block.id], !isHidden(block) {
                    BlockOnBoardView(block: block, pos: pos, cell: cell, ox: ox, oy: oy,
                                     isDragging: dragId == block.id,
                                     dragFloat: dragFloat,
                                     movable: Rules.isMovable(block: block, level: level, state: state),
                                     exits: state.exits,
                                     keyExited: state.exited.contains(block.keyId),
                                     targetMode: targetMode,
                                     onTapBlock: onTapBlock,
                                     onDragChanged: onDragChanged,
                                     onDragEnded: onDragEnded)
                }
            }
        }
    }
}

struct GhostView: View {
    var ghost: Ghost
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    private var cx: CGFloat {
        let cellsX: CGFloat = CGFloat(ghost.fx) + CGFloat(ghost.block.width) / 2
            + CGFloat(ghost.dx * ghost.progress)
        return ox + cellsX * cell
    }

    private var cy: CGFloat {
        let cellsY: CGFloat = CGFloat(ghost.fy) + CGFloat(ghost.block.height) / 2
            + CGFloat(ghost.dy * ghost.progress)
        return oy + cellsY * cell
    }

    var body: some View {
        BlockShapeView(shape: ghost.block.shape, color: ghost.block.color, cell: cell)
            .opacity(1 - ghost.progress)
            .scaleEffect(1 - ghost.progress * 0.25)
            .position(x: cx, y: cy)
    }
}

struct GhostsLayerView: View {
    var ghosts: [Ghost]
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        ZStack {
            ForEach(ghosts) { ghost in
                GhostView(ghost: ghost, cell: cell, ox: ox, oy: oy)
            }
        }
        .allowsHitTesting(false)
    }
}

struct ParticleView: View {
    var particle: Particle
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        let side: CGFloat = cell * 0.20
        let px: CGFloat = ox + CGFloat(particle.x + particle.dx * particle.progress) * cell
        let py: CGFloat = oy + CGFloat(particle.y + particle.dy * particle.progress) * cell
        Circle()
            .fill(palette(particle.color).light)
            .frame(width: side, height: side)
            .opacity(1 - particle.progress)
            .position(x: px, y: py)
    }
}

struct ParticlesLayerView: View {
    var particles: [Particle]
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    var body: some View {
        ZStack {
            ForEach(particles) { particle in
                ParticleView(particle: particle, cell: cell, ox: ox, oy: oy)
            }
        }
        .allowsHitTesting(false)
    }
}

struct HintLayerView: View {
    var hint: HintMove?
    var block: BlockSpec?
    var pos: Cell?
    var hintPulse: Bool
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    private var degrees: Double {
        guard let hint = hint else { return 0 }
        if hint.dx == 1 { return 0 }
        if hint.dx == -1 { return 180 }
        if hint.dy == 1 { return 90 }
        return -90
    }

    var body: some View {
        Group {
            if let hint = hint, let block = block, let pos = pos {
                HintMarkerView(hint: hint, block: block, pos: pos,
                               hintPulse: hintPulse, degrees: degrees,
                               cell: cell, ox: ox, oy: oy)
            }
        }
    }
}

struct HintMarkerView: View {
    var hint: HintMove
    var block: BlockSpec
    var pos: Cell
    var hintPulse: Bool
    var degrees: Double
    var cell: CGFloat
    var ox: CGFloat
    var oy: CGFloat

    private var centerX: CGFloat {
        ox + (CGFloat(pos.x) + CGFloat(block.width) / 2) * cell
    }

    private var centerY: CGFloat {
        oy + (CGFloat(pos.y) + CGFloat(block.height) / 2) * cell
    }

    private var arrowX: CGFloat {
        let offsetCells: CGFloat = CGFloat(block.width) / 2 + 0.55 + (hintPulse ? 0.14 : 0)
        return centerX + CGFloat(hint.dx) * offsetCells * cell
    }

    private var arrowY: CGFloat {
        let offsetCells: CGFloat = CGFloat(block.height) / 2 + 0.55 + (hintPulse ? 0.14 : 0)
        return centerY + CGFloat(hint.dy) * offsetCells * cell
    }

    var body: some View {
        let frameW: CGFloat = CGFloat(block.width) * cell + 8
        let frameH: CGFloat = CGFloat(block.height) * cell + 8
        let scale: CGFloat = hintPulse ? 1.06 : 0.98
        let markerOpacity: Double = hintPulse ? 1 : 0.65
        ZStack {
            RoundedRectangle(cornerRadius: cell * 0.30)
                .stroke(Color.yellow, lineWidth: 4)
                .frame(width: frameW, height: frameH)
                .scaleEffect(scale)
                .opacity(markerOpacity)
                .position(x: centerX, y: centerY)
            Image(systemName: "arrow.right")
                .font(.system(size: cell * 0.62, weight: .black))
                .foregroundColor(.yellow)
                .shadow(color: .black.opacity(0.55), radius: 3, y: 2)
                .rotationEffect(.degrees(degrees))
                .position(x: arrowX, y: arrowY)
        }
        .allowsHitTesting(false)
    }
}

struct BoardView: View {
    var level: LevelSpec
    var state: PlayState
    var dragId: Int?
    var dragFloat: CGPoint
    var hint: HintMove?
    var hintPulse: Bool
    var ghosts: [Ghost]
    var particles: [Particle]
    var targetMode: TargetMode
    var onTapBlock: (BlockSpec) -> Void
    var onDragChanged: (BlockSpec, CGSize) -> Void
    var onDragEnded: (BlockSpec) -> Void

    private var hintBlock: BlockSpec? {
        guard let hint = hint else { return nil }
        return level.block(hint.blockId)
    }

    private var hintPos: Cell? {
        guard let block = hintBlock else { return nil }
        return state.positions[block.id]
    }

    var body: some View {
        GeometryReader { geo in
            let cell: CGFloat = min(geo.size.width / (CGFloat(level.width) + 1.15),
                                    geo.size.height / (CGFloat(level.height) + 1.15))
            let thick: CGFloat = cell * 0.52
            let boardW: CGFloat = CGFloat(level.width) * cell
            let boardH: CGFloat = CGFloat(level.height) * cell
            let ox: CGFloat = (geo.size.width - boardW) / 2
            let oy: CGFloat = (geo.size.height - boardH) / 2
            ZStack {
                BoardBackingView(level: level, cell: cell, thick: thick, ox: ox, oy: oy,
                                 boardW: boardW, boardH: boardH).equatable()
                DoorsLayerView(level: level, exits: state.exits, hint: hint,
                               cell: cell, thick: thick, ox: ox, oy: oy).equatable()
                GridLayerView(level: level, cell: cell, ox: ox, oy: oy).equatable()
                PanelLayerView(panels: level.panels, exits: state.exits,
                               cell: cell, ox: ox, oy: oy).equatable()
                GeneratorLayerView(level: level, state: state, cell: cell, thick: thick,
                                   ox: ox, oy: oy, boardW: boardW, boardH: boardH).equatable()
                BlocksLayerView(level: level, state: state, dragId: dragId,
                                dragFloat: dragFloat, targetMode: targetMode,
                                cell: cell, ox: ox, oy: oy,
                                onTapBlock: onTapBlock,
                                onDragChanged: onDragChanged,
                                onDragEnded: onDragEnded)
                GhostsLayerView(ghosts: ghosts, cell: cell, ox: ox, oy: oy)
                ParticlesLayerView(particles: particles, cell: cell, ox: ox, oy: oy)
                HintLayerView(hint: hint, block: hintBlock, pos: hintPos,
                              hintPulse: hintPulse, cell: cell, ox: ox, oy: oy)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
