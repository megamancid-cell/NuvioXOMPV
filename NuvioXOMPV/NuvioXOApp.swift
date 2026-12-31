import SwiftUI
import UIKit

@main
struct NuvioXOApp: App {
    @StateObject private var store = NuvioXOStore()
    @State private var showLaunchSplash: Bool = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                    .environmentObject(store)

                if showLaunchSplash && store.introSplashTheme != "Instant" {
                    IconMatchedLaunchSplashView(
                        accent: store.theme.accent,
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
    let accent: Color
    var splashTheme: String = "Obsidian Glass"
    let onFinish: () -> Void

    @State private var iconScale: CGFloat = 0.92
    @State private var iconOpacity: Double = 0.0
    @State private var iconBlur: CGFloat = 6.0
    @State private var wordmarkOpacity: Double = 0.0
    @State private var wordmarkOffset: CGFloat = 6.0
    @State private var shimmerOffset: CGFloat = -140.0
    @State private var auraOpacity: Double = 0.0
    @State private var overlayOpacity: Double = 1.0

    private var activeIconImage: UIImage? {
        let iconName = UIApplication.shared.alternateIconName ?? "AppIcon"
        if let img = UIImage(named: iconName) {
            return img
        }
        return UIImage(named: "AppIcon")
    }

    var body: some View {
        ZStack {
            Color(red: 0.020, green: 0.022, blue: 0.034)
                .ignoresSafeArea()

            Circle()
                .fill(accent.opacity(0.20))
                .frame(width: 280, height: 280)
                .blur(radius: 72)
                .opacity(auraOpacity)

            VStack(spacing: 18) {
                Group {
                    if let uiImage = activeIconImage {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 23, style: .continuous)
                                .fill(accent.gradient)
                            Image(systemName: "play.fill")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 92, height: 92)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.clear, .white.opacity(0.32), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 60, height: 140)
                        .rotationEffect(.degrees(18))
                        .offset(x: shimmerOffset)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .allowsHitTesting(false)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.30), .white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                )
                .shadow(color: accent.opacity(0.22), radius: 24, y: 12)
                .scaleEffect(iconScale)
                .blur(radius: iconBlur)
                .opacity(iconOpacity)

                Text("NUVIO XO")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .tracking(2.6)
                    .foregroundStyle(.white.opacity(0.84))
                    .offset(y: wordmarkOffset)
                    .opacity(wordmarkOpacity)
            }
        }
        .opacity(overlayOpacity)
        .allowsHitTesting(false)
        .task {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.46)) {
                iconScale = 1.0
                iconOpacity = 1.0
                iconBlur = 0.0
                auraOpacity = 1.0
            }
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.42).delay(0.12)) {
                wordmarkOpacity = 1.0
                wordmarkOffset = 0.0
            }
            withAnimation(.easeInOut(duration: 0.56).delay(0.16)) {
                shimmerOffset = 140.0
            }
            try? await Task.sleep(nanoseconds: 720_000_000)
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.30)) {
                iconScale = 1.03
                auraOpacity = 0.0
                overlayOpacity = 0.0
            }
            try? await Task.sleep(nanoseconds: 320_000_000)
            onFinish()
        }
    }
}
