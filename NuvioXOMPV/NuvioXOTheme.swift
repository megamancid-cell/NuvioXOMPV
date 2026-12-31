import SwiftUI
import UIKit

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
    @AppStorage("xo.moodRingThemeSync") private var moodRingThemeSync: Bool = false

    private var moodRingTint: Color {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return Color(hex: 0x38BDF8)   // Cool morning blue
        case 12..<17: return Color(hex: 0x2DD4BF)  // Crisp afternoon teal
        case 17..<22: return Color(hex: 0xF59E0B)  // Warm evening amber
        default: return Color(hex: 0x8B5CF6)       // Deep obsidian violet
        }
    }

    var body: some View {
        ZStack {
            (amoled ? Color.black : theme.background).ignoresSafeArea()

            if moodRingThemeSync && !amoled {
                RadialGradient(
                    colors: [moodRingTint.opacity(0.22), moodRingTint.opacity(0.06), .clear],
                    center: .topTrailing,
                    startRadius: 20,
                    endRadius: 520
                )
                .ignoresSafeArea()
            }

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
                    .drawingGroup()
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

// MARK: - Haptics

enum XOHaptics {
    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
}

// MARK: - Shimmer Skeleton Loaders

struct XOShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = -1.2

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geo in
                    let width = max(geo.size.width, 80)
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.0),
                            Color.white.opacity(0.14),
                            Color.white.opacity(0.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(width: width * 0.85)
                    .offset(x: phase * width * 1.4)
                    .blendMode(.plusLighter)
                }
                .clipped()
                .allowsHitTesting(false)
            }
            .onAppear {
                withAnimation(.linear(duration: 1.25).repeatForever(autoreverses: false)) {
                    phase = 1.4
                }
            }
    }
}

extension View {
    func xoShimmer() -> some View {
        modifier(XOShimmerModifier())
    }
}

struct XOShimmerPosterRow: View {
    var count: Int = 5
    var width: CGFloat = 108

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(0..<count, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .frame(width: width, height: width * 1.5)
                        .xoShimmer()
                }
            }
            .padding(.horizontal, 16)
        }
        .allowsHitTesting(false)
    }
}

struct XOShimmerPosterGrid: View {
    var count: Int = 12
    var minWidth: CGFloat = 104

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: minWidth), spacing: 12)]
    }

    var body: some View {
        LazyVGrid(columns: gridColumns, spacing: 14) {
            ForEach(0..<count, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .aspectRatio(2.0 / 3.0, contentMode: .fit)
                    .xoShimmer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .allowsHitTesting(false)
    }
}
