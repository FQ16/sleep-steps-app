import SwiftUI

struct Theme {
    var ground: Color
    var lane: Color
    var stripe: Color
    static let all: [Theme] = [
        Theme(ground: Color(red: 0.35, green: 0.75, blue: 0.35), lane: Color(red: 0.55, green: 0.85, blue: 0.45), stripe: .white),
        Theme(ground: Color(red: 0.93, green: 0.80, blue: 0.55), lane: Color(red: 0.97, green: 0.88, blue: 0.66), stripe: .white),
        Theme(ground: Color(red: 0.45, green: 0.70, blue: 0.95), lane: Color(red: 0.65, green: 0.83, blue: 0.98), stripe: .white),
        Theme(ground: Color(red: 0.55, green: 0.45, blue: 0.85), lane: Color(red: 0.70, green: 0.60, blue: 0.95), stripe: .white),
        Theme(ground: Color(red: 0.95, green: 0.60, blue: 0.40), lane: Color(red: 0.98, green: 0.75, blue: 0.55), stripe: .white),
        Theme(ground: Color(red: 0.30, green: 0.65, blue: 0.60), lane: Color(red: 0.45, green: 0.80, blue: 0.72), stripe: .white),
        Theme(ground: Color(red: 0.85, green: 0.85, blue: 0.90), lane: Color(red: 0.94, green: 0.94, blue: 0.97), stripe: Color(red: 0.6, green: 0.7, blue: 0.9)),
        Theme(ground: Color(red: 0.25, green: 0.30, blue: 0.55), lane: Color(red: 0.35, green: 0.42, blue: 0.70), stripe: .white),
    ]
}

struct ArenaView: View {
    var engine: GameEngine

    var body: some View {
        Canvas { context, size in
            draw(context: &context, size: size)
        }
        .ignoresSafeArea()
    }

    private func draw(context: inout GraphicsContext, size: CGSize) {
        let theme = Theme.all[engine.spec.themeIndex % Theme.all.count]
        let w = size.width
        let h = size.height
        let top: CGFloat = 86
        let bottom: CGFloat = 96
        func px(_ x: Double) -> CGFloat { CGFloat(x) * w }
        func py(_ y: Double) -> CGFloat { top + CGFloat(1 - y) * (h - top - bottom) }

        // Ground + lane
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.ground))
        let laneRect = CGRect(x: w * 0.05, y: top - 34, width: w * 0.90, height: h - top - bottom + 68)
        context.fill(Path(roundedRect: laneRect, cornerRadius: 26), with: .color(theme.lane))
        var stripeY = laneRect.minY + 30
        while stripeY < laneRect.maxY - 10 {
            let r = CGRect(x: w / 2 - 4, y: stripeY, width: 8, height: 26)
            context.fill(Path(roundedRect: r, cornerRadius: 4),
                         with: .color(theme.stripe.opacity(0.45)))
            stripeY += 56
        }

        drawStrips(context: &context, px: px, py: py, w: w)
        drawGates(context: &context, px: px, py: py, w: w)
        drawBase(context: &context, px: px, py: py, w: w, enemy: true)
        drawBase(context: &context, px: px, py: py, w: w, enemy: false)
        drawSquads(context: &context, px: px, py: py)
        drawCannon(context: &context, px: px, py: py)
        drawPops(context: &context, px: px, py: py)
    }

    private func drawStrips(context: inout GraphicsContext,
                            px: (Double) -> CGFloat, py: (Double) -> CGFloat, w: CGFloat) {
        for strip in engine.spec.strips {
            let rect = CGRect(x: px(strip.x0), y: py(strip.y) - 13,
                              width: px(strip.x1) - px(strip.x0), height: 26)
            context.fill(Path(roundedRect: rect, cornerRadius: 8),
                         with: .color(Color.yellow.opacity(0.75)))
            var cx = rect.minX + 16
            while cx < rect.maxX - 8 {
                var chevron = Path()
                chevron.move(to: CGPoint(x: cx - 8, y: rect.midY + 6))
                chevron.addLine(to: CGPoint(x: cx, y: rect.midY - 7))
                chevron.addLine(to: CGPoint(x: cx + 8, y: rect.midY + 6))
                context.stroke(chevron, with: .color(.orange), lineWidth: 4)
                cx += 30
            }
        }
    }

    private func drawGates(context: inout GraphicsContext,
                           px: (Double) -> CGFloat, py: (Double) -> CGFloat, w: CGFloat) {
        for gate in engine.spec.gates {
            let cx = px(gate.centerX(at: engine.time))
            let cy = py(gate.y)
            let rect = CGRect(x: cx - w * 0.235, y: cy - 24, width: w * 0.47, height: 48)
            let good = gate.kind.isGood
            let fill = good ? Color.blue.opacity(0.55) : Color.red.opacity(0.55)
            let edge = good ? Color.blue : Color.red
            context.fill(Path(roundedRect: rect, cornerRadius: 10), with: .color(fill))
            context.stroke(Path(roundedRect: rect, cornerRadius: 10), with: .color(edge), lineWidth: 3)
            // Posts
            for postX in [rect.minX, rect.maxX] {
                let post = CGRect(x: postX - 4, y: rect.minY - 8, width: 8, height: 64)
                context.fill(Path(roundedRect: post, cornerRadius: 4), with: .color(edge))
            }
            let label = Text(gate.label).font(.system(size: 30, weight: .black, design: .rounded))
                .foregroundColor(.white)
            context.draw(label, at: CGPoint(x: cx, y: cy))
        }
    }

    private func drawBase(context: inout GraphicsContext,
                          px: (Double) -> CGFloat, py: (Double) -> CGFloat,
                          w: CGFloat, enemy: Bool) {
        let cy = py(enemy ? 0.985 : 0.015)
        let color = enemy ? Color.red : Color.blue
        let dark = enemy ? Color(red: 0.65, green: 0.1, blue: 0.1) : Color(red: 0.1, green: 0.25, blue: 0.7)
        let rect = CGRect(x: w * 0.16, y: cy - 26, width: w * 0.68, height: 52)
        context.fill(Path(roundedRect: rect, cornerRadius: 14), with: .color(dark))
        context.fill(Path(roundedRect: rect.insetBy(dx: 5, dy: 5), cornerRadius: 11), with: .color(color))
        // Battlements
        var bx = rect.minX + 10
        while bx < rect.maxX - 14 {
            let merlon = CGRect(x: bx, y: enemy ? rect.minY - 10 : rect.maxY - 2, width: 18, height: 12)
            context.fill(Path(roundedRect: merlon, cornerRadius: 3), with: .color(dark))
            bx += 34
        }
        // HP bar + number
        let fraction = enemy ? engine.enemyBaseFraction : engine.playerBaseFraction
        let hp = enemy ? engine.enemyBaseHP : engine.playerBaseHP
        let bar = CGRect(x: rect.minX + 14, y: cy - 8, width: rect.width - 28, height: 16)
        context.fill(Path(roundedRect: bar, cornerRadius: 8), with: .color(.black.opacity(0.35)))
        let filled = CGRect(x: bar.minX, y: bar.minY, width: bar.width * CGFloat(fraction), height: bar.height)
        context.fill(Path(roundedRect: filled, cornerRadius: 8), with: .color(.white.opacity(0.9)))
        let text = Text(formatNumber(max(0, hp)))
            .font(.system(size: 15, weight: .black, design: .rounded)).foregroundColor(dark)
        context.draw(text, at: CGPoint(x: w / 2, y: cy))
    }

    private func drawSquads(context: inout GraphicsContext,
                            px: (Double) -> CGFloat, py: (Double) -> CGFloat) {
        let sorted = engine.squads.sorted { $0.y > $1.y }
        for squad in sorted {
            let cx = px(squad.x)
            let cy = py(squad.y)
            if squad.isChampion {
                drawStickman(context: &context, x: cx, y: cy, scale: 3.1,
                             color: squad.side == .blue ? .blue : .red,
                             phase: engine.time * 7 + squad.wobble, champion: true)
                continue
            }
            let drawn = GameEngine.drawnCount(for: squad)
            let spread = min(46.0, 8.0 + Double(drawn).squareRoot() * 9.0)
            for i in 0..<drawn {
                let angle = Double(i) * 2.39996 + squad.wobble
                let radius = spread * (Double(i) / Double(max(1, drawn))).squareRoot()
                let ox = CGFloat(cos(angle) * radius)
                let oy = CGFloat(sin(angle) * radius * 0.62)
                drawStickman(context: &context, x: cx + ox, y: cy + oy, scale: 1,
                             color: squad.side == .blue ? .blue : .red,
                             phase: engine.time * 11 + Double(i) * 1.7 + squad.wobble,
                             champion: false)
            }
            if squad.count > 9 {
                let badge = Text(formatNumber(squad.count))
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                let bw: CGFloat = squad.count >= 1000 ? 52 : 38
                let rect = CGRect(x: cx - bw / 2, y: cy - CGFloat(spread) - 26, width: bw, height: 19)
                context.fill(Path(roundedRect: rect, cornerRadius: 9),
                             with: .color(squad.side == .blue ? .blue : .red))
                context.draw(badge, at: CGPoint(x: cx, y: rect.midY))
            }
        }
    }

    private func drawStickman(context: inout GraphicsContext, x: CGFloat, y: CGFloat,
                              scale: CGFloat, color: Color, phase: Double, champion: Bool) {
        let swing = CGFloat(sin(phase)) * 5 * scale
        let headR: CGFloat = 5.2 * scale
        let headY = y - 13 * scale
        // Legs
        var legs = Path()
        legs.move(to: CGPoint(x: x, y: y - 2 * scale))
        legs.addLine(to: CGPoint(x: x - 5 * scale + swing, y: y + 8 * scale))
        legs.move(to: CGPoint(x: x, y: y - 2 * scale))
        legs.addLine(to: CGPoint(x: x + 5 * scale - swing, y: y + 8 * scale))
        context.stroke(legs, with: .color(color), lineWidth: 3.4 * scale)
        // Body
        var body = Path()
        body.move(to: CGPoint(x: x, y: headY + headR))
        body.addLine(to: CGPoint(x: x, y: y - 2 * scale))
        context.stroke(body, with: .color(color), lineWidth: 4.2 * scale)
        // Arms
        var arms = Path()
        arms.move(to: CGPoint(x: x - 7 * scale, y: y - 6 * scale + swing * 0.7))
        arms.addLine(to: CGPoint(x: x, y: y - 9 * scale))
        arms.addLine(to: CGPoint(x: x + 7 * scale, y: y - 6 * scale - swing * 0.7))
        context.stroke(arms, with: .color(color), lineWidth: 3.2 * scale)
        // Head
        let head = CGRect(x: x - headR, y: headY - headR, width: headR * 2, height: headR * 2)
        context.fill(Path(ellipseIn: head), with: .color(color))
        if champion {
            // Crown
            var crown = Path()
            let cw: CGFloat = 13 * scale
            let cy = headY - headR - 2 * scale
            crown.move(to: CGPoint(x: x - cw / 2, y: cy))
            crown.addLine(to: CGPoint(x: x - cw / 2, y: cy - 6 * scale))
            crown.addLine(to: CGPoint(x: x - cw / 6, y: cy - 2 * scale))
            crown.addLine(to: CGPoint(x: x, y: cy - 8 * scale))
            crown.addLine(to: CGPoint(x: x + cw / 6, y: cy - 2 * scale))
            crown.addLine(to: CGPoint(x: x + cw / 2, y: cy - 6 * scale))
            crown.addLine(to: CGPoint(x: x + cw / 2, y: cy))
            crown.closeSubpath()
            context.fill(crown, with: .color(.yellow))
        }
    }

    private func drawCannon(context: inout GraphicsContext,
                            px: (Double) -> CGFloat, py: (Double) -> CGFloat) {
        let cx = px(engine.cannonX)
        let cy = py(0.035)
        // Barrel
        let barrel = CGRect(x: cx - 9, y: cy - 52, width: 18, height: 44)
        context.fill(Path(roundedRect: barrel, cornerRadius: 7),
                     with: .color(Color(red: 0.2, green: 0.35, blue: 0.85)))
        let muzzle = CGRect(x: cx - 13, y: cy - 60, width: 26, height: 14)
        context.fill(Path(roundedRect: muzzle, cornerRadius: 6),
                     with: .color(Color(red: 0.12, green: 0.22, blue: 0.6)))
        // Body + wheels
        let body = CGRect(x: cx - 30, y: cy - 22, width: 60, height: 30)
        context.fill(Path(roundedRect: body, cornerRadius: 12), with: .color(.blue))
        for wx in [cx - 20, cx + 20] {
            let wheel = CGRect(x: wx - 11, y: cy + 2, width: 22, height: 22)
            context.fill(Path(ellipseIn: wheel), with: .color(Color(red: 0.15, green: 0.15, blue: 0.2)))
            let hub = CGRect(x: wx - 4, y: cy + 9, width: 8, height: 8)
            context.fill(Path(ellipseIn: hub), with: .color(.white))
        }
        let star = Text("★").font(.system(size: 20, weight: .black)).foregroundColor(.yellow)
        context.draw(star, at: CGPoint(x: cx, y: cy - 7))
    }

    private func drawPops(context: inout GraphicsContext,
                          px: (Double) -> CGFloat, py: (Double) -> CGFloat) {
        for pop in engine.pops {
            let progress = 1 - pop.ttl / 0.35
            let radius = CGFloat(6 + progress * 22)
            let rect = CGRect(x: px(pop.x) - radius, y: py(pop.y) - radius,
                              width: radius * 2, height: radius * 2)
            context.stroke(Path(ellipseIn: rect),
                           with: .color((pop.side == .blue ? Color.blue : Color.red)
                               .opacity(0.7 * (1 - progress))),
                           lineWidth: 3)
        }
    }
}
