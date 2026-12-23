import SwiftUI

struct HUDView: View {
    var lang: String
    var level: Int
    var isBoss: Bool
    var coins: Double
    var onPause: () -> Void
    var onUpgrades: () -> Void
    var onSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            pill {
                Text("\(L10n.t("level", lang)) \(level)")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                if isBoss {
                    Text(L10n.t("boss", lang))
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundColor(.red)
                }
            }
            Spacer()
            pill {
                Image(systemName: "circle.fill").foregroundColor(.yellow)
                Text(formatNumber(coins))
                    .font(.system(size: 17, weight: .black, design: .rounded))
            }
            iconButton("arrow.up.circle.fill", action: onUpgrades)
            iconButton("pause.circle.fill", action: onPause)
            iconButton("gearshape.fill", action: onSettings)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func pill<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 6) { content() }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.black.opacity(0.35))
            .foregroundColor(.white)
            .clipShape(Capsule())
    }

    private func iconButton(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 30))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        }
    }
}

struct StartOverlay: View {
    var lang: String
    var level: Int
    var onPlay: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text(L10n.t("title", lang))
                .font(.system(size: 44, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            Text("\(L10n.t("level", lang)) \(level)")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(L10n.t("gateHint", lang))
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.95))
                .multilineTextAlignment(.center)
            Button(action: onPlay) {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                    Text(L10n.t("play", lang))
                }
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 54)
                .padding(.vertical, 16)
                .background(Color.orange)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
            }
            Text(L10n.t("dragHint", lang))
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.9))
            Text(L10n.t("offline", lang))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(0.75))
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

struct EndOverlay: View {
    var lang: String
    var won: Bool
    var coinsEarned: Double
    var onPrimary: () -> Void
    var onUpgrades: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text(won ? "🏆" : "💥").font(.system(size: 64))
            Text(L10n.t(won ? "win" : "lose", lang))
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            HStack(spacing: 8) {
                Image(systemName: "circle.fill").foregroundColor(.yellow)
                Text("\(L10n.t(won ? "earned" : "consolation", lang)) +\(formatNumber(coinsEarned))")
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            Button(action: onPrimary) {
                Text(L10n.t(won ? "next" : "retry", lang))
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 42)
                    .padding(.vertical, 15)
                    .background(Color.orange)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
            }
            Button(action: onUpgrades) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.circle.fill")
                    Text(L10n.t("upgrades", lang))
                }
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 30)
                .padding(.vertical, 11)
                .background(Color.blue)
                .clipShape(Capsule())
            }
            Spacer()
        }
        .padding(.horizontal, 24)
    }
}

struct PauseOverlay: View {
    var lang: String
    var onResume: () -> Void
    var onRestart: () -> Void
    var onUpgrades: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text(L10n.t("pause", lang))
                .font(.system(size: 38, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            bigButton(L10n.t("resume", lang), color: .orange, action: onResume)
            bigButton(L10n.t("restart", lang), color: .blue, action: onRestart)
            bigButton(L10n.t("upgrades", lang), color: .purple, action: onUpgrades)
            Spacer()
        }
    }

    private func bigButton(_ title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 250)
                .padding(.vertical, 14)
                .background(color)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
        }
    }
}

struct UpgradesView: View {
    var lang: String
    var coins: Double
    var upgrades: Upgrades
    var onBuy: (UpgradeKind) -> Void
    var onClose: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Image(systemName: "circle.fill").foregroundColor(.yellow)
                        Text(formatNumber(coins))
                            .font(.system(size: 20, weight: .black, design: .rounded))
                        Spacer()
                        Text(L10n.t("applyNext", lang))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section {
                    ForEach(UpgradeKind.allCases, id: \.self) { kind in
                        row(kind)
                    }
                }
            }
            .navigationTitle(L10n.t("upgrades", lang))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("close", lang), action: onClose)
                }
            }
        }
    }

    private func icon(_ kind: UpgradeKind) -> String {
        switch kind {
        case .power: return "bolt.fill"
        case .rate: return "gauge.with.dots.needle.67percent"
        case .start: return "person.3.fill"
        case .base: return "shield.fill"
        case .champion: return "crown.fill"
        }
    }

    private func row(_ kind: UpgradeKind) -> some View {
        let cost = upgrades.cost(of: kind)
        let affordable = coins >= cost
        return HStack(spacing: 14) {
            Image(systemName: icon(kind))
                .font(.system(size: 26))
                .foregroundColor(.blue)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(L10n.t("up_\(kind.rawValue)", lang)) · \(upgrades.level(of: kind))")
                    .font(.headline)
                Text(L10n.t("up_\(kind.rawValue)_desc", lang))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button {
                onBuy(kind)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "circle.fill").foregroundColor(.yellow)
                    Text(formatNumber(cost)).fontWeight(.black)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(affordable ? Color.green : Color.gray.opacity(0.4))
                .foregroundColor(.white)
                .clipShape(Capsule())
            }
            .disabled(!affordable)
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

struct SettingsView: View {
    var lang: String
    var soundOn: Bool
    var hapticsOn: Bool
    var wins: Int
    var onLanguage: (String) -> Void
    var onSound: (Bool) -> Void
    var onHaptics: (Bool) -> Void
    var onReset: () -> Void
    var onClose: () -> Void
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section(L10n.t("language", lang)) {
                    Picker(L10n.t("language", lang), selection: Binding(
                        get: { lang }, set: { onLanguage($0) })) {
                        Text("العربية").tag("ar")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle(L10n.t("sound", lang), isOn: Binding(
                        get: { soundOn }, set: { onSound($0) }))
                    Toggle(L10n.t("haptics", lang), isOn: Binding(
                        get: { hapticsOn }, set: { onHaptics($0) }))
                }
                Section {
                    HStack {
                        Text(L10n.t("wins", lang))
                        Spacer()
                        Text("\(wins)").fontWeight(.bold)
                    }
                    Text(L10n.t("offline", lang))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Section {
                    Button(L10n.t("reset", lang), role: .destructive) {
                        confirmReset = true
                    }
                }
            }
            .navigationTitle(L10n.t("settings", lang))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("close", lang), action: onClose)
                }
            }
            .confirmationDialog(L10n.t("resetConfirm", lang), isPresented: $confirmReset,
                                titleVisibility: .visible) {
                Button(L10n.t("reset", lang), role: .destructive, action: onReset)
                Button(L10n.t("cancel", lang), role: .cancel) {}
            }
        }
    }
}
