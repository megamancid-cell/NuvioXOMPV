import SwiftUI
import UIKit

@main
struct NuvioXOApp: App {
    @StateObject private var store = NuvioXOStore()
    @State private var showLaunchSplash: Bool = true

    init() {
        UIScrollView.appearance().showsVerticalScrollIndicator = false
        UIScrollView.appearance().showsHorizontalScrollIndicator = false
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                    .environmentObject(store)
                    .scrollIndicators(.hidden)

                if showLaunchSplash && store.introSplashTheme != "Instant" {
                    IconMatchedLaunchSplashView(
                        iconOption: store.selectedAppIcon,
                        splashTheme: store.introSplashTheme
                    ) {
                        showLaunchSplash = false
                    }
                    .zIndex(999)
                }
            }
            .preferredColorScheme(.dark)
            .tint(store.theme.accent)
        }
    }
}

private struct IconMatchedLaunchSplashView: View {
    let iconOption: AppIconOption
    var splashTheme: String = "Aura Glass"
    let onFinish: () -> Void

    @State private var iconScale: CGFloat = 0.90
    @State private var iconOpacity: Double = 0.0
    @State private var haloScale: CGFloat = 0.78
    @State private var haloOpacity: Double = 0.0
    @State private var horizonScale: CGFloat = 0.06
    @State private var horizonOpacity: Double = 0.0
    @State private var wordmarkOpacity: Double = 0.0
    @State private var wordmarkOffset: CGFloat = 8.0
    @State private var auraOpacity: Double = 0.0
    @State private var overlayOpacity: Double = 1.0

    private var iconAccent: Color {
        Color(hex: iconOption.accentHex)
    }

    private var normalizedTheme: String {
        switch splashTheme {
        case "Liquid Halo", "Cinema Curtain":
            return "Liquid Halo"
        case "Horizon Glow", "Minimal":
            return "Horizon Glow"
        default:
            return "Aura Glass"
        }
    }

    private var activeIconImage: UIImage? {
        if let img = UIImage(named: iconOption.resourceName) {
            return img
        }
        if let alt = UIApplication.shared.alternateIconName, let img = UIImage(named: alt) {
            return img
        }
        return UIImage(named: "AppIcon")
    }

    var body: some View {
        ZStack {
            // Deep obsidian canvas
            Color(red: 0.020, green: 0.024, blue: 0.039)
                .ignoresSafeArea()

            // Pre-blurred static ambient aura matching the selected app icon (animates opacity only for 120Hz)
            ZStack {
                Circle()
                    .fill(iconAccent.opacity(0.18))
                    .frame(width: 340, height: 340)
                    .blur(radius: 85)
                Circle()
                    .fill(iconAccent.opacity(0.22))
                    .frame(width: 170, height: 170)
                    .blur(radius: 44)
            }
            .offset(y: -36)
            .opacity(auraOpacity)

            VStack(spacing: 0) {
                ZStack {
                    if normalizedTheme == "Liquid Halo" {
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        iconAccent.opacity(0.50),
                                        Color.white.opacity(0.18),
                                        iconAccent.opacity(0.32)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.15
                            )
                            .frame(width: 178, height: 178)
                            .scaleEffect(haloScale)
                            .opacity(haloOpacity)

                        Circle()
                            .strokeBorder(iconAccent.opacity(0.22), lineWidth: 0.75)
                            .frame(width: 222, height: 222)
                            .scaleEffect(haloScale * 0.94)
                            .opacity(haloOpacity * 0.65)
                    }

                    // Seamless unboxed icon artwork feathered softly into the canvas
                    Group {
                        if let uiImage = activeIconImage {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                        } else {
                            ZStack {
                                Circle().fill(iconAccent.gradient)
                                Image(systemName: "play.fill")
                                    .font(.system(size: 40, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .frame(width: 154, height: 154)
                    .mask(
                        RadialGradient(
                            stops: [
                                .init(color: .black, location: 0.0),
                                .init(color: .black, location: 0.42),
                                .init(color: .black.opacity(0.68), location: 0.62),
                                .init(color: .clear, location: 0.94)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 79
                        )
                    )
                    .scaleEffect(iconScale)
                    .opacity(iconOpacity)
                }
                .frame(height: 196)

                if normalizedTheme == "Horizon Glow" {
                    ZStack {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.clear, iconAccent.opacity(0.55), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 146, height: 4)
                            .blur(radius: 6)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [.clear, iconAccent.opacity(0.90), .white.opacity(0.55), iconAccent.opacity(0.90), .clear],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 156, height: 1.2)
                    }
                    .scaleEffect(x: horizonScale, y: 1.0)
                    .opacity(horizonOpacity)
                    .padding(.top, 2)
                    .padding(.bottom, 16)
                } else {
                    Spacer().frame(height: 10)
                }

                Text("NUVIO XO")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .tracking(5.2)
                    .foregroundStyle(.white.opacity(0.84))
                    .offset(y: wordmarkOffset)
                    .opacity(wordmarkOpacity)
            }
            .offset(y: -22)
        }
        .opacity(overlayOpacity)
        .allowsHitTesting(false)
        .task {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.52)) {
                iconScale = 1.0
                iconOpacity = 1.0
                auraOpacity = 1.0
            }

            if normalizedTheme == "Liquid Halo" {
                withAnimation(.timingCurve(0.18, 0.9, 0.32, 1, duration: 0.68).delay(0.06)) {
                    haloScale = 1.08
                    haloOpacity = 1.0
                }
            }

            if normalizedTheme == "Horizon Glow" {
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.56).delay(0.08)) {
                    horizonScale = 1.0
                    horizonOpacity = 1.0
                }
            }

            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.44).delay(0.14)) {
                wordmarkOpacity = 1.0
                wordmarkOffset = 0.0
            }

            try? await Task.sleep(nanoseconds: 760_000_000)

            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.30)) {
                iconScale = 1.05
                haloScale = 1.22
                auraOpacity = 0.0
                overlayOpacity = 0.0
            }

            try? await Task.sleep(nanoseconds: 320_000_000)
            onFinish()
        }
    }
}
