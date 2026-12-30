import SwiftUI
import UIKit

/// هوية ENERGY البصرية: داكن عميق، أبيض متوهج، شبكة هندسية راقية، زجاج.
/// مستمدة من شعار EN وبنر الهوية، وتسري على كل شاشة في التطبيق.
enum EnergyPalette {
    static let void = Color(red: 0.016, green: 0.024, blue: 0.039)       // #04060A
    static let deep = Color(red: 0.035, green: 0.051, blue: 0.075)       // #090D13
    static let raised = Color(red: 0.063, green: 0.082, blue: 0.114)     // #10151D
    static let text = Color(red: 0.961, green: 0.973, blue: 0.988)       // #F5F8FC
    static let muted = Color(red: 0.682, green: 0.729, blue: 0.792)      // #AEBAC9
    static let faint = Color(red: 0.541, green: 0.600, blue: 0.678)      // #8A99AD
    static let glow = Color.white
    static let ice = Color(red: 0.788, green: 0.910, blue: 0.976)        // #C9E8F9
    static let stroke = Color.white.opacity(0.14)
    static let strokeSoft = Color.white.opacity(0.08)
    static let glass = Color.white.opacity(0.055)
    static let glassStrong = Color.white.opacity(0.09)
    static let success = Color(red: 0.498, green: 0.937, blue: 0.690)
    static let danger = Color(red: 1.0, green: 0.541, blue: 0.541)
    static let warning = Color(red: 1.0, green: 0.827, blue: 0.478)
}

struct ThemePreset: Identifiable {
    var id: String { name }
    let name: String
    let hex: String
    var color: Color { Color(hex: hex) }
    func localizedName(_ lang: String) -> String {
        guard lang == "en" else { return name }
        switch name {
        case "أبيض متوهج": return "Glowing white"
        case "فضي": return "Silver"
        case "ثلجي": return "Icy"
        case "لؤلؤي": return "Pearl"
        case "دخاني": return "Smoky"
        case "مخصص": return "Custom"
        default: return name
        }
    }
}

/// لمسات توهج راقية ضمن الهوية، لا ألوان صارخة تكسر الشعار
enum Themes {
    static let presets: [ThemePreset] = [
        ThemePreset(name: "أبيض متوهج", hex: "#FFFFFF"),
        ThemePreset(name: "فضي", hex: "#C7D2DE"),
        ThemePreset(name: "ثلجي", hex: "#BFE3F5"),
        ThemePreset(name: "لؤلؤي", hex: "#EDE6D6"),
        ThemePreset(name: "دخاني", hex: "#9AA7B5"),
        ThemePreset(name: "مخصص", hex: "#FFFFFF"),
    ]

    /// أسماء الثيمات القديمة تُرسم على لمسات الهوية الجديدة حتى لا ينكسر إعداد محفوظ
    private static let legacy: [String: String] = [
        "زمردي": "#BFE3F5", "سماوي": "#BFE3F5", "أزرق ملكي": "#C7D2DE",
        "بنفسجي": "#C7D2DE", "وردي": "#EDE6D6", "أحمر": "#EDE6D6",
        "برتقالي": "#EDE6D6", "ذهبي": "#EDE6D6", "أخضر طبيعي": "#BFE3F5",
        "فيروزي": "#BFE3F5", "كحلي": "#9AA7B5", "عنابي": "#9AA7B5",
        "زيتوني": "#9AA7B5", "رمادي أنيق": "#C7D2DE", "أسود فاخر": "#FFFFFF",
    ]

    static func accent(settings: AppSettings) -> Color {
        if settings.themeName == "مخصص" { return Color(hex: settings.customHex) }
        if let preset = presets.first(where: { $0.name == settings.themeName }) {
            return preset.color
        }
        if let hex = legacy[settings.themeName] { return Color(hex: hex) }
        return EnergyPalette.glow
    }
}

extension Color {
    init(hex: String) {
        if let c = GenTools.parseHexColor(hex) {
            self.init(red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)
        } else {
            self.init(red: 1, green: 1, blue: 1)
        }
    }
    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - خلفية الهوية والشبكة الهندسية

/// شبكة هندسية خفيفة مرسومة: عقد وخطوط رفيعة تتكاثف أسفل الشاشة كالبنر
struct GeometricGrid: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            // عقد ثابتة بنسب من الشاشة حتى تبدو الشبكة مقصودة لا عشوائية
            let nodes: [(CGFloat, CGFloat)] = [
                (0.08, 0.62), (0.30, 0.55), (0.52, 0.66), (0.74, 0.56), (0.95, 0.64),
                (0.16, 0.78), (0.42, 0.74), (0.66, 0.82), (0.90, 0.76),
                (0.05, 0.94), (0.28, 0.90), (0.55, 0.96), (0.80, 0.91), (0.98, 0.97),
                (0.62, 0.38), (0.86, 0.34), (0.98, 0.46), (0.76, 0.47),
            ]
            let links: [(Int, Int)] = [
                (0, 1), (1, 2), (2, 3), (3, 4), (0, 5), (1, 5), (1, 6), (2, 6),
                (2, 7), (3, 7), (3, 8), (4, 8), (5, 6), (6, 7), (7, 8),
                (5, 9), (5, 10), (6, 10), (6, 11), (7, 11), (7, 12), (8, 12),
                (8, 13), (9, 10), (10, 11), (11, 12), (12, 13),
                (14, 15), (15, 16), (14, 17), (15, 17), (17, 3), (16, 4), (17, 8),
            ]
            let points = nodes.map { CGPoint(x: $0.0 * w, y: $0.1 * h) }
            var lines = Path()
            for (a, b) in links {
                lines.move(to: points[a])
                lines.addLine(to: points[b])
            }
            context.stroke(lines, with: .color(.white.opacity(0.04)), lineWidth: 0.6)
            for point in points {
                let dot = Path(ellipseIn: CGRect(x: point.x - 1.3, y: point.y - 1.3,
                                                 width: 2.6, height: 2.6))
                context.fill(dot, with: .color(.white.opacity(0.15)))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct EnergyBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [EnergyPalette.deep, EnergyPalette.void,
                                    EnergyPalette.void],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color.white.opacity(0.10), .clear],
                           center: UnitPoint(x: 0.5, y: 0.08),
                           startRadius: 0, endRadius: 430)
            RadialGradient(colors: [EnergyPalette.ice.opacity(0.055), .clear],
                           center: UnitPoint(x: 0.92, y: 0.88),
                           startRadius: 0, endRadius: 380)
            GeometricGrid()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - زجاج وأزرار

/// زجاج حقيقي: مادة شفافة ضبابية فوق الخلفية، لمعة علوية،
/// حد مضيء رقيق يذوب أسفل، وتوهج أبيض سماوي خفيف حول البطاقة.
struct EnergyGlass: ViewModifier {
    var corner: CGFloat = 22
    var strong: Bool = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(strong ? 0.13 : 0.09),
                                         EnergyPalette.ice.opacity(strong ? 0.07 : 0.04),
                                         Color.white.opacity(0.015)],
                                startPoint: .topLeading, endPoint: .bottomTrailing))
                    )
                    .overlay(
                        shape.stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.55),
                                         EnergyPalette.ice.opacity(0.28),
                                         Color.white.opacity(0.06)],
                                startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 1)
                    )
                    .overlay(
                        shape.stroke(Color.white.opacity(0.10), lineWidth: 0.5)
                            .padding(1)
                    )
                    .shadow(color: EnergyPalette.ice.opacity(strong ? 0.16 : 0.09),
                            radius: 22, y: 6)
                    .shadow(color: .black.opacity(0.42), radius: 20, y: 12)
            }
    }
}

extension View {
    func energyGlass(corner: CGFloat = 22, strong: Bool = false) -> some View {
        modifier(EnergyGlass(corner: corner, strong: strong))
    }

    /// شاشة كاملة بهوية ENERGY: خلفية داكنة ونص فاتح
    func energyScreen() -> some View {
        self
            .foregroundStyle(EnergyPalette.text)
            .background(EnergyBackground())
    }

    /// قائمة أو نموذج زجاجي فوق خلفية الهوية
    func energyList() -> some View {
        self
            .scrollContentBackground(.hidden)
            .listStyle(.insetGrouped)
            .foregroundStyle(EnergyPalette.text)
            .background(EnergyBackground())
    }
}

/// زر أساسي: أبيض متوهج بنص داكن، هدف لمس واسع
struct EnergyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .font(.headline)
            .foregroundStyle(EnergyPalette.void)
            .padding(.horizontal, 20)
            .padding(.vertical, 13)
            .frame(minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [.white,
                                                  Color(red: 0.886, green: 0.918, blue: 0.949)],
                                         startPoint: .top, endPoint: .bottom))
                    .shadow(color: .white.opacity(configuration.isPressed ? 0.18 : 0.34),
                            radius: configuration.isPressed ? 8 : 18, y: 4)
            )
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

/// زر ثانوي زجاجي بإطار رفيع متوهج
struct EnergySecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(EnergyPalette.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .frame(minHeight: 48)
            .background {
                let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                shape
                    .fill(.ultraThinMaterial)
                    .overlay(shape.fill(Color.white.opacity(0.08)))
                    .overlay(shape.stroke(
                        LinearGradient(colors: [Color.white.opacity(0.45),
                                                Color.white.opacity(0.08)],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing),
                        lineWidth: 1))
                    .shadow(color: EnergyPalette.ice.opacity(0.12), radius: 14, y: 4)
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

extension ButtonStyle where Self == EnergyPrimaryButtonStyle {
    static var energyPrimary: EnergyPrimaryButtonStyle { EnergyPrimaryButtonStyle() }
}
extension ButtonStyle where Self == EnergySecondaryButtonStyle {
    static var energySecondary: EnergySecondaryButtonStyle { EnergySecondaryButtonStyle() }
}

/// شارة صغيرة زجاجية للعدد أو الحالة
struct EnergyPill: View {
    let text: String
    var icon: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            if let icon = icon {
                Image(systemName: icon).font(.caption.weight(.bold))
            }
            Text(text).font(.caption.weight(.bold)).monospacedDigit()
        }
        .foregroundStyle(EnergyPalette.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.white.opacity(0.09)))
                .overlay(Capsule().stroke(
                    LinearGradient(colors: [Color.white.opacity(0.5),
                                            Color.white.opacity(0.10)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1))
                .shadow(color: EnergyPalette.ice.opacity(0.14), radius: 12, y: 3)
        }
    }
}

// MARK: - صور الهوية

/// شعار EN الشفاف بطل المشهد: بلا إطار ولا حدود صورة،
/// يذوب توهجه في الخلفية الداكنة كأنه مرسوم عليها.
struct BrandLogoView: View {
    var height: CGFloat = 220
    var body: some View {
        Image("BrandLogoMark")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .shadow(color: EnergyPalette.ice.opacity(0.35), radius: 42, y: 8)
            .shadow(color: .white.opacity(0.18), radius: 18)
            .accessibilityLabel("ENERGY")
    }
}

/// بنر الهوية خلفية كاملة العرض ذائبة الحواف، لا بطاقة صورة:
/// يمتد من حافة الشاشة إلى حافتها ويذوب أسفله بتدرج في الخلفية،
/// والمحتوى يركب فوق منطقة الذوبان.
struct BrandBannerView: View {
    var height: CGFloat = 280
    /// مقدار الخروج عن حاشية المحتوى حتى يلامس البنر حافتي الشاشة
    var bleed: CGFloat = 20
    var body: some View {
        Image("BrandBannerHero")
            .resizable()
            .scaledToFill()
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: 0.52),
                        .init(color: .black.opacity(0.55), location: 0.78),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
            )
            .padding(.horizontal, -bleed)
            .accessibilityHidden(true)
    }
}


extension View {
    /// دائرة أيقونة زجاجية بمادة شفافة وحد مضيء وتوهج سماوي
    func energyGlassCircle(size: CGFloat = 46) -> some View {
        self
            .frame(width: size, height: size)
            .background {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(Color.white.opacity(0.10)))
                    .overlay(Circle().stroke(
                        LinearGradient(colors: [Color.white.opacity(0.55),
                                                Color.white.opacity(0.10)],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing),
                        lineWidth: 1))
            }
            .shadow(color: EnergyPalette.ice.opacity(0.20), radius: 12)
    }
}

// MARK: - بطاقات وعناوين

struct ToolCard: View {
    @EnvironmentObject var store: Store
    let tool: ToolDef
    let accent: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: tool.icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(EnergyPalette.text)
                .frame(width: 46, height: 46)
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(Circle().fill(Color.white.opacity(0.10)))
                        .overlay(Circle().stroke(
                            LinearGradient(colors: [Color.white.opacity(0.55),
                                                    Color.white.opacity(0.10)],
                                           startPoint: .topLeading,
                                           endPoint: .bottomTrailing),
                            lineWidth: 1))
                }
                .shadow(color: EnergyPalette.ice.opacity(0.22), radius: 12)
            Text(tool.localizedTitle(store.settings.language))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(EnergyPalette.text)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(tool.localizedSummary(store.settings.language))
                .font(.caption)
                .foregroundStyle(EnergyPalette.muted)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 138, alignment: .leading)
        .padding(16)
        .energyGlass(corner: 22)
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    let title: String
    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(EnergyPalette.text)
            Rectangle()
                .fill(LinearGradient(colors: [Color.white.opacity(0.35), .clear],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 14)
        .accessibilityAddTraits(.isHeader)
    }
}
