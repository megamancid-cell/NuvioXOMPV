import SwiftUI

enum XOThemePreset: String, CaseIterable, Identifiable, Codable {
    case warmAmber = "Warm Aura"
    case midnightCrimson = "Midnight Crimson"
    case electricCyan = "Electric Cyan"
    case sakuraPink = "Sakura Pink"
    case emerald = "Emerald"
    case graphite = "Graphite"

    var id: String { rawValue }

    var accent: Color {
        switch self {
        case .warmAmber: return Color(hex: 0xE07A5F)
        case .midnightCrimson: return Color(hex: 0xFF3B5C)
        case .electricCyan: return Color(hex: 0x38BDF8)
        case .sakuraPink: return Color(hex: 0xF472B6)
        case .emerald: return Color(hex: 0x10B981)
        case .graphite: return Color(hex: 0x94A3B8)
        }
    }

    var secondaryAccent: Color {
        switch self {
        case .warmAmber: return Color(hex: 0x815854)
        case .midnightCrimson: return Color(hex: 0xA855F7)
        case .electricCyan: return Color(hex: 0x6366F1)
        case .sakuraPink: return Color(hex: 0xEC4899)
        case .emerald: return Color(hex: 0x06B6D4)
        case .graphite: return Color(hex: 0x475569)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(
            colors: [accent, secondaryAccent],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var background: Color { Color(hex: 0x0B0B0E) }
    var elevated: Color { Color(hex: 0x141418) }
    var card: Color { Color(hex: 0x1C1C22) }
}

/// Atmospheric multi-glow Aura background with optional NuvioEnhanced custom background image.
struct AuraBackgroundView: View {
    let theme: XOThemePreset
    let enabled: Bool
    var customImageURL: String = ""
    var amoled: Bool = false

    var body: some View {
        ZStack {
            (amoled ? Color.black : theme.background).ignoresSafeArea()

            if !customImageURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let url = URL(string: customImageURL.trimmingCharacters(in: .whitespacesAndNewlines)) {
                Color.clear
                    .overlay {
                        AsyncImage(url: url) { phase in
                            if case .success(let image) = phase {
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .blur(radius: 24)
                                    .opacity(0.32)
                            }
                        }
                    }
                    .clipped()
                    .ignoresSafeArea()
            }

            if enabled {
                GeometryReader { geo in
                    ZStack {
                        RadialGradient(
                            colors: [theme.accent.opacity(0.28), theme.secondaryAccent.opacity(0.10), .clear],
                            center: UnitPoint(x: 0.25, y: 0.18),
                            startRadius: 20,
                            endRadius: geo.size.width * 0.85
                        )
                        RadialGradient(
                            colors: [theme.secondaryAccent.opacity(0.22), .clear],
                            center: UnitPoint(x: 0.82, y: 0.55),
                            startRadius: 10,
                            endRadius: geo.size.width * 0.75
                        )
                        RadialGradient(
                            colors: [theme.accent.opacity(0.14), .clear],
                            center: UnitPoint(x: 0.35, y: 0.88),
                            startRadius: 10,
                            endRadius: geo.size.width * 0.65
                        )
                    }
                }
                .ignoresSafeArea()
            }
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

struct LiquidGlassModifier: ViewModifier {
    let enabled: Bool
    let style: GlassUIStyle
    let cornerRadius: CGFloat
    var tint: Color? = nil

    private var strokeOpacity: Double {
        switch style {
        case .dark: return 0.14
        case .balanced: return 0.24
        case .vivid: return 0.34
        }
    }

    private var tintOpacity: Double {
        switch style {
        case .dark: return 0.45
        case .balanced: return 0.20
        case .vivid: return 0.05
        }
    }

    func body(content: Content) -> some View {
        if enabled {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .background((tint ?? Color.black).opacity(tint != nil ? 0.24 : tintOpacity), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(strokeOpacity), .white.opacity(0.06), .white.opacity(strokeOpacity * 0.5)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.85
                        )
                )
        } else {
            content
                .background(Color(hex: 0x16171D), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(.white.opacity(0.08), lineWidth: 0.75)
                )
        }
    }
}

extension View {
    func xoLiquidGlass(enabled: Bool = true, style: GlassUIStyle = .balanced, cornerRadius: CGFloat = 18, tint: Color? = nil) -> some View {
        modifier(LiquidGlassModifier(enabled: enabled, style: style, cornerRadius: cornerRadius, tint: tint))
    }

    @ViewBuilder
    func xoZoomTransition(id: String, namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }

    @ViewBuilder
    func xoMatchedSource(id: String, namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }
}
