import SwiftUI
import UIKit
import AudioToolbox

// MARK: - Simulation entities

enum AgentState { case queue, loaded, exiting, flying, landed }

struct Agent: Identifiable {
    let id = UUID()
    var kind: GuestKind = .visitor
    var pos: CGPoint
    var state: AgentState = .queue
    var chamber: Int = 0
    var slot: Int = 0
    var velocity: CGVector = .zero
    var rotation: Double = 0
    var phase: Double = Double.random(in: 0...6.28)
    var hasHair: Bool = Bool.random()
    var landedTimer: Double = 0
    var scale: Double { kind == .giant ? 3.0 : 1.0 }
}

struct Vehicle: Identifiable {
    let id = UUID()
    var kind: Int // 1 bus, 2 train, 3 plane/helicopter
    var pos: CGPoint
    var speed: Double
    var dropped = false
}

struct Balloon: Identifiable {
    let id = UUID()
    var pos: CGPoint
    var age: Double = 0
}

struct FloatText: Identifiable {
    let id = UUID()
    var pos: CGPoint
    var text: String
    var age: Double = 0
}

// MARK: - View model

final class GameViewModel: ObservableObject {
    @Published var state: GameState
    @Published var frame: Int = 0
    @Published var selected: Upgrade? = nil
    @Published var showRoutes = false
    @Published var showMenu = false
    @Published var showOrbital = false
    @Published var toast: String? = nil

    var agents: [Agent] = []
    var vehicles: [Vehicle] = []
    var balloons: [Balloon] = []
    var floatTexts: [FloatText] = []

    var angle: Double = 0.6
    var angularVelocity: Double = 0
    var combo: Int = 0
    var comboTimer: Double = 0
    var onlookerBonus: Double = 0
    var gulp: Double = 0
    var rushRemaining: Double = 0
    var wind: Double = 0

    var playSize: CGSize = CGSize(width: 390, height: 700)
    var isDragging = false
    var dragAngle: Double = 0
    private var lastDragAngle: Double? = nil
    private var lastDragTime: Date? = nil
    private var dragMoved: Double = 0

    private var timer: Timer?
    private var lastTick = Date()
    private var spawnAccumulator: Double = 0
    private var vehicleTimers: [Int: Double] = [1: 6, 2: 14, 3: 22]
    private var balloonTimer: Double = 25
    private var rushTimer: Double = 75
    private var adminTimer: Double = 0
    private var saveTimer: Double = 0
    private var toastTimer: Double = 0
    private var seeded = false

    var ar: Bool { state.languageArabic }
    func t(_ en: String, _ arText: String) -> String { ar ? arText : en }

    var doorCenter: CGPoint { CGPoint(x: playSize.width / 2, y: playSize.height * 0.40) }
    var doorRadius: CGFloat {
        let base = min(playSize.width * 0.335, 175)
        return min(playSize.width * 0.46, base * CGFloat(state.doorScale))
    }
    var queueAgents: [Agent] { agents.filter { $0.state == .queue } }
    var needVisitors: Bool { queueAgents.isEmpty && abs(angularVelocity) > 1.2 }

    init() {
        var loaded = SaveStore.load() ?? GameState()
        // Offline automatic-drive progress.
        if loaded.lastSeen > 0 {
            let away = Date().timeIntervalSince1970 - loaded.lastSeen
            let off = loaded.offlineProgress(secondsAway: away)
            if off.visitors > 0 {
                let mult = loaded.hasPerk("nightShift") ? 2.0 : 1.0
                loaded.admit(visitors: off.visitors * mult)
            }
        }
        state = loaded
        startTimer()
    }

    func startTimer() {
        timer?.invalidate()
        lastTick = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func seedIfNeeded() {
        guard !seeded, playSize.width > 50 else { return }
        seeded = true
        for i in 0..<7 {
            agents.append(Agent(pos: CGPoint(x: playSize.width * CGFloat(0.08 + 0.05 * Double(i % 3)),
                                             y: playSize.height * CGFloat(0.78 + 0.04 * Double(i / 3)))))
        }
        if !state.seenIntro {
            toast = t("Hold and move in a circle", "اضغط وحرّك إصبعك بحركة دائرية")
        }
    }

    func save() {
        state.lastSeen = Date().timeIntervalSince1970
        SaveStore.save(state)
    }

    // MARK: Spawning
    private func specialKind() -> GuestKind {
        let roll = Double.random(in: 0...1)
        let giantChance = (state.branch > 1 || state.hasPerk("giantInvitation") || state.contractActive("giantRegulars")) ? 0.012 : 0.0
        if roll < giantChance { return .giant }
        if state.site == .luxury, roll < 0.05 { return .vip }
        if state.totalAdmitted > 2_000, roll < 0.012 { return .idol }
        if state.totalAdmitted > 800, roll < 0.03 { return .parade }
        if state.totalAdmitted > 300, roll < 0.05 { return .tourGuide }
        if state.totalAdmitted > 150, roll < 0.07 { return .delivery }
        if state.totalAdmitted > 80, roll < 0.10 { return .courier }
        if state.totalAdmitted > 40, roll < 0.13 { return .repairRobot }
        return .visitor
    }

    private func spawnAgent(from pos: CGPoint? = nil) {
        guard agents.count < state.crowdLimit else { return }
        let fromLeft = Bool.random()
        let start = pos ?? CGPoint(x: fromLeft ? -20 : playSize.width + 20,
                                   y: playSize.height * CGFloat(Double.random(in: 0.72...0.92)))
        var agent = Agent(pos: start)
        agent.kind = specialKind()
        if !state.seenGuests.contains(agent.kind.rawValue) { state.seenGuests.append(agent.kind.rawValue) }
        agents.append(agent)
    }

    // MARK: Main tick
    func tick() {
        let now = Date()
        var dt = now.timeIntervalSince(lastTick)
        lastTick = now
        dt = min(max(dt, 0), 0.05)
        guard dt > 0 else { return }
        seedIfNeeded()
        state.playSeconds += dt

        // Rush hour scheduling.
        if rushRemaining > 0 {
            rushRemaining -= dt
        } else {
            rushTimer -= dt
            if rushTimer <= 0 {
                rushRemaining = 20
                rushTimer = state.contractActive("rushHourClub") ? 55 : 105
                state.rushHoursSeen += 1
                showToast(t("Rush Hour!", "ساعة الذروة!"))
            }
        }
        // Wind at the seaside.
        wind = state.site == .seaside ? sin(state.playSeconds / 9.0) * 0.9 : 0

        // Arrivals.
        let rushMult = rushRemaining > 0 ? 4.0 : 1.0
        let onlookerMult = 1.0 + onlookerBonus / 100.0
        spawnAccumulator += state.arrivalRate * rushMult * onlookerMult * dt / max(1, state.batchSize) * 3
        while spawnAccumulator >= 1 {
            spawnAccumulator -= 1
            spawnAgent()
        }

        updateVehicles(dt: dt)
        updateBalloons(dt: dt)
        updateDoor(dt: dt)
        updateAgents(dt: dt)

        // Combo / onlooker decay.
        if comboTimer > 0 {
            comboTimer -= dt
            if comboTimer <= 0 { combo = 0 }
        }
        onlookerBonus = max(0, onlookerBonus - dt * 2.2)

        // Admin Team auto-buy.
        adminTimer += dt
        if adminTimer >= 1 {
            adminTimer = 0
            adminBuy()
        }

        // Floating texts.
        for i in floatTexts.indices { floatTexts[i].age += dt; floatTexts[i].pos.y -= CGFloat(dt * 34) }
        floatTexts.removeAll { $0.age > 1.1 }

        if toastTimer > 0 {
            toastTimer -= dt
            if toastTimer <= 0 { toast = nil }
        }
        saveTimer += dt
        if saveTimer > 3 { saveTimer = 0; save() }
        frame &+= 1
    }

    func showToast(_ text: String) { toast = text; toastTimer = 3.2 }

    private func adminBuy() {
        guard state.hasPerk("adminTeam"), state.adminTeamOn else { return }
        let candidates = Upgrade.allCases
            .filter { !state.adminSkipped.contains($0.rawValue) && state.canAfford($0) && isUnlocked($0) }
            .sorted { state.cost(of: $0) < state.cost(of: $1) }
        if let first = candidates.first { _ = state.buy(first) }
    }

    func isUnlocked(_ upgrade: Upgrade) -> Bool {
        switch upgrade {
        case .promotion, .gear: return true
        case .blade: return state.totalAdmitted >= 20 || state.bladeLevel > 0
        case .automaticDrive: return state.totalAdmitted >= 50 || state.automaticDriveLevel > 0
        case .expansion: return state.totalAdmitted >= 140 || state.expansionLevel > 0
        case .admissionFee: return state.totalAdmitted >= 280 || state.admissionFeeLevel > 0
        case .flywheel: return state.totalAdmitted >= 480 || state.flywheelLevel > 0
        case .groupAdmission: return state.totalAdmitted >= 900 || state.groupAdmissionLevel > 0
        }
    }
    var unlockedUpgrades: [Upgrade] { Upgrade.allCases.filter { isUnlocked($0) } }

    // MARK: Door physics
    private func updateDoor(dt: Double) {
        if state.automaticDriveOn, state.automaticDriveLevel > 0, !isDragging {
            let target = state.automaticSpeed
            angularVelocity += (target - angularVelocity) * min(1, dt * 1.6)
        } else if isDragging, state.holdToTurn, dragMoved < 0.02 {
            let top = state.maxAngularVelocity
            let assist = top * (0.6 + 0.4 * Double(state.gearLevel) / 9.0)
            angularVelocity += (assist - angularVelocity) * min(1, dt * 2.2)
            addGulp(dt * 0.06)
        } else if !isDragging {
            angularVelocity = state.decayedVelocity(angularVelocity, dt: dt)
        }
        angularVelocity += wind * dt * 0.35
        let cap = state.maxAngularVelocity + (state.site == .seaside ? 1.5 : 0)
        angularVelocity = min(cap, max(-cap, angularVelocity))

        let previous = angle
        angle += angularVelocity * dt
        handleChamberCrossings(from: previous, to: angle)
    }

    private func normalized(_ a: Double) -> Double {
        var x = a.truncatingRemainder(dividingBy: 2 * Double.pi)
        if x < 0 { x += 2 * Double.pi }
        return x
    }
    private func crossed(from: Double, to: Double, target: Double) -> Bool {
        // Positive (clockwise) crossings only for loading/unloading.
        guard to > from else { return false }
        let span = to - from
        let offset = normalized(target - from)
        return offset > 0 && offset <= span
    }

    private func handleChamberCrossings(from: Double, to: Double) {
        let entrance = Double.pi / 2        // south gap
        let exit = -Double.pi / 2           // north gap
        for chamber in 0..<4 {
            let centerFrom = from + Double(chamber) * Double.pi / 2 + Double.pi / 4
            let centerTo = to + Double(chamber) * Double.pi / 2 + Double.pi / 4
            if crossed(from: centerFrom, to: centerTo, target: entrance) {
                loadChamber(chamber)
            }
            if crossed(from: centerFrom, to: centerTo, target: exit) {
                unloadChamber(chamber)
            }
        }
    }

    private func loadChamber(_ chamber: Int) {
        let already = agents.filter { $0.state == .loaded && $0.chamber == chamber }.count
        var capacity = state.capacityPerChamber - already
        guard capacity > 0 else { return }
        // Nearest queued agents to the entrance board first; giants board alone.
        let entrancePoint = CGPoint(x: doorCenter.x, y: doorCenter.y + doorRadius * 0.95)
        let waiting = agents.indices
            .filter { agents[$0].state == .queue }
            .sorted { hypot(agents[$0].pos.x - entrancePoint.x, agents[$0].pos.y - entrancePoint.y)
                    < hypot(agents[$1].pos.x - entrancePoint.x, agents[$1].pos.y - entrancePoint.y) }
        var slot = already
        for idx in waiting {
            if capacity <= 0 { break }
            if agents[idx].kind == .giant, already > 0 { continue }
            agents[idx].state = .loaded
            agents[idx].chamber = chamber
            agents[idx].slot = slot
            slot += 1
            capacity -= agents[idx].kind == .giant ? 99 : 1
        }
    }

    private func unloadChamber(_ chamber: Int) {
        let speed = abs(angularVelocity)
        for idx in agents.indices where agents[idx].state == .loaded && agents[idx].chamber == chamber {
            let kind = agents[idx].kind
            if speed > state.flingThreshold, kind != .giant {
                // Fling!
                combo += 1
                comboTimer = 2.6
                state.bestCombo = max(state.bestCombo, combo)
                state.totalFlings += state.batchSize
                onlookerBonus = min(100, onlookerBonus + 4)
                let bonus = state.flingBonus(combo: combo) * kind.payMultiplier
                    * (state.contractActive("handsOn") ? 1.5 : 1)
                state.rings += bonus * state.batchSize
                state.totalEarned += bonus * state.batchSize
                agents[idx].state = .flying
                let a = angle + Double(chamber) * Double.pi / 2 + Double.pi / 4
                let tangent = CGVector(dx: CGFloat(-sin(a)), dy: CGFloat(cos(a) * 0.78))
                let power = CGFloat(speed) * 46
                agents[idx].velocity = CGVector(dx: tangent.dx * power + CGFloat.random(in: -40...40),
                                                dy: tangent.dy * power - 190)
                addFloat(at: agents[idx].pos, text: "Fling ×\(combo)")
                feedback(fling: true)
            } else {
                let visitors = state.batchSize * (kind == .giant ? 40 : 1)
                let earned = state.admit(visitors: visitors) * kind.payMultiplier
                if kind.payMultiplier > 1 {
                    state.rings += earned - visitors * state.admissionFee
                    state.totalEarned += earned - visitors * state.admissionFee
                }
                agents[idx].state = .exiting
                agents[idx].pos = CGPoint(x: doorCenter.x + CGFloat.random(in: -24...24),
                                          y: doorCenter.y - doorRadius * 0.92)
                addFloat(at: agents[idx].pos, text: "+◎\(Format.number(earned))")
                if kind == .giant { showToast(t("Giant guest pays up!", "العملاق دفع مبلغًا كبيرًا!")) }
            }
        }
        if state.branchComplete, !state.endingSeen {
            state.endingSeen = true
            showToast(t("All of humanity is in!", "دخلت البشرية كلها!"))
        }
    }

    private func addFloat(at pos: CGPoint, text: String) {
        guard floatTexts.count < 14 else { return }
        floatTexts.append(FloatText(pos: pos, text: text))
    }

    func addGulp(_ amount: Double) {
        gulp += amount * (state.hasPerk("gulpMaster") ? 2 : 1)
        if gulp >= 1 {
            gulp = 0
            state.drawTickets += 1
            // Gulp: the door swallows everyone waiting, with a bonus.
            let waiting = agents.indices.filter { agents[$0].state == .queue }
            var total: Double = 0
            for idx in waiting {
                total += state.admit(visitors: state.batchSize) * 1.5
                agents[idx].state = .exiting
                agents[idx].pos = CGPoint(x: doorCenter.x + CGFloat.random(in: -30...30),
                                          y: doorCenter.y - doorRadius * 0.9)
            }
            showToast(t("Gulp! +◎\(Format.number(total)) · Prize ticket earned",
                        "بلع! +◎\(Format.number(total)) · حصلت على تذكرة سحب"))
            feedback(fling: true)
        }
    }

    // MARK: Agents movement
    private func updateAgents(dt: Double) {
        let entrance = CGPoint(x: doorCenter.x, y: doorCenter.y + doorRadius * 1.12)
        let queueList = agents.indices.filter { agents[$0].state == .queue }
        var queueRank: [Int: Int] = [:]
        for (rank, idx) in queueList.enumerated() { queueRank[idx] = rank }

        for idx in agents.indices {
            agents[idx].phase += dt * 9
            switch agents[idx].state {
            case .queue:
                let rank = queueRank[idx] ?? 0
                let col = rank % 7, row = rank / 7
                let target = CGPoint(x: entrance.x + CGFloat(col - 3) * 17 + CGFloat(row % 2) * 8,
                                     y: entrance.y + CGFloat(row) * 19)
                move(&agents[idx], toward: target, speed: agents[idx].kind == .giant ? 34 : 74, dt: dt)
            case .loaded:
                let a = angle + Double(agents[idx].chamber) * Double.pi / 2 + Double.pi / 4
                    + Double(agents[idx].slot % 3 - 1) * 0.16
                let r = doorRadius * (0.58 + 0.13 * CGFloat(agents[idx].slot / 3))
                agents[idx].pos = CGPoint(x: doorCenter.x + CGFloat(cos(a)) * r,
                                          y: doorCenter.y + CGFloat(sin(a)) * r * 0.78)
                agents[idx].rotation = 0
            case .exiting:
                let target = CGPoint(x: agents[idx].pos.x < doorCenter.x ? -30 : playSize.width + 30,
                                     y: playSize.height * 0.10)
                move(&agents[idx], toward: target, speed: 92, dt: dt)
            case .flying:
                agents[idx].velocity.dy += CGFloat(dt * 620)
                agents[idx].pos.x += agents[idx].velocity.dx * CGFloat(dt)
                agents[idx].pos.y += agents[idx].velocity.dy * CGFloat(dt)
                agents[idx].rotation += dt * 9
                // Pop balloons on contact.
                for b in balloons where hypot(b.pos.x - agents[idx].pos.x, b.pos.y - agents[idx].pos.y) < 34 {
                    popBalloon(b.id)
                }
                if agents[idx].pos.y > playSize.height * 0.86, agents[idx].velocity.dy > 0 {
                    agents[idx].pos.y = playSize.height * 0.86
                    agents[idx].state = .landed
                    agents[idx].landedTimer = 0.9
                    agents[idx].rotation = 0
                }
                if agents[idx].pos.x < -40 { agents[idx].pos.x = -40; agents[idx].velocity.dx = abs(agents[idx].velocity.dx) * 0.5 }
                if agents[idx].pos.x > playSize.width + 40 { agents[idx].pos.x = playSize.width + 40; agents[idx].velocity.dx = -abs(agents[idx].velocity.dx) * 0.5 }
            case .landed:
                agents[idx].landedTimer -= dt
                if agents[idx].landedTimer <= 0 { agents[idx].state = .queue } // get up, rejoin line
            }
        }
        agents.removeAll { $0.state == .exiting && ($0.pos.x < -24 || $0.pos.x > playSize.width + 24) }
    }

    private func move(_ agent: inout Agent, toward target: CGPoint, speed: Double, dt: Double) {
        let dx = target.x - agent.pos.x, dy = target.y - agent.pos.y
        let dist = hypot(dx, dy)
        guard dist > 2 else { return }
        let step = min(dist, CGFloat(speed * dt))
        agent.pos.x += dx / dist * step
        agent.pos.y += dy / dist * step
    }

    // MARK: Vehicles & balloons
    private func updateVehicles(dt: Double) {
        for route in 1...3 where state.routeLevel(route) > 0 {
            vehicleTimers[route, default: 10] -= dt
            if vehicleTimers[route, default: 10] <= 0 {
                vehicleTimers[route] = max(5, 26 - Double(state.routeLevel(route)) * 2.2)
                let y: CGFloat = route == 3 ? playSize.height * 0.16 : playSize.height * 0.90
                vehicles.append(Vehicle(kind: route,
                                        pos: CGPoint(x: -90, y: y),
                                        speed: route == 3 ? 210 : 130))
            }
        }
        for idx in vehicles.indices {
            vehicles[idx].pos.x += CGFloat(vehicles[idx].speed * dt)
            if !vehicles[idx].dropped, vehicles[idx].pos.x > playSize.width * 0.42 {
                vehicles[idx].dropped = true
                let group = min(14, 4 + state.routeLevel(vehicles[idx].kind) * 2)
                for _ in 0..<group {
                    spawnAgent(from: CGPoint(x: vehicles[idx].pos.x + CGFloat.random(in: -36...36),
                                             y: vehicles[idx].kind == 3 ? playSize.height * 0.30 : playSize.height * 0.86))
                }
            }
        }
        vehicles.removeAll { $0.pos.x > playSize.width + 110 }
    }

    private func updateBalloons(dt: Double) {
        if state.promotionLevel >= 3 {
            balloonTimer -= dt
            if balloonTimer <= 0 {
                balloonTimer = state.contractActive("balloonFleet") ? 16 : 38
                balloons.append(Balloon(pos: CGPoint(x: -30, y: playSize.height * CGFloat(Double.random(in: 0.18...0.34)))))
            }
        }
        for idx in balloons.indices {
            balloons[idx].age += dt
            balloons[idx].pos.x += CGFloat(dt * 42)
            balloons[idx].pos.y += CGFloat(sin(balloons[idx].age * 2.2) * dt * 16)
            if state.hasPerk("adDrone"), balloons[idx].age > 2.4 {
                popBalloon(balloons[idx].id)
            }
        }
        balloons.removeAll { $0.pos.x > playSize.width + 40 }
    }

    func popBalloon(_ id: UUID) {
        guard let balloon = balloons.first(where: { $0.id == id }) else { return }
        balloons.removeAll { $0.id == id }
        let bonus = max(10, state.admissionFee * state.batchSize * 12)
        state.rings += bonus
        state.totalEarned += bonus
        for _ in 0..<8 { spawnAgent() }
        addFloat(at: balloon.pos, text: "+◎\(Format.number(bonus))")
        showToast(t("Ad balloon popped — guest rush!", "انفجر بالون الإعلان — اندفاع زوار!"))
        feedback(fling: false)
    }

    // MARK: Drag / crank
    func dragChanged(location: CGPoint) {
        if !isDragging {
            // Balloon tap takes priority.
            if let balloon = balloons.first(where: { hypot($0.pos.x - location.x, $0.pos.y - location.y) < 40 }) {
                popBalloon(balloon.id)
                return
            }
            isDragging = true
            dragMoved = 0
            lastDragAngle = nil
            lastDragTime = nil
            if !state.seenIntro { state.seenIntro = true; toast = nil }
        }
        let a = atan2(Double(location.y - doorCenter.y), Double(location.x - doorCenter.x))
        dragAngle = a
        let now = Date()
        if let last = lastDragAngle, let lastTime = lastDragTime {
            var delta = a - last
            while delta > Double.pi { delta -= 2 * Double.pi }
            while delta < -Double.pi { delta += 2 * Double.pi }
            let dt = max(0.008, now.timeIntervalSince(lastTime))
            // Crank ratio: several hand turns per door turn, fewer with better gears.
            // Scaled for touch so the door still feels alive on a phone.
            let divisor = max(0.55, state.crankTurnsPerDoorTurn / 2.6)
            let doorDelta = delta / divisor
            let previous = angle
            angle += doorDelta
            handleChamberCrossings(from: previous, to: angle)
            let instant = doorDelta / dt
            angularVelocity = angularVelocity * 0.55 + instant * 0.45
            angularVelocity = min(state.maxAngularVelocity, max(-state.maxAngularVelocity, angularVelocity))
            dragMoved += abs(delta)
            state.crankTurnsTotal += abs(delta) / (2 * Double.pi)
            addGulp(abs(delta) / (2 * Double.pi) * 0.16)
        }
        lastDragAngle = a
        lastDragTime = now
    }

    func dragEnded() {
        isDragging = false
        lastDragAngle = nil
        lastDragTime = nil
        save()
    }

    // MARK: Actions
    func buy(_ upgrade: Upgrade) {
        if state.buy(upgrade) {
            feedback(fling: false)
            save()
        }
    }
    func buyRoute(_ route: Int) {
        if state.buyRoute(route) {
            feedback(fling: false)
            save()
        }
    }
    func toggleAdminSkip(_ upgrade: Upgrade) {
        if let i = state.adminSkipped.firstIndex(of: upgrade.rawValue) {
            state.adminSkipped.remove(at: i)
        } else {
            state.adminSkipped.append(upgrade.rawValue)
        }
        save()
    }

    func feedback(fling: Bool) {
        if state.hapticsOn {
            UIImpactFeedbackGenerator(style: fling ? .medium : .light).impactOccurred()
        }
        if state.soundOn {
            AudioServicesPlaySystemSound(fling ? 1057 : 1104)
        }
    }
}

// MARK: - Palette (black & white only, light/dark themes)

struct Palette {
    let bg: Color
    let ink: Color
    let paper: Color
    let gray: Color
    let midGray: Color
    let soft: Color
    init(state: GameState) {
        if state.darkTheme {
            bg = Color(white: 0.07)
            ink = Color(white: 0.96)
            paper = Color(white: 0.13)
            gray = Color(white: 0.62)
            midGray = Color(white: 0.38)
            soft = Color(white: 0.20)
        } else {
            bg = Color(white: state.whiteBrightness)
            ink = Color(white: 0.05)
            paper = Color(white: 0.985)
            gray = Color(white: 0.42)
            midGray = Color(white: 0.72)
            soft = Color(white: 0.88)
        }
    }
}

// MARK: - Main view

struct ContentView: View {
    @StateObject private var vm = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let pal = Palette(state: vm.state)
        GeometryReader { geo in
            ZStack {
                pal.bg.ignoresSafeArea()
                Canvas { context, size in
                    GameRenderer.draw(context: &context, size: size, vm: vm, pal: pal)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { vm.dragChanged(location: $0.location) }
                        .onEnded { _ in vm.dragEnded() }
                )
                .onAppear { vm.playSize = geo.size }
                .onChange(of: geo.size) { _, newSize in vm.playSize = newSize }

                VStack(spacing: 0) {
                    hud(pal: pal)
                    Spacer()
                    overlays(pal: pal)
                    if let selected = vm.selected {
                        UpgradeCard(vm: vm, upgrade: selected, pal: pal)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 8)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else if vm.showRoutes {
                        RoutesCard(vm: vm, pal: pal)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 8)
                    }
                    upgradeBar(pal: pal)
                        .padding(.bottom, 10)
                }
                .padding(.top, 6)
            }
        }
        .environment(\.layoutDirection, vm.ar ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $vm.showMenu) { MenuView(vm: vm) }
        .fullScreenCover(isPresented: $vm.showOrbital) { OrbitalView(vm: vm) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { vm.save() }
        }
        .statusBarHidden(false)
    }

    private func hud(pal: Palette) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("◎ \(Format.number(vm.state.rings))")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                HStack(spacing: 4) {
                    Image(systemName: "person.2.fill").font(.system(size: 11))
                    Text("\(vm.t("Visitors", "الزوار")) \(Format.number(Double(vm.queueAgents.count) * vm.state.batchSize))")
                        .font(.system(size: 12, weight: .medium))
                }
                Text(stageName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(pal.gray)
                if vm.state.spinEnergy > 0 || vm.state.rebirths > 0 {
                    Text("✦ \(Format.number(vm.state.spinEnergy)) \(vm.t("Spin Energy", "طاقة الدوران"))")
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(vm.t("Admitted", "تم إدخال"))
                    .font(.system(size: 13, weight: .medium))
                Text("\(Format.percent(vm.state.admittedPercent)) \(vm.t("of humanity", "من البشرية"))")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Text("\(Format.number(vm.state.totalAdmitted)) / 8.2B")
                    .font(.system(size: 11))
                    .foregroundStyle(pal.gray)
                HStack(spacing: 8) {
                    if vm.state.drawTickets > 0 {
                        Button {
                            vm.showMenu = true
                        } label: {
                            Label("\(vm.state.drawTickets)", systemImage: "ticket.fill")
                                .font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(pal.ink, in: Capsule())
                                .foregroundStyle(pal.paper)
                        }
                    }
                    Button {
                        vm.showMenu = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 15, weight: .bold))
                            .frame(width: 34, height: 34)
                            .background(pal.paper, in: Circle())
                            .overlay(Circle().stroke(pal.ink, lineWidth: 1.2))
                            .foregroundStyle(pal.ink)
                    }
                }
            }
        }
        .foregroundStyle(pal.ink)
        .padding(.horizontal, 16)
    }

    private var stageName: String {
        let branch = vm.state.branch > 1 ? " · \(vm.t("Branch", "فرع")) \(vm.state.branch) · \(vm.ar ? vm.state.site.nameAR : vm.state.site.nameEN)" : ""
        switch vm.state.stage {
        case .cornerShop: return vm.t("Corner Shop", "محل الحي") + branch
        case .store: return vm.t("Department Store", "المتجر الكبير") + branch
        case .mall: return vm.t("Shopping Mall", "المول") + branch
        case .tower: return vm.t("Headquarters Tower", "برج الإدارة") + branch
        }
    }

    @ViewBuilder
    private func overlays(pal: Palette) -> some View {
        VStack(spacing: 6) {
            if vm.combo >= 2 {
                VStack(spacing: 3) {
                    Text("Fling ×\(vm.combo)")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 4)
                        .background(pal.paper, in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(pal.ink, lineWidth: 1.4))
                    ProgressView(value: max(0, vm.comboTimer), total: 2.6)
                        .frame(width: 92)
                        .tint(pal.ink)
                }
                .foregroundStyle(pal.ink)
            }
            if vm.rushRemaining > 0 {
                Text("\(vm.t("Rush Hour", "ساعة الذروة")) · \(Int(vm.rushRemaining))s")
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .background(pal.ink, in: Capsule())
                    .foregroundStyle(pal.paper)
            }
            HStack(spacing: 8) {
                if vm.onlookerBonus >= 1 {
                    pill("\(vm.t("Onlookers · walk-ins", "المتفرجون · زوار")) +\(Int(vm.onlookerBonus))%", pal: pal)
                }
                if vm.needVisitors {
                    pill(vm.t("Need visitors", "نحتاج زوارًا"), pal: pal)
                }
                if vm.isDragging {
                    Text("\(Int(vm.state.crankTurnsPerDoorTurn)) : 1")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(pal.ink, in: Capsule())
                        .foregroundStyle(pal.paper)
                }
            }
            // Gulp meter
            HStack(spacing: 6) {
                Text("Gulp").font(.system(size: 11, weight: .bold))
                ProgressView(value: vm.gulp, total: 1)
                    .frame(width: 110)
                    .tint(pal.ink)
            }
            .foregroundStyle(pal.ink)
            .opacity(vm.gulp > 0.02 ? 1 : 0.45)
            if let toast = vm.toast {
                Text(toast)
                    .font(.system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(pal.paper, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(pal.ink, lineWidth: 1.2))
                    .foregroundStyle(pal.ink)
                    .padding(.horizontal, 24)
            } else if vm.state.totalAdmitted < 5 {
                pill(vm.t("Hold and move in a circle", "اضغط وحرّك إصبعك بحركة دائرية"), pal: pal)
            }
        }
        .padding(.bottom, 8)
        .allowsHitTesting(false)
    }

    private func pill(_ text: String, pal: Palette) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .padding(.horizontal, 11).padding(.vertical, 4)
            .background(pal.paper, in: Capsule())
            .overlay(Capsule().stroke(pal.ink, lineWidth: 1.1))
            .foregroundStyle(pal.ink)
    }

    private func upgradeBar(pal: Palette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(Array(vm.unlockedUpgrades.enumerated()), id: \.element) { index, upgrade in
                    upgradeButton(upgrade, number: index + 1, pal: pal)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(pal.paper.opacity(0.94), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(pal.ink, lineWidth: 1.3))
        .padding(.horizontal, 14)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func upgradeButton(_ upgrade: Upgrade, number: Int, pal: Palette) -> some View {
        let affordable = vm.state.canAfford(upgrade)
        let isSelected = vm.selected == upgrade || (upgrade == .promotion && vm.showRoutes)
        return VStack(spacing: 3) {
            ZStack(alignment: .bottomLeading) {
                Circle()
                    .fill(affordable ? pal.ink : pal.paper)
                    .frame(width: 52, height: 52)
                    .overlay(Circle().stroke(pal.ink, lineWidth: isSelected ? 3 : 1.6))
                Image(systemName: upgrade.symbol)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(affordable ? pal.paper : pal.ink)
                    .frame(width: 52, height: 52)
                Text("\(number)")
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 16, height: 16)
                    .background(pal.paper, in: Circle())
                    .overlay(Circle().stroke(pal.ink, lineWidth: 1))
                    .foregroundStyle(pal.ink)
                    .offset(x: -3, y: 3)
                if vm.state.adminSkipped.contains(upgrade.rawValue) {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(pal.ink)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
            Text("◎ \(Format.number(vm.state.cost(of: upgrade)))")
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(affordable ? pal.ink : pal.gray)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(duration: 0.28)) {
                if upgrade == .promotion, vm.state.routeUnlocked(1) {
                    vm.showRoutes.toggle()
                    vm.selected = nil
                } else if vm.selected == upgrade {
                    vm.selected = nil
                } else {
                    vm.selected = upgrade
                    vm.showRoutes = false
                }
            }
        }
        .onLongPressGesture {
            vm.toggleAdminSkip(upgrade)
            vm.showToast(vm.t("Admin Team skip toggled", "تبدّل تخطي الفريق الإداري"))
        }
    }
}

// MARK: - Upgrade cards (same layout as the reference: title, Lv, description, before -> after, cost, buy pill)

struct UpgradeCard: View {
    @ObservedObject var vm: GameViewModel
    let upgrade: Upgrade
    let pal: Palette

    private var level: Int { vm.state.level(of: upgrade) }
    private var maxLevel: Int { upgrade.maxLevel }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.system(size: 17, weight: .bold))
                Spacer()
                Text("Lv.\(displayLevel) / \(maxLevel)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(pal.gray)
            }
            Text(desc).font(.system(size: 13)).foregroundStyle(pal.gray)
            Divider().overlay(pal.ink)
            Text(currentLine).font(.system(size: 13)).foregroundStyle(pal.gray)
            if level < maxLevel {
                Text("→  \(nextLine)").font(.system(size: 13.5, weight: .semibold))
            } else {
                Text(vm.t("Max level", "أعلى مستوى")).font(.system(size: 13.5, weight: .semibold))
            }
            HStack {
                if level < maxLevel {
                    Text("◎ \(Format.number(vm.state.cost(of: upgrade)))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                Spacer()
                if upgrade == .automaticDrive, level > 0 {
                    Button(vm.state.automaticDriveOn ? vm.t("Turn off", "إيقاف") : vm.t("Turn on", "تشغيل")) {
                        vm.state.automaticDriveOn.toggle()
                        vm.save()
                    }
                    .font(.system(size: 13, weight: .bold))
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(pal.paper, in: Capsule())
                    .overlay(Capsule().stroke(pal.ink, lineWidth: 1.3))
                    .foregroundStyle(pal.ink)
                }
                if level < maxLevel {
                    Button(vm.t("Tap to buy", "اضغط للشراء")) { vm.buy(upgrade) }
                        .font(.system(size: 13.5, weight: .bold))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(vm.state.canAfford(upgrade) ? pal.ink : pal.midGray, in: Capsule())
                        .foregroundStyle(pal.paper)
                        .disabled(!vm.state.canAfford(upgrade))
                }
            }
        }
        .foregroundStyle(pal.ink)
        .padding(14)
        .background(pal.paper, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(pal.ink, lineWidth: 1.4))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }

    private var displayLevel: Int { upgrade == .promotion ? level + 1 : level }

    private var title: String {
        switch upgrade {
        case .promotion: return vm.t("Promotion", "الترويج")
        case .gear: return vm.t("Gear Replacement", "استبدال التروس")
        case .automaticDrive: return vm.t("Automatic Drive", "المحرك التلقائي")
        case .blade: return vm.t("Blade Replacement", "استبدال الشفرات")
        case .expansion: return vm.t("Door Expansion", "توسيع الباب")
        case .admissionFee: return vm.t("Admission Fee", "رسوم الدخول")
        case .flywheel: return vm.t("Flywheel", "الحدافة")
        case .groupAdmission: return vm.t("Group Admission", "دخول المجموعات")
        }
    }
    private var desc: String {
        switch upgrade {
        case .promotion: return vm.t("More visitors arrive more often and in larger groups.", "زوار أكثر يصلون بوتيرة أعلى وبمجموعات أكبر.")
        case .gear: return vm.t("The door turns farther with the same crank movement.", "يدور الباب أكثر بنفس حركة التدوير.")
        case .automaticDrive: return vm.t("A motor turns the door for you, even while you rest.", "محرك يدوّر الباب عنك حتى وأنت مرتاح.")
        case .blade: return vm.t("New blade shapes handle the crowd in new ways.", "أشكال شفرات جديدة تتعامل مع الحشود بطرق جديدة.")
        case .expansion: return vm.t("A bigger door swallows a bigger crowd.", "باب أكبر يبتلع حشدًا أكبر.")
        case .admissionFee: return vm.t("Every visitor pays more at the door.", "كل زائر يدفع أكثر عند الباب.")
        case .flywheel: return vm.t("Hand force builds up and keeps the door turning longer.", "قوة يدك تتراكم وتبقي الباب يدور أطول.")
        case .groupAdmission: return vm.t("Each compartment takes more people at once.", "كل حجرة تستقبل أشخاصًا أكثر دفعة واحدة.")
        }
    }
    private var promotionTiers: [String] {
        ["Sidewalk Sign", "Flyers", "Local Ads", "Bus Stop Ads", "Radio Spot", "Billboard",
         "Social Campaign", "TV Spot", "City Festival", "Stadium Screen", "National Campaign",
         "Sky Writing", "Blimp Ads", "Moon Billboard", "Orbital Ads", "Galaxy Broadcast",
         "Time-Slot Ads", "Dream Ads", "Universal Signal", "Everywhere"]
    }
    private func bladeName(_ lvl: Int) -> String {
        [vm.t("Straight Blades", "شفرات مستقيمة"), vm.t("Scoops", "مغارف"),
         vm.t("Impellers", "دافعات"), vm.t("Spiral Blades", "شفرات حلزونية"),
         vm.t("Turbines", "توربينات")][min(lvl, 4)]
    }
    private var currentLine: String {
        switch upgrade {
        case .promotion:
            return "\(promotionTiers[min(level, 19)]) — \(Format.number(vm.state.arrivalPerMinute))/min"
        case .gear:
            return vm.t("Crank turns per door turn: \(Int(vm.state.crankTurnsPerDoorTurn))",
                        "لفات اليد لكل لفة باب: \(Int(vm.state.crankTurnsPerDoorTurn))")
        case .automaticDrive:
            return level == 0 ? vm.t("No motor yet", "لا محرك بعد")
                : vm.t("Motor speed: \(Format.rate(vm.state.automaticSpeed)) rad/s", "سرعة المحرك: \(Format.rate(vm.state.automaticSpeed))")
        case .blade:
            return "\(bladeName(level)) · \(vm.t("capacity", "السعة")) \(vm.state.capacityPerChamber)"
        case .expansion:
            return vm.t("Door size ×\(Format.rate(vm.state.doorScale))", "حجم الباب ×\(Format.rate(vm.state.doorScale))")
        case .admissionFee:
            return vm.t("Fee: ◎\(Format.number(vm.state.admissionFee)) per visitor", "الرسوم: ◎\(Format.number(vm.state.admissionFee)) لكل زائر")
        case .flywheel:
            return vm.t("Momentum Lv.\(level)", "القصور مستوى \(level)")
        case .groupAdmission:
            return vm.t("Per compartment: \(vm.state.capacityPerChamber) people", "لكل حجرة: \(vm.state.capacityPerChamber) أشخاص")
        }
    }
    private var nextLine: String {
        switch upgrade {
        case .promotion:
            let nextRate = 12.0 * pow(1.71, Double(level + 1))
            return "\(promotionTiers[min(level + 1, 19)]) — \(Format.number(nextRate))/min · \(vm.t("groups of", "مجموعات من")) \(level + 2)"
        case .gear:
            return vm.t("Crank turns per door turn: \(max(1, Int(vm.state.crankTurnsPerDoorTurn) - 1)) · Hand speed limit +5%",
                        "لفات اليد لكل لفة باب: \(max(1, Int(vm.state.crankTurnsPerDoorTurn) - 1)) · حد سرعة اليد +5%")
        case .automaticDrive:
            return vm.t("Motor speed: \(Format.rate(1.1 + Double(level + 1) * 0.38)) rad/s", "سرعة المحرك أعلى")
        case .blade:
            return bladeName(level + 1)
        case .expansion:
            return vm.t("Door size ×\(Format.rate(min(1.72, 1.0 + Double(level + 1) * 0.06)))", "باب أكبر")
        case .admissionFee:
            return vm.t("Fee: ◎\(Format.number(pow(1.55, Double(level + 1)) * vm.state.feeMultiplier)) per visitor", "رسوم أعلى")
        case .flywheel:
            return vm.t("Momentum lasts longer", "قصور يدوم أطول")
        case .groupAdmission:
            return vm.t("Per compartment: \(vm.state.capacityPerChamber + 1) people", "لكل حجرة: \(vm.state.capacityPerChamber + 1)")
        }
    }
}

struct RoutesCard: View {
    @ObservedObject var vm: GameViewModel
    let pal: Palette
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(vm.t("Guest Routes", "مسارات الزوار")).font(.system(size: 17, weight: .bold))
                Spacer()
                Text("Promotion").font(.system(size: 12)).foregroundStyle(pal.gray)
            }
            Divider().overlay(pal.ink)
            ForEach(0..<4, id: \.self) { route in
                HStack(spacing: 10) {
                    Image(systemName: ["figure.walk", "bus.fill", "tram.fill", "airplane"][route])
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(routeName(route)).font(.system(size: 14, weight: .semibold))
                        Text("Lv.\(vm.state.routeLevel(route))").font(.system(size: 11.5)).foregroundStyle(pal.gray)
                    }
                    Spacer()
                    if vm.state.routeUnlocked(route) {
                        Button("◎ \(Format.number(vm.state.routeCost(route)))") { vm.buyRoute(route) }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background(vm.state.rings >= vm.state.routeCost(route) ? pal.ink : pal.midGray, in: Capsule())
                            .foregroundStyle(pal.paper)
                            .disabled(vm.state.rings < vm.state.routeCost(route))
                    } else {
                        Text(vm.t("Locked", "مقفل")).font(.system(size: 12, weight: .semibold)).foregroundStyle(pal.gray)
                    }
                }
            }
        }
        .foregroundStyle(pal.ink)
        .padding(14)
        .background(pal.paper, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(pal.ink, lineWidth: 1.4))
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }
    private func routeName(_ route: Int) -> String {
        switch (vm.state.site, route) {
        case (_, 0): return vm.t("Walk-ins", "المشاة")
        case (.seaside, 1): return vm.t("Water Taxis", "تاكسي مائي")
        case (.seaside, 2): return vm.t("Landing Ships", "سفن إنزال")
        case (.seaside, 3): return vm.t("Cruise Ships", "سفن سياحية")
        case (.luxury, 1): return vm.t("Sedans", "سيارات فاخرة")
        case (.luxury, 2): return vm.t("Coaches", "حافلات فاخرة")
        case (.luxury, 3): return vm.t("VIP Motorcades", "مواكب كبار الشخصيات")
        case (.airport, 1): return vm.t("Fighter Jets", "طائرات مقاتلة")
        case (.airport, 2): return vm.t("Airliners", "طائرات ركاب")
        case (.airport, 3): return vm.t("Jumbos", "طائرات عملاقة")
        case (_, 1): return vm.t("Buses", "الباصات")
        case (_, 2): return vm.t("Trains / Subway", "القطارات / المترو")
        default: return vm.t("Planes", "الطائرات")
        }
    }
}

// MARK: - Company paper / menu

struct MenuView: View {
    @ObservedObject var vm: GameViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @State private var confirmReopen = false
    @State private var prizeText: String? = nil
    @State private var chosenSite: BranchSite = .seaside

    var body: some View {
        let pal = Palette(state: vm.state)
        NavigationStack {
            List {
                Section(vm.t("Company Paper", "ورقة الشركة")) {
                    row(vm.t("Branch", "الفرع"), "\(vm.state.branch) · \(vm.ar ? vm.state.site.nameAR : vm.state.site.nameEN)")
                    row(vm.t("Admitted", "تم إدخال"), "\(Format.number(vm.state.totalAdmitted)) (\(Format.percent(vm.state.admittedPercent)))")
                    row(vm.t("Rings earned", "الحلقات المكتسبة"), "◎ \(Format.number(vm.state.totalEarned))")
                    row(vm.t("Best Fling combo", "أفضل كومبو قذف"), "×\(vm.state.bestCombo)")
                    row(vm.t("Reopenings", "مرات إعادة الافتتاح"), "\(vm.state.rebirths)")
                    row(vm.t("Spin Energy", "طاقة الدوران"), "✦ \(Format.number(vm.state.spinEnergy))")
                    row(vm.t("Franchise points", "نقاط الامتياز"), "\(vm.state.franchisePoints)")
                    if vm.state.branchComplete {
                        Text(vm.t("All of humanity is in. The record stands. Choose the next branch site and keep turning.",
                                  "دخلت البشرية كلها. اختر موقع الفرع التالي وواصل الدوران."))
                            .font(.system(size: 13, weight: .semibold))
                    }
                }

                if vm.state.drawTickets > 0 {
                    Section(vm.t("Grand Opening Prize Draw", "سحب جوائز الافتتاح الكبير")) {
                        Button("\(vm.t("Use a draw ticket", "استخدم تذكرة سحب")) (\(vm.state.drawTickets))") {
                            drawPrize()
                        }
                        if let prizeText { Text(prizeText).font(.system(size: 14, weight: .bold)) }
                    }
                }

                Section(vm.t("Reopen the Company", "إعادة افتتاح الشركة")) {
                    Text(vm.t("Reset this run and collect Spin Energy for permanent perks. Pending: ✦\(Format.number(vm.state.pendingSpinEnergy)) (needs 1,000 admitted).",
                              "صفّر هذه الجولة واجمع طاقة الدوران لمزايا دائمة. المتاح: ✦\(Format.number(vm.state.pendingSpinEnergy))"))
                        .font(.system(size: 13))
                    if vm.state.branchComplete {
                        Picker(vm.t("Next branch site", "موقع الفرع التالي"), selection: $chosenSite) {
                            ForEach([BranchSite.seaside, .luxury, .airport], id: \.self) { site in
                                Text(vm.ar ? site.nameAR : site.nameEN).tag(site)
                            }
                        }
                        Text(chosenSite.descEN).font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                    Button(vm.t("Reopen", "إعادة الافتتاح")) { confirmReopen = true }
                        .disabled(!vm.state.canReopen)
                }

                ForEach(PerkCatalog.groups, id: \.self) { group in
                    Section("\(vm.t("Spin Energy Shop", "متجر طاقة الدوران")) · \(group)") {
                        ForEach(PerkCatalog.all.filter { $0.group == group }) { perk in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(vm.ar ? perk.nameAR : perk.nameEN).font(.system(size: 14.5, weight: .semibold))
                                    Text(perk.descEN).font(.system(size: 12)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if vm.state.ownedPerks.contains(perk.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                } else {
                                    Button("✦ \(Format.number(perk.cost))") {
                                        if vm.state.buyPerk(perk) { vm.save() }
                                    }
                                    .disabled(vm.state.spinEnergy < perk.cost)
                                }
                            }
                        }
                    }
                }

                Section(vm.t("Franchise Contracts", "عقود الامتياز")) {
                    Text(vm.t("Earn 1 franchise point per completed branch. Owned contracts can be switched on or off.",
                              "اكسب نقطة امتياز لكل فرع مكتمل. العقود المملوكة يمكن تشغيلها أو إيقافها."))
                        .font(.system(size: 12.5)).foregroundStyle(.secondary)
                    ForEach(ContractCatalog.all) { contract in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(contract.nameEN).font(.system(size: 14.5, weight: .semibold))
                                Text(contract.descEN).font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if vm.state.ownedContracts.contains(contract.id) {
                                Toggle("", isOn: Binding(
                                    get: { vm.state.activeContracts.contains(contract.id) },
                                    set: { _ in vm.state.toggleContract(contract.id); vm.save() }
                                )).labelsHidden()
                            } else {
                                Button(vm.t("Sign · 1 pt", "وقّع · نقطة")) {
                                    if vm.state.signContract(contract) { vm.save() }
                                }
                                .disabled(vm.state.franchisePoints < 1)
                            }
                        }
                    }
                }

                Section(vm.t("Side Story", "القصة الجانبية")) {
                    Button(vm.t("Orbital Gate", "البوابة المدارية")) {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { vm.showOrbital = true }
                    }
                    row(vm.t("Ships launched", "السفن المنطلقة"), "\(vm.state.orbitalShips)")
                    row(vm.t("Star chart", "خريطة النجوم"), "\(vm.state.orbitalStars) / 33")
                }

                Section(vm.t("Collections", "المجموعات")) {
                    ForEach(GuestKind.allCases, id: \.self) { kind in
                        HStack {
                            Text(kind.nameEN)
                            Spacer()
                            Image(systemName: vm.state.seenGuests.contains(kind.rawValue) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(vm.state.seenGuests.contains(kind.rawValue) ? pal.ink : pal.midGray)
                        }
                    }
                }

                Section(vm.t("Achievements", "الإنجازات")) {
                    ForEach(vm.state.achievements) { achievement in
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(achievement.nameEN).font(.system(size: 14, weight: .semibold))
                                Text(achievement.descEN).font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: achievement.unlocked ? "trophy.fill" : "trophy")
                                .foregroundStyle(achievement.unlocked ? pal.ink : pal.midGray)
                        }
                    }
                }

                Section(vm.t("Settings", "الإعدادات")) {
                    Toggle(vm.t("Arabic language", "اللغة العربية"), isOn: binding(\.languageArabic))
                    Toggle(vm.t("Dark theme", "الثيم الداكن"), isOn: binding(\.darkTheme))
                    Toggle(vm.t("Sound", "الصوت"), isOn: binding(\.soundOn))
                    Toggle(vm.t("Haptics", "الاهتزاز"), isOn: binding(\.hapticsOn))
                    Toggle(vm.t("Hold to turn (rotation assist)", "اضغط مطولًا للتدوير"), isOn: binding(\.holdToTurn))
                    if vm.state.hasPerk("adminTeam") {
                        Toggle(vm.t("Admin Team auto-buy", "شراء تلقائي للفريق الإداري"), isOn: binding(\.adminTeamOn))
                    }
                    VStack(alignment: .leading) {
                        Text(vm.t("White brightness", "سطوع الأبيض")).font(.system(size: 14))
                        Slider(value: Binding(get: { vm.state.whiteBrightness },
                                              set: { vm.state.whiteBrightness = $0; vm.save() }),
                               in: 0.78...1.0)
                    }
                    Picker(vm.t("Crowd limit", "حد الحشود"), selection: Binding(
                        get: { vm.state.crowdLimit },
                        set: { vm.state.crowdLimit = $0; vm.save() }
                    )) {
                        Text("60").tag(60)
                        Text("120").tag(120)
                        Text("240").tag(240)
                        Text("480").tag(480)
                    }
                    Button(vm.t("Reset everything", "تصفير كل شيء"), role: .destructive) { confirmReset = true }
                }
            }
            .navigationTitle(vm.t("Dawwar", "دوّار"))
            .toolbar {
                Button(vm.t("Done", "تم")) { dismiss() }
            }
            .alert(vm.t("Reset everything?", "تصفير كل شيء؟"), isPresented: $confirmReset) {
                Button(vm.t("Cancel", "إلغاء"), role: .cancel) {}
                Button(vm.t("Reset", "صفّر"), role: .destructive) {
                    vm.state.resetProgress()
                    vm.agents.removeAll()
                    vm.combo = 0
                    vm.save()
                }
            }
            .alert(vm.t("Reopen the company?", "إعادة افتتاح الشركة؟"), isPresented: $confirmReopen) {
                Button(vm.t("Cancel", "إلغاء"), role: .cancel) {}
                Button(vm.t("Reopen", "إعادة الافتتاح")) {
                    let gained = vm.state.reopen(chooseSite: vm.state.branchComplete ? chosenSite : nil)
                    vm.agents.removeAll()
                    vm.combo = 0
                    vm.angularVelocity = 0
                    vm.save()
                    vm.showToast("✦ +\(Format.number(gained)) \(vm.t("Spin Energy", "طاقة دوران"))")
                    dismiss()
                }
            }
        }
        .environment(\.layoutDirection, vm.ar ? .rightToLeft : .leftToRight)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
    }
    private func binding(_ keyPath: WritableKeyPath<GameState, Bool>) -> Binding<Bool> {
        Binding(get: { vm.state[keyPath: keyPath] },
                set: { vm.state[keyPath: keyPath] = $0; vm.save() })
    }
    private func drawPrize() {
        guard vm.state.drawTickets > 0 else { return }
        vm.state.drawTickets -= 1
        let roll = Double.random(in: 0...1)
        let base = max(25, vm.state.admissionFee * vm.state.batchSize * 20)
        if roll < 0.08 {
            let prize = base * 50
            vm.state.rings += prize; vm.state.totalEarned += prize
            prizeText = "JACKPOT! +◎\(Format.number(prize))"
        } else if roll < 0.35 {
            let prize = base * 6
            vm.state.rings += prize; vm.state.totalEarned += prize
            prizeText = "+◎\(Format.number(prize))"
        } else if roll < 0.6 {
            vm.state.spinEnergy += 1
            prizeText = "+✦1 Spin Energy"
        } else {
            let prize = base
            vm.state.rings += prize; vm.state.totalEarned += prize
            prizeText = "+◎\(Format.number(prize))"
        }
        vm.feedback(fling: true)
        vm.save()
    }
}

// MARK: - Orbital Gate side story

struct OrbitalView: View {
    @ObservedObject var vm: GameViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var ringAngle: Double = 0
    @State private var ringVelocity: Double = 0
    @State private var lastDragAngle: Double? = nil
    @State private var shipOffset: CGFloat = 0
    @State private var brokenShipTurns: Int = 0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(white: 0.05).ignoresSafeArea()
                // Star chart: 33 stars, lit as collected.
                ForEach(0..<33, id: \.self) { i in
                    let x = geo.size.width * CGFloat((i * 37 % 100)) / 100
                    let y = geo.size.height * CGFloat((i * 53 % 70)) / 100 + 40
                    Circle()
                        .fill(i < vm.state.orbitalStars ? Color.white : Color.white.opacity(0.22))
                        .frame(width: i < vm.state.orbitalStars ? 4 : 2.5, height: i < vm.state.orbitalStars ? 4 : 2.5)
                        .position(x: x, y: y)
                }
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(vm.t("Orbital Gate", "البوابة المدارية"))
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                            Text(vm.state.orbitalStageName).font(.system(size: 13)).foregroundStyle(.gray)
                        }
                        Spacer()
                        Button(vm.t("Back", "رجوع")) { vm.save(); dismiss() }
                            .font(.system(size: 14, weight: .bold))
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 18)
                    Spacer()
                    ZStack {
                        Circle()
                            .stroke(Color.white, lineWidth: 10)
                            .frame(width: 250, height: 250)
                        Circle()
                            .stroke(Color.white.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [5, 7]))
                            .frame(width: 292, height: 292)
                        ForEach(0..<12, id: \.self) { i in
                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 5, height: 22)
                                .offset(y: -125)
                                .rotationEffect(.degrees(Double(i) * 30 + ringAngle * 180 / Double.pi))
                        }
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 30))
                            .rotationEffect(.degrees(-45))
                            .offset(y: -shipOffset)
                        if brokenShipTurns > 0 {
                            VStack(spacing: 2) {
                                Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 22))
                                Text(vm.t("Broken ship — tow: \(brokenShipTurns) turns", "سفينة معطلة — اسحب: \(brokenShipTurns) لفات"))
                                    .font(.system(size: 12, weight: .bold))
                            }
                        }
                    }
                    .frame(height: 330)
                    VStack(spacing: 6) {
                        Text(vm.t("Charge", "الشحنة")).font(.system(size: 12, weight: .bold)).foregroundStyle(.gray)
                        ProgressView(value: vm.state.orbitalCharge, total: 1)
                            .frame(width: 240).tint(.white)
                        Text("\(vm.t("Ships launched", "السفن المنطلقة")): \(vm.state.orbitalShips) · \(vm.t("Special ships", "سفن خاصة")): \(vm.state.orbitalSpecialShips)/16")
                            .font(.system(size: 13, weight: .semibold))
                        Text(vm.t("Draw circles to spin the ring. Each full charge launches a ship — to the Moon, Mars, or a distant galaxy.",
                                  "ارسم دوائر لتدوير الحلقة. كل شحنة كاملة تطلق سفينة — للقمر أو المريخ أو مجرة بعيدة."))
                            .font(.system(size: 12.5))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.gray)
                            .padding(.horizontal, 30)
                    }
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.vertical, 14)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let center = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.52)
                        let a = atan2(Double(value.location.y - center.y), Double(value.location.x - center.x))
                        if let last = lastDragAngle {
                            var delta = a - last
                            while delta > Double.pi { delta -= 2 * Double.pi }
                            while delta < -Double.pi { delta += 2 * Double.pi }
                            ringAngle += delta
                            ringVelocity = delta * 8
                            if brokenShipTurns > 0 {
                                if abs(delta) > 0.5 { brokenShipTurns -= 1 }
                            } else if vm.state.addOrbitalCharge(abs(delta) / (2 * Double.pi) * 0.55) {
                                shipOffset = 0
                                withAnimation(.easeOut(duration: 0.9)) { shipOffset = 260 }
                                vm.feedback(fling: true)
                                if vm.state.orbitalShips % 9 == 0 { brokenShipTurns = 12 }
                                vm.save()
                            }
                        }
                        lastDragAngle = a
                    }
                    .onEnded { _ in lastDragAngle = nil; vm.save() }
            )
        }
        .environment(\.layoutDirection, vm.ar ? .rightToLeft : .leftToRight)
    }
}

// MARK: - Renderer (isometric black & white, drawn with code like the reference)

enum GameRenderer {
    static func draw(context: inout GraphicsContext, size: CGSize, vm: GameViewModel, pal: Palette) {
        let center = vm.doorCenter
        let r = vm.doorRadius
        drawBackdrop(context: &context, size: size, vm: vm, pal: pal)
        drawWalls(context: &context, size: size, center: center, r: r, pal: pal)
        if vm.isDragging || abs(vm.angularVelocity) > 0.4 {
            drawCrankRing(context: &context, center: center, r: r, vm: vm, pal: pal)
        }
        drawEnclosure(context: &context, center: center, r: r, pal: pal, back: true)
        drawBlades(context: &context, center: center, r: r, vm: vm, pal: pal)
        // Agents sorted by y for depth.
        for agent in vm.agents.sorted(by: { $0.pos.y < $1.pos.y }) {
            drawAgent(context: &context, agent: agent, vm: vm, pal: pal)
        }
        drawEnclosure(context: &context, center: center, r: r, pal: pal, back: false)
        drawHub(context: &context, center: center, r: r, pal: pal)
        for vehicle in vm.vehicles { drawVehicle(context: &context, vehicle: vehicle, pal: pal) }
        for balloon in vm.balloons { drawBalloon(context: &context, balloon: balloon, pal: pal) }
        for text in vm.floatTexts {
            let opacity = max(0, 1 - text.age / 1.1)
            context.draw(
                Text(text.text).font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundColor(pal.ink.opacity(opacity)),
                at: text.pos
            )
        }
    }

    private static func iso(_ center: CGPoint, _ angle: Double, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: center.x + CGFloat(cos(angle)) * radius, y: center.y + CGFloat(sin(angle)) * radius * 0.78)
    }

    private static func drawBackdrop(context: inout GraphicsContext, size: CGSize, vm: GameViewModel, pal: Palette) {
        // Stage skyline / site scenery, faint gray silhouettes.
        let baseY = size.height * 0.30
        var path = Path()
        let heights: [CGFloat] = [0.10, 0.16, 0.12, 0.20, 0.14, 0.18, 0.11, 0.15]
        let stageBoost = CGFloat(vm.state.stage.rawValue) * 0.045
        for (i, h) in heights.enumerated() {
            let w = size.width / CGFloat(heights.count)
            let height = size.height * (h + stageBoost) * (vm.state.stage == .cornerShop ? 0.45 : 1)
            path.addRect(CGRect(x: CGFloat(i) * w + 3, y: baseY - height, width: w - 6, height: height))
        }
        context.fill(path, with: .color(pal.soft))
        // Windows
        var windows = Path()
        for i in 0..<70 {
            let x = CGFloat((i * 53) % Int(max(60, size.width - 20))) + 10
            let y = baseY - CGFloat((i * 37) % 110) - 8
            windows.addRect(CGRect(x: x, y: y, width: 5, height: 7))
        }
        context.fill(windows, with: .color(pal.midGray.opacity(0.55)))

        switch vm.state.site {
        case .seaside:
            // Waves along the bottom.
            for row in 0..<3 {
                var wave = Path()
                let y = size.height * (0.88 + 0.035 * Double(row))
                wave.move(to: CGPoint(x: 0, y: y))
                for x in stride(from: 0, through: size.width, by: 14) {
                    wave.addLine(to: CGPoint(x: x, y: y + CGFloat(sin(Double(x) / 26 + Double(row)) * 4)))
                }
                context.stroke(wave, with: .color(pal.midGray), lineWidth: 1.6)
            }
        case .airport:
            var runway = Path()
            runway.addRect(CGRect(x: 0, y: size.height * 0.86, width: size.width, height: 26))
            context.fill(runway, with: .color(pal.soft))
            for i in 0..<9 {
                var dash = Path()
                dash.addRect(CGRect(x: CGFloat(i) * size.width / 9 + 8, y: size.height * 0.86 + 11, width: 22, height: 3))
                context.fill(dash, with: .color(pal.ink.opacity(0.6)))
            }
        case .luxury:
            // Road for the motorcade.
            var road = Path()
            road.addRect(CGRect(x: 0, y: size.height * 0.87, width: size.width, height: 30))
            context.fill(road, with: .color(pal.midGray.opacity(0.5)))
        case .main:
            break
        }
        // Ground shadow under the door.
        let shadow = Path(ellipseIn: CGRect(x: vm.doorCenter.x - vm.doorRadius * 1.18,
                                            y: vm.doorCenter.y + vm.doorRadius * 0.62,
                                            width: vm.doorRadius * 2.36,
                                            height: vm.doorRadius * 0.42))
        context.fill(shadow, with: .color(pal.ink.opacity(0.07)))
    }

    private static func drawWalls(context: inout GraphicsContext, size: CGSize, center: CGPoint, r: CGFloat, pal: Palette) {
        // Diagonal walls running NW-SE through the door, as 3D beams.
        let slope: CGFloat = 0.34
        func beam(from start: CGPoint, to end: CGPoint) {
            let h: CGFloat = 15
            let thick: CGFloat = 13
            // Front face
            var front = Path()
            front.move(to: start)
            front.addLine(to: end)
            front.addLine(to: CGPoint(x: end.x, y: end.y + thick))
            front.addLine(to: CGPoint(x: start.x, y: start.y + thick))
            front.closeSubpath()
            context.fill(front, with: .color(pal.midGray))
            context.stroke(front, with: .color(pal.ink.opacity(0.75)), lineWidth: 1.1)
            // Top face
            var top = Path()
            top.move(to: CGPoint(x: start.x, y: start.y - h))
            top.addLine(to: CGPoint(x: end.x, y: end.y - h))
            top.addLine(to: end)
            top.addLine(to: start)
            top.closeSubpath()
            context.fill(top, with: .color(pal.paper))
            context.stroke(top, with: .color(pal.ink.opacity(0.75)), lineWidth: 1.1)
        }
        let leftEnd = CGPoint(x: center.x - r * 0.92, y: center.y - r * 0.92 * slope)
        let leftStart = CGPoint(x: -20, y: leftEnd.y - (leftEnd.x + 20) * slope)
        beam(from: leftStart, to: leftEnd)
        let rightStart = CGPoint(x: center.x + r * 0.92, y: center.y + r * 0.92 * slope)
        let rightEnd = CGPoint(x: size.width + 20, y: rightStart.y + (size.width + 20 - rightStart.x) * slope)
        beam(from: rightStart, to: rightEnd)
    }

    private static func drawCrankRing(context: inout GraphicsContext, center: CGPoint, r: CGFloat, vm: GameViewModel, pal: Palette) {
        let ringR = r * 2.02
        let circle = Path(ellipseIn: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
        context.stroke(circle, with: .color(pal.ink.opacity(0.42)), lineWidth: 1.1)
        for i in 0..<24 {
            let a = Double(i) * Double.pi / 12
            var tick = Path()
            tick.move(to: CGPoint(x: center.x + CGFloat(cos(a)) * (ringR - 4), y: center.y + CGFloat(sin(a)) * (ringR - 4)))
            tick.addLine(to: CGPoint(x: center.x + CGFloat(cos(a)) * (ringR + 4), y: center.y + CGFloat(sin(a)) * (ringR + 4)))
            context.stroke(tick, with: .color(pal.ink.opacity(0.42)), lineWidth: 1)
        }
        if vm.isDragging {
            let marker = CGPoint(x: center.x + CGFloat(cos(vm.dragAngle)) * ringR, y: center.y + CGFloat(sin(vm.dragAngle)) * ringR)
            let badge = Path(ellipseIn: CGRect(x: marker.x - 9, y: marker.y - 9, width: 18, height: 18))
            context.fill(badge, with: .color(pal.paper))
            context.stroke(badge, with: .color(pal.ink), lineWidth: 1.3)
            context.draw(Text("⊕").font(.system(size: 13, weight: .bold)).foregroundColor(pal.ink), at: marker)
        }
    }

    private static func arcBand(center: CGPoint, r: CGFloat, from: Double, to: Double, height: CGFloat) -> Path {
        var path = Path()
        let steps = 42
        for i in 0...steps {
            let a = from + (to - from) * Double(i) / Double(steps)
            let p = iso(center, a, r)
            let top = CGPoint(x: p.x, y: p.y - height)
            if i == 0 { path.move(to: top) } else { path.addLine(to: top) }
        }
        for i in stride(from: steps, through: 0, by: -1) {
            let a = from + (to - from) * Double(i) / Double(steps)
            path.addLine(to: iso(center, a, r))
        }
        path.closeSubpath()
        return path
    }

    private static func drawEnclosure(context: inout GraphicsContext, center: CGPoint, r: CGFloat, pal: Palette, back: Bool) {
        // Curved enclosure walls with south entrance and north exit gaps.
        let height = r * 0.34
        let arcs: [(Double, Double)] = back
            ? [(Double.pi * 0.62, Double.pi * 1.38)]            // west / north-west arc behind
            : [(-Double.pi * 0.38, Double.pi * 0.38)]           // east arc in front
        for (from, to) in arcs {
            let band = arcBand(center: center, r: r, from: from, to: to, height: height)
            context.fill(band, with: .color(pal.soft))
            context.stroke(band, with: .color(pal.ink.opacity(0.8)), lineWidth: 1.2)
            // Top rim highlight
            var rim = Path()
            for i in 0...42 {
                let a = from + (to - from) * Double(i) / 42
                let p = iso(center, a, r)
                let top = CGPoint(x: p.x, y: p.y - height)
                if i == 0 { rim.move(to: top) } else { rim.addLine(to: top) }
            }
            context.stroke(rim, with: .color(pal.paper), lineWidth: 3)
            context.stroke(rim, with: .color(pal.ink.opacity(0.8)), lineWidth: 1)
        }
        if back {
            // Dashed rotation guide over the north-east arc.
            var dashed = Path()
            for i in 0...30 {
                let a = -Double.pi * 0.52 + Double.pi * 0.72 * Double(i) / 30
                let p = iso(center, a, r * 1.02)
                let top = CGPoint(x: p.x, y: p.y - height)
                if i == 0 { dashed.move(to: top) } else { dashed.addLine(to: top) }
            }
            context.stroke(dashed, with: .color(pal.ink.opacity(0.65)),
                           style: StrokeStyle(lineWidth: 1.4, dash: [4, 5]))
            // Floor circle
            let floor = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.78,
                                               width: r * 2, height: r * 1.56))
            context.stroke(floor, with: .color(pal.ink.opacity(0.28)), lineWidth: 1.1)
        }
    }

    private static func drawBlades(context: inout GraphicsContext, center: CGPoint, r: CGFloat, vm: GameViewModel, pal: Palette) {
        let shape = vm.state.bladeShape
        let bladeCount = shape == .turbine ? 8 : 4
        let height = r * 0.36
        // Draw far blades first.
        let order = (0..<bladeCount).sorted {
            sin(vm.angle + Double($0) * 2 * Double.pi / Double(bladeCount))
                < sin(vm.angle + Double($1) * 2 * Double.pi / Double(bladeCount))
        }
        for i in order {
            let baseAngle = vm.angle + Double(i) * 2 * Double.pi / Double(bladeCount)
            var panel = Path()
            let steps = 14
            var basePoints: [CGPoint] = []
            for s in 0...steps {
                let t = CGFloat(s) / CGFloat(steps)
                let curve: Double
                switch shape {
                case .straight: curve = 0
                case .scoop: curve = 0.34 * Double(t * t)
                case .impeller: curve = 0.5 * Double(t)
                case .spiral: curve = 0.85 * Double(t * t)
                case .turbine: curve = 0.62 * Double(t)
                }
                basePoints.append(iso(center, baseAngle + curve, r * 0.97 * t))
            }
            panel.move(to: basePoints[0])
            for p in basePoints.dropFirst() { panel.addLine(to: p) }
            for p in basePoints.reversed() { panel.addLine(to: CGPoint(x: p.x, y: p.y - height)) }
            panel.closeSubpath()
            context.fill(panel, with: .color(pal.ink))
            // Top edge
            var topEdge = Path()
            for (j, p) in basePoints.enumerated() {
                let top = CGPoint(x: p.x, y: p.y - height)
                if j == 0 { topEdge.move(to: top) } else { topEdge.addLine(to: top) }
            }
            context.stroke(topEdge, with: .color(pal.midGray), lineWidth: 1.6)
        }
    }

    private static func drawHub(context: inout GraphicsContext, center: CGPoint, r: CGFloat, pal: Palette) {
        let w: CGFloat = 17, h = r * 0.40
        var body = Path()
        body.addRect(CGRect(x: center.x - w / 2, y: center.y - h, width: w, height: h))
        context.fill(body, with: .color(pal.paper))
        context.stroke(body, with: .color(pal.ink.opacity(0.8)), lineWidth: 1.1)
        let cap = Path(ellipseIn: CGRect(x: center.x - w / 2, y: center.y - h - 5, width: w, height: 10))
        context.fill(cap, with: .color(pal.paper))
        context.stroke(cap, with: .color(pal.ink), lineWidth: 1.2)
    }

    private static func drawAgent(context: inout GraphicsContext, agent: Agent, vm: GameViewModel, pal: Palette) {
        let s = CGFloat(agent.scale)
        let pos = agent.pos
        // Shadow
        let shadow = Path(ellipseIn: CGRect(x: pos.x - 7 * s, y: pos.y + 9 * s, width: 14 * s, height: 5 * s))
        context.fill(shadow, with: .color(pal.ink.opacity(0.16)))
        var ctx = context
        ctx.translateBy(x: pos.x, y: pos.y)
        ctx.rotate(by: .radians(agent.rotation))
        let walking = agent.state == .queue || agent.state == .exiting
        let swing: CGFloat = walking ? CGFloat(sin(agent.phase)) * 4.5 * s : 0
        let bob: CGFloat = walking ? CGFloat(abs(cos(agent.phase))) * 1.6 * s : 0
        let bodyColor = agent.kind == .vip ? pal.paper : pal.ink
        // Legs
        var legs = Path()
        legs.move(to: CGPoint(x: 0, y: 2 * s - bob))
        legs.addLine(to: CGPoint(x: swing, y: 11 * s))
        legs.move(to: CGPoint(x: 0, y: 2 * s - bob))
        legs.addLine(to: CGPoint(x: -swing, y: 11 * s))
        ctx.stroke(legs, with: .color(pal.ink), style: StrokeStyle(lineWidth: 2.6 * s, lineCap: .round))
        // Body
        var body = Path()
        body.move(to: CGPoint(x: 0, y: -7 * s - bob))
        body.addLine(to: CGPoint(x: 0, y: 3 * s - bob))
        ctx.stroke(body, with: .color(bodyColor), style: StrokeStyle(lineWidth: 6.5 * s, lineCap: .round))
        if agent.kind == .vip {
            ctx.stroke(body, with: .color(pal.ink.opacity(0.7)), style: StrokeStyle(lineWidth: 7.5 * s, lineCap: .round))
            ctx.stroke(body, with: .color(pal.paper), style: StrokeStyle(lineWidth: 5.5 * s, lineCap: .round))
        }
        // Arms
        var arms = Path()
        arms.move(to: CGPoint(x: 0, y: -5 * s - bob))
        arms.addLine(to: CGPoint(x: -swing * 0.8 - 3 * s, y: 2 * s - bob))
        arms.move(to: CGPoint(x: 0, y: -5 * s - bob))
        arms.addLine(to: CGPoint(x: swing * 0.8 + 3 * s, y: 2 * s - bob))
        ctx.stroke(arms, with: .color(pal.ink), style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
        // Head
        if agent.kind == .repairRobot {
            let head = Path(roundedRect: CGRect(x: -5 * s, y: -17 * s - bob, width: 10 * s, height: 9 * s), cornerRadius: 2)
            ctx.fill(head, with: .color(pal.midGray))
            ctx.stroke(head, with: .color(pal.ink), lineWidth: 1.2)
            var antenna = Path()
            antenna.move(to: CGPoint(x: 0, y: -17 * s - bob))
            antenna.addLine(to: CGPoint(x: 0, y: -22 * s - bob))
            ctx.stroke(antenna, with: .color(pal.ink), lineWidth: 1.4)
            let tip = Path(ellipseIn: CGRect(x: -2, y: -25 * s - bob, width: 4, height: 4))
            ctx.fill(tip, with: .color(pal.ink))
        } else {
            let head = Path(ellipseIn: CGRect(x: -5.2 * s, y: -17.5 * s - bob, width: 10.4 * s, height: 10.4 * s))
            ctx.fill(head, with: .color(pal.ink))
            if agent.hasHair {
                let hair = Path(ellipseIn: CGRect(x: -5.6 * s, y: -15 * s - bob, width: 11.2 * s, height: 13 * s))
                ctx.stroke(hair, with: .color(pal.ink), lineWidth: 2.4 * s)
            }
        }
        // Kind markers
        switch agent.kind {
        case .idol:
            ctx.draw(Text("★").font(.system(size: 13)).foregroundColor(pal.ink),
                     at: CGPoint(x: 0, y: -27 * s - bob))
        case .vip:
            let bubble = Path(roundedRect: CGRect(x: -14, y: -36 * s - bob, width: 28, height: 14), cornerRadius: 7)
            ctx.fill(bubble, with: .color(pal.paper))
            ctx.stroke(bubble, with: .color(pal.ink), lineWidth: 1)
            ctx.draw(Text("VIP").font(.system(size: 9, weight: .heavy)).foregroundColor(pal.ink),
                     at: CGPoint(x: 0, y: -29 * s - bob))
        case .courier, .delivery:
            let box = Path(roundedRect: CGRect(x: 5 * s, y: -8 * s - bob, width: 11 * s, height: 9 * s), cornerRadius: 1.5)
            ctx.fill(box, with: .color(pal.midGray))
            ctx.stroke(box, with: .color(pal.ink), lineWidth: 1.1)
        case .tourGuide:
            var flag = Path()
            flag.move(to: CGPoint(x: 6 * s, y: -24 * s - bob))
            flag.addLine(to: CGPoint(x: 6 * s, y: -6 * s - bob))
            ctx.stroke(flag, with: .color(pal.ink), lineWidth: 1.4)
            var pennant = Path()
            pennant.move(to: CGPoint(x: 6 * s, y: -24 * s - bob))
            pennant.addLine(to: CGPoint(x: 17 * s, y: -20.5 * s - bob))
            pennant.addLine(to: CGPoint(x: 6 * s, y: -17 * s - bob))
            pennant.closeSubpath()
            ctx.fill(pennant, with: .color(pal.ink))
        default:
            break
        }
        if vm.state.site == .airport, agent.kind == .visitor {
            // Rolling suitcase.
            let suitcase = Path(roundedRect: CGRect(x: 8 * s, y: 2 * s, width: 8 * s, height: 10 * s), cornerRadius: 2)
            ctx.fill(suitcase, with: .color(pal.midGray))
            ctx.stroke(suitcase, with: .color(pal.ink), lineWidth: 1)
        }
    }

    private static func drawVehicle(context: inout GraphicsContext, vehicle: Vehicle, pal: Palette) {
        let p = vehicle.pos
        switch vehicle.kind {
        case 1: // bus
            let body = Path(roundedRect: CGRect(x: p.x - 46, y: p.y - 30, width: 92, height: 34), cornerRadius: 7)
            context.fill(body, with: .color(pal.paper))
            context.stroke(body, with: .color(pal.ink), lineWidth: 1.8)
            for i in 0..<5 {
                let win = Path(roundedRect: CGRect(x: p.x - 38 + CGFloat(i) * 17, y: p.y - 24, width: 12, height: 11), cornerRadius: 2)
                context.fill(win, with: .color(pal.ink))
            }
            for dx: CGFloat in [-28, 28] {
                let wheel = Path(ellipseIn: CGRect(x: p.x + dx - 8, y: p.y - 4, width: 16, height: 16))
                context.fill(wheel, with: .color(pal.ink))
            }
        case 2: // train
            for car in 0..<3 {
                let x = p.x - CGFloat(car) * 86
                let body = Path(roundedRect: CGRect(x: x - 42, y: p.y - 32, width: 82, height: 36), cornerRadius: 6)
                context.fill(body, with: .color(car == 0 ? pal.ink : pal.paper))
                context.stroke(body, with: .color(pal.ink), lineWidth: 1.8)
                for i in 0..<4 {
                    let win = Path(roundedRect: CGRect(x: x - 34 + CGFloat(i) * 19, y: p.y - 25, width: 13, height: 12), cornerRadius: 2)
                    context.fill(win, with: .color(car == 0 ? pal.paper : pal.ink))
                }
            }
        default: // plane
            var fuselage = Path()
            fuselage.move(to: CGPoint(x: p.x - 52, y: p.y))
            fuselage.addQuadCurve(to: CGPoint(x: p.x + 58, y: p.y), control: CGPoint(x: p.x, y: p.y - 17))
            fuselage.addQuadCurve(to: CGPoint(x: p.x - 52, y: p.y), control: CGPoint(x: p.x, y: p.y + 13))
            context.fill(fuselage, with: .color(pal.paper))
            context.stroke(fuselage, with: .color(pal.ink), lineWidth: 1.7)
            var wing = Path()
            wing.move(to: CGPoint(x: p.x - 4, y: p.y + 2))
            wing.addLine(to: CGPoint(x: p.x - 26, y: p.y + 30))
            wing.addLine(to: CGPoint(x: p.x + 12, y: p.y + 4))
            wing.closeSubpath()
            context.fill(wing, with: .color(pal.ink))
            var tail = Path()
            tail.move(to: CGPoint(x: p.x - 48, y: p.y - 2))
            tail.addLine(to: CGPoint(x: p.x - 62, y: p.y - 22))
            tail.addLine(to: CGPoint(x: p.x - 36, y: p.y - 4))
            tail.closeSubpath()
            context.fill(tail, with: .color(pal.ink))
            for i in 0..<6 {
                let win = Path(ellipseIn: CGRect(x: p.x - 30 + CGFloat(i) * 13, y: p.y - 7, width: 6, height: 6))
                context.fill(win, with: .color(pal.ink))
            }
        }
    }

    private static func drawBalloon(context: inout GraphicsContext, balloon: Balloon, pal: Palette) {
        let p = balloon.pos
        let body = Path(ellipseIn: CGRect(x: p.x - 17, y: p.y - 22, width: 34, height: 42))
        context.fill(body, with: .color(pal.paper))
        context.stroke(body, with: .color(pal.ink), lineWidth: 1.7)
        context.draw(Text("AD").font(.system(size: 12, weight: .heavy)).foregroundColor(pal.ink), at: p)
        var string = Path()
        string.move(to: CGPoint(x: p.x, y: p.y + 20))
        string.addQuadCurve(to: CGPoint(x: p.x - 5, y: p.y + 42), control: CGPoint(x: p.x + 7, y: p.y + 31))
        context.stroke(string, with: .color(pal.ink.opacity(0.7)), lineWidth: 1.2)
    }
}
