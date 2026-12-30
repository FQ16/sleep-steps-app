import SwiftUI
import UIKit

struct ThemePreset: Identifiable {
    var id: String { name }
    let name: String
    let hex: String
    var color: Color { Color(hex: hex) }
}

enum Themes {
    static let presets: [ThemePreset] = [
        ThemePreset(name: "زمردي", hex: "#0E7A6E"),
        ThemePreset(name: "سماوي", hex: "#0891B2"),
        ThemePreset(name: "أزرق ملكي", hex: "#2563EB"),
        ThemePreset(name: "بنفسجي", hex: "#7C3AED"),
        ThemePreset(name: "وردي", hex: "#DB2777"),
        ThemePreset(name: "أحمر", hex: "#DC2626"),
        ThemePreset(name: "برتقالي", hex: "#EA580C"),
        ThemePreset(name: "ذهبي", hex: "#B45309"),
        ThemePreset(name: "أخضر طبيعي", hex: "#16A34A"),
        ThemePreset(name: "فيروزي", hex: "#0D9488"),
        ThemePreset(name: "كحلي", hex: "#1E3A5F"),
        ThemePreset(name: "عنابي", hex: "#881337"),
        ThemePreset(name: "زيتوني", hex: "#4D7C0F"),
        ThemePreset(name: "رمادي أنيق", hex: "#475569"),
        ThemePreset(name: "أسود فاخر", hex: "#111827"),
        ThemePreset(name: "مخصص", hex: "#0E7A6E"),
    ]

    static func accent(settings: AppSettings) -> Color {
        if settings.themeName == "مخصص" { return Color(hex: settings.customHex) }
        return presets.first { $0.name == settings.themeName }?.color ?? Color(hex: "#0E7A6E")
    }
}

extension Color {
    init(hex: String) {
        if let c = GenTools.parseHexColor(hex) {
            self.init(red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)
        } else {
            self.init(red: 0.05, green: 0.48, blue: 0.43)
        }
    }
    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

struct ToolCard: View {
    @EnvironmentObject var store: Store
    let tool: ToolDef
    let accent: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: tool.icon)
                .font(.title3)
                .foregroundColor(accent)
                .frame(width: 42, height: 42)
                .background(accent.opacity(0.14))
                .cornerRadius(12)
            Text(tool.localizedTitle(store.settings.language))
                .font(.subheadline.bold())
                .foregroundColor(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(tool.localizedSummary(store.settings.language))
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
    }
}

struct SectionTitle: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }
}
